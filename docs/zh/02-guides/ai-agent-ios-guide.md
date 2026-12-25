# AI 智能体 iOS 接入指南（AI 心声）

本文依据本 Demo 的 Objective-C 实现（Tab 3 **`AI 心声`** — `EmotionChatViewController` + `EmotionAIStreamService`）编写，介绍通过涂鸦 AI 基座接入智能体的流程。业务分为两个独立模块：消息对话模块支持文字输入和短语音输入；实时电话模块支持持续音频流和多轮语音交互。示例中的标识均为占位符，接入时请使用自身项目的配置。

## 1. 接入准备

1. 完成涂鸦 iOS SDK 的应用创建、App Key / Secret 配置、SDK 初始化和用户登录。Demo 在 `AppDelegate.m` 初始化 SDK，登录流程见 `AuthService`。
2. 确认已开通智能体及 AI Stream 能力，并取得与应用、用户或设备匹配的智能体标识和相关配置。
3. 如使用设备身份，准备该账号可访问的设备 ID，并确认设备具备相应的智能体访问权限。使用家庭作为 `ownerId` 时，确保账号有可用家庭。
4. 语音功能需配置 `NSMicrophoneUsageDescription`，并在录音前请求麦克风权限；拒绝授权时提示用户，不启动录音。
5. 引入匹配版本的 AI Stream SDK。Demo `Podfile` 声明 `ThingSmartBusinessExtensionKitAIStreamExtra ~> 7.11.0`，当前 `Podfile.lock` 解析出 **`ThingSmartStreamChannelKit 2.6.4`**、**`ThingSmartStreamBizKit 2.4.0`**。请使用交付给项目的依赖源与版本。

```objc
#import <ThingSmartStreamChannelKit/ThingSmartStreamChannelKit.h>
#import <ThingSmartStreamBizKit/ThingSmartStreamBizKit.h> // 录音、播放辅助类
```

Demo 的 `Podfile` 和主应用 Target 配置为 **`iOS 15.0`**；最终最低版本应同时满足所用 SDK 的要求。

## 2. 配置参数

| 参数 | 用途及 Demo 行为 | 接入要求 |
| --- | --- | --- |
| `solutionCode` | 查询智能体 Token 的标识；Demo 界面称为 Agent ID | 必填，使用交付给客户的智能体标识 |
| `ownerId` | Token 查询参数，优先使用配置的正整数，否则使用当前家庭 `homeId` | 按项目服务约定提供 |
| `miniProgramId` | 放入 Token 请求 `extParams`；未配置时 Demo 传空字符串 | 是否必填由具体智能体方案决定 |
| `useDeviceIdentity` | 选择 App 身份或设备代理身份 | App 身份为 `NO`；设备身份为 `YES` |
| `deviceId` | 设备代理身份的设备 ID，并写入 Token 请求扩展参数 | `useDeviceIdentity = YES` 时必填 |
| `ttsEnabled` | 创建 Session 时作为 `needTts`；同时控制本地是否接收播放 TTS | 默认 `YES`；创建 Session 前设置 |
| `productId`、`roleIds` | Demo 配置对象中的产品和角色资料 | 未传入本指南 Token/Session 链路；不能据此认为切换本地角色会切换云端智能体 |

Demo 在 `MainTabBarController.m` 的 `#if DEBUG` 中保留 `EmotionAgentConfiguration` 调试配置；Release 环境不会获得测试值。客户应在业务配置流程中提供自身参数。

## 3. 基座能力与整体流程

![涂鸦 AI 基座与智能体接入全流程](../../assets/ai-agent-foundation-flow.png)

本图为逻辑能力与数据流示意，不代表云端服务的物理部署。语音识别、回复生成和语音合成的可用性以项目开通能力及协议为准。

### 3.1 各层职责

| 层级 | 职责 | 与客户应用的关系 |
| --- | --- | --- |
| 客户 App | 业务入口、输入方式切换、录音授权、字幕与消息展示、通话控制 | 消息对话和电话使用独立业务状态 |
| 涂鸦 SDK 基座 | `ThingSmartStreamClient` 提供连接、Token 查询与 Session 创建、Event 管理及数据收发；`ThingStreamRecorder` / `ThingStreamPlayer` 辅助采集、编码和播放 | 业务调用 SDK，无需自行实现长连接传输协议 |
| 涂鸦云端基座 | 鉴权、会话与事件调度、路由及结果分发，并按方案提供 ASR、VAD、TTS 能力 | 根据参数和方案关联智能体，返回文本、音频及状态事件 |
| 关联的智能体 | 理解输入并生成 AI 回复 | 通过云端基座接收输入并返回结果；客户 App 无需直连模型 |

`connection` 是传输连接，`sessionId` 标识会话，`eventId` 标识一次事件，三者不可互换。回调不应假设在主线程，更新界面前切换到主线程。

### 3.2 两个业务模块对比

| 项目 | 消息对话：文字输入 | 消息对话：短语音输入 | 实时电话 |
| --- | --- | --- | --- |
| 上行 | 文字消息 | 按住说话逐包发送 Opus 音频分包 | 通话期间持续上行 PCM（16 kHz / 单声道 / 16 bit） |
| 事件方式 | 每条输入创建并结束 Event | 每段输入创建并结束 Event | 创建长对话 Event，持续发送；挂断结束 |
| 返回 | NLG + 按配置 TTS | ASR + NLG + 按配置 TTS | 多轮 ASR + NLG + 按配置 TTS |
| 本地展示 | 用户文本、AI 回复 | 识别文本、AI 回复、可选回听 | 实时字幕、AI 语音、通话状态 |

## 4. 创建连接和 Session

```objc
self.client = useDeviceIdentity
    ? [ThingSmartStreamClient clientForAgentDevice:deviceId]
    : [ThingSmartStreamClient clientForApp];
[self.client addDelegate:self];

void (^createSession)(void) = ^{
    ThingStreamQueryAgentTokenParams *params = [ThingStreamQueryAgentTokenParams new];
    params.solutionCode = solutionCode;
    params.ownerId = ownerId;
    params.api = @"m.life.ai.token.get";
    params.apiVerion = @"1.0"; // 当前 SDK 属性拼写
    NSMutableDictionary *ext = [@{
        @"miniProgramId": miniProgramId ?: @"",
        @"needTts": @(needTTS)
    } mutableCopy];
    if (isLiveCall) ext[@"needAsr"] = @YES;
    if (useDeviceIdentity) ext[@"deviceId"] = deviceId;
    params.extParams = ext;
    [self.client createSessionWithQueryParams:params
                             reuseDataChannel:NO
                                cacheBasePath:cacheDirectory
                                     userData:@""
                                   completion:^(ThingStreamSessionInfo *info, NSError *error) {
        if (error || !info.sessionID.length) { return; }
        self.sessionId = info.sessionID;
    }];
};
if (self.client.isConnected) createSession();
else [self.client connect:^(__unused NSString *connectionId) { createSession(); }];
```

## 5. 消息对话模块

### 5.1 文字输入

每次文字请求执行 `sendEventStart` → `sendTextData` → `sendEventEnd`，再通过 delegate 异步接收回复。

```objc
[self.client sendEventStart:self.sessionId userData:nil success:^(NSString *eventId) {
    ThingStreamTextPacketModel *packet =
        [ThingStreamTextPacketModel packetWithText:text sessionID:self.sessionId dataChannel:nil];
    [self.client sendTextData:packet completion:^(BOOL success, NSError *error) {
        if (!success) { return; }
        [self.client sendEventEnd:eventId sessionId:self.sessionId userData:nil
                       completion:^(BOOL ended, NSError *endError) {}];
    }];
} failure:^(NSError *error) {}];
```

### 5.2 短语音输入

短语音路径使用 `ThingStreamRecorderExtendConfig defaultOpusConfig`，创建 Event 后发送 `firstAudioPacket`，在 `recorderDidRecVoicePacket:` 中逐包发送编码音频，结束时发送 `StreamEnd` 和 `sendEventEnd`；取消时调用 `sendEventChatBreak`。

### 5.3 结果接收：ASR、NLG 与 TTS

- `streamClientDidReceiveText:`：优先读取 `packet.text`，为空时按 UTF-8 解码 `packet.payload`。按 `bizType` 区分：`ASR` 读取 `data.text`；`NLG` 读取 `data.content` 与 `data.appendMode`。长对话建议结合 `bizId` / Event ID 与流标志管理每轮内容。
- `streamClientDidReceiveAudio:`：在 `StreamStart` 或 `OnlyOne` 时使用收到的音频格式配置 `ThingStreamPlayer`（`supportPlayWhileRecord = YES`），后续通过 `feedData:isLast:` 输入，`StreamEnd` 标记尾包。

## 6. 实时电话模块

### 6.1 启动实时事件与音频上行

```objc
NSString *userData = @"{\"chatAttributes\":{\"asr.enableVad\":true,\"processing.interrupt\":true}}";
[self.client sendEventStart:self.sessionId userData:userData success:^(NSString *eventId) {
    self.eventId = eventId;
    ThingStreamAudioPacketModel *first =
        [ThingStreamAudioPacketModel packetWithPayload:nil sessionID:self.sessionId
                                           dataChannel:nil streamFlag:ThingStreamPacketStreamFlagStreamStart
                                             codecType:ThingStreamAttributeAudioCodecPCM
                                              channels:ThingStreamAttributeAudioChannelsMono
                                            sampleRate:16000 bitDepth:16];
    [self.client sendAudioData:first completion:^(BOOL success, NSError *error) {
        if (!success) { return; }
        self.recorder = [[ThingStreamRecorder alloc] initWithDelegate:self];
        ThingStreamRecorderExtendConfig *config = [ThingStreamRecorderExtendConfig defaultConfig];
        config.vadModelPath = nil; // 不启用本地 VAD，非关闭云端 VAD
        [self.recorder updateRecorderExtendConfig:config];
        [self.recorder initVoiceDetector];
        [self.recorder startRecorder:YES];
    }];
} failure:^(NSError *error) {}];
```

在 `recorderDidRecVoice:` 中持续发送 `ThingStreamPacketStreamFlagStreaming` PCM 分包。静音开关仅跳过上行发送，字幕开关仅控制显示，播放开关仅控制本地 TTS 处理，三者独立维护。

### 6.2 挂断与资源释放

正常挂断顺序：停止录音 → 发送 `StreamEnd` → `sendEventEnd` → `closeSession:withCode:completion:` → 移除 delegate 并关闭连接（设备身份调 `destroy`，App 身份调 `disconnect`）。注意服务端发送 `ServerVAD` 后可能不再处理该 Event 的后续音频，多轮交互需按服务协议验证重建策略。

## 7. 异常与参考代码

| 场景 | 处理建议 |
| --- | --- |
| Token / Session 创建失败 | 检查登录态、智能体与家庭/设备归属、`miniProgramId` 及服务开通情况 |
| 麦克风拒绝或启动失败 | 提示授权并清理已创建事件 |
| 连接断开或 Token 过期 | 停止发送并引导重连、重新查询 Token 与创建 Session |
| 无 ASR / NLG / TTS | 核验 `needAsr` / `needTts`、音频格式、播放器初始化及音频路由 |

参考源码：
- `tuya-aivoice-ios-sdk-sample-objc/Services/EmotionAIStreamService.{h,m}`
- `tuya-aivoice-ios-sdk-sample-objc/Views/EmotionChat/EmotionChatViewController.{h,m}`
- `tuya-aivoice-ios-sdk-sample-objc/Views/Main/MainTabBarController.m`

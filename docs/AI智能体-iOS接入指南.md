# AI 智能体 iOS 接入指南

本文依据本 Demo 的 Objective-C 实现编写，介绍通过涂鸦 AI 基座接入智能体的流程。业务分为两个独立模块：消息对话模块支持文字输入和短语音输入；实时电话模块支持持续音频流和多轮语音交互。示例中的标识均为占位符，接入时请使用自身项目的配置。接口和参数以实际交付的 SDK 版本及服务开通范围为准。

## 1. 接入准备

1. 完成涂鸦 iOS SDK 的应用创建、App Key / Secret 配置、SDK 初始化和用户登录。Demo 在 `AppDelegate.m` 初始化 SDK，登录流程见 `AuthService`。
2. 确认已开通智能体及 AI Stream 能力，并取得与应用、用户或设备匹配的智能体标识和相关配置。参数的获取入口、权限及适用范围请向项目对接人员确认。
3. 如使用设备身份，准备该账号可访问的设备 ID，并确认设备具备相应的智能体访问权限。使用家庭作为 `ownerId` 时，确保账号有可用家庭。
4. 语音功能需配置 `NSMicrophoneUsageDescription`，并在录音前请求麦克风权限；拒绝授权时应提示用户，不启动录音。
5. 引入匹配版本的 AI Stream SDK。Demo 的 `Podfile` 声明 `ThingSmartBusinessExtensionKitAIStreamExtra ~> 7.11.0`，当前 `Podfile.lock` 解析出 `ThingSmartStreamChannelKit 2.6.2`、`ThingSmartStreamBizKit 2.4.0`。这是 Demo 的依赖组合，并非所有客户环境的兼容性承诺；请使用交付给项目的依赖源及版本。Demo 的 Podfile 包含内部测试源，客户不应直接照搬该地址。

```objc
#import <ThingSmartStreamChannelKit/ThingSmartStreamChannelKit.h>
#import <ThingSmartStreamBizKit/ThingSmartStreamBizKit.h> // 录音、播放辅助类
```

Demo 的 Podfile 和主应用 target 配置为 iOS 14.0；最终最低版本应同时满足所用 SDK 的要求。

## 2. 配置参数

| 参数 | 用途及 Demo 行为 | 接入要求 |
| --- | --- | --- |
| `solutionCode` | 查询智能体 Token 的标识；Demo 界面称为 Agent ID | 必填，使用交付给客户的智能体标识 |
| `ownerId` | Token 查询参数，Demo 使用配置的正整数，否则使用查询到的家庭 `homeId` | 按项目服务约定提供；Demo 即使配置了 `ownerId`，进入会话前仍先查询家庭 |
| `miniProgramId` | 放入 Token 请求 `extParams`；未配置时 Demo 传空字符串 | 是否必填由具体智能体方案决定，向对接人员确认 |
| `useDeviceIdentity` | 选择 App 身份或设备代理身份 | App 身份为 `NO`；设备身份为 `YES` |
| `deviceId` | 设备代理身份的设备 ID，并写入 Token 请求扩展参数 | `useDeviceIdentity = YES` 时必填 |
| `ttsEnabled` | 创建 Session 时作为 `needTts`；同时控制 Demo 本地是否接收播放 TTS | 默认 `YES`；创建 Session 前设置 |
| `productId`、`roleIds` | Demo 配置对象中的产品和角色资料 | 未传入本指南中的 Token/Session 创建和实时音频链路；不能据此认为切换本地角色会切换云端智能体 |

Demo 在 `MainTabBarController.m` 的 `#if DEBUG` 中写入测试配置；Release 不会获得这些测试值。客户应在业务配置流程中提供自己的参数，不应复用 Demo 测试设备、家庭或智能体信息。Demo 的 `loadHomeId:` 取家庭列表第一项，客户应按业务选择当前家庭，避免多家庭场景使用错误的 `ownerId`。

## 3. 基座能力与整体流程

![涂鸦 AI 基座与智能体接入全流程](assets/ai-agent-foundation-flow.png)

本图为逻辑能力与数据流示意，不代表云端服务的物理部署。语音识别、回复生成和语音合成的可用性以项目开通能力及协议为准。

### 3.1 各层职责

| 层级 | 职责 | 与客户应用的关系 |
| --- | --- | --- |
| 客户 App | 业务入口、输入方式切换、录音授权、字幕与消息展示、通话控制 | 消息对话和电话使用独立业务状态 |
| 涂鸦 SDK 基座 | `ThingSmartStreamClient` 提供连接、Token 查询与 Session 创建、Event 管理及数据收发；`ThingStreamRecorder` / `ThingStreamPlayer` 辅助采集、编码和播放 | 业务调用 SDK，无需自行实现长连接传输协议 |
| 涂鸦云端基座 | 逻辑上承接鉴权、会话与事件调度、路由及结果分发，并按方案提供 ASR、VAD、TTS 能力 | 根据参数和方案关联智能体，返回文本、音频及状态事件 |
| 关联的智能体 | 理解输入并生成 AI 回复 | 通过云端基座接收输入和返回结果；客户 App 无需在该链路中直连模型 |

`connection` 是传输连接，`sessionId` 标识会话，`eventId` 标识一次事件；它们不能互换。两个模块共用相同的基座接入步骤，但不表示同时共用同一个业务 Session 或 Event。Demo 为电话创建独立的 service 实例。发送数据前须确认 Session 和 Event 创建成功。回调不应假设一定在主线程，更新界面时切换到主线程。

### 3.2 两个业务模块

| 项目 | 消息对话：文字输入 | 消息对话：短语音输入 | 实时电话 |
| --- | --- | --- | --- |
| 入口 | 聊天页切换为文字输入 | 同一聊天页切换为语音输入 | 独立电话入口与通话页 |
| 上行 | 文字消息 | 按住说话期间发送音频分包，松开结束本次输入 | 通话期间持续发送音频流 |
| Demo 音频格式 | 不适用 | Opus；SDK 编码分包 | PCM / 16 kHz / 单声道 / 16 bit |
| 事件方式 | 每条输入创建并结束 Event | 每段输入创建并结束 Event | 创建长对话 Event，持续发送；挂断结束，服务端事件要求另行处理 |
| 返回 | NLG，及按配置返回的 TTS | ASR、NLG，及按配置返回的 TTS | 多轮 ASR、NLG，及按配置返回的 TTS |
| 本地展示 | 用户文本、AI 回复 | 识别文本、AI 回复、可选录音回听 | 实时字幕、AI 语音、通话状态 |

这里的电话是基于 AI Stream 的实时语音交互，不涉及手机蜂窝拨号或电话网号码。

### 3.3 从输入到结果

1. **共同准备**：SDK 初始化与用户登录 → 准备智能体和身份参数 → 建立连接 → 查询 Token 并创建 Session。
2. **消息对话**：选择文字或短语音 → 创建 Event → SDK 发送文字或音频分包 → 结束本次输入。文字直接交给关联智能体；音频由云端识别为文本后交给关联智能体。
3. **实时电话**：授权麦克风 → 创建实时事件 → 持续上行 PCM → 云端按配置进行 VAD 分句、ASR 和智能体处理 → 持续接收每轮结果，直至挂断或异常结束。
4. **结果回传**：云端将 ASR 识别文本（仅音频输入）、智能体生成的 NLG 回复文本、按配置生成的 TTS 回复音频，经 SDK 回调返回 App。App 更新消息或字幕，并播放音频；这些回调可以异步、交错到达。
5. **收尾**：结束 Event；离开模块或结束通话时关闭 Session 并释放录音、播放等资源。

## 4. 创建连接和 Session

下面展示 Demo 的关键调用，`self` 需实现 `ThingSmartStreamClientDelegate` 并持有 client。`apiVerion` 是当前 SDK 的属性拼写。

```objc
self.client = useDeviceIdentity
    ? [ThingSmartStreamClient clientForAgentDevice:deviceId]
    : [ThingSmartStreamClient clientForApp];
[self.client addDelegate:self];

void (^createSession)(void) = ^{
    ThingStreamQueryAgentTokenParams *params = [ThingStreamQueryAgentTokenParams new];
    params.solutionCode = solutionCode;
    params.ownerId = ownerId; // Demo 中为家庭 ID 的字符串
    params.api = @"m.life.ai.token.get";
    params.apiVerion = @"1.0";
    NSMutableDictionary *ext = [@{
        @"miniProgramId": miniProgramId ?: @"",
        @"needTts": @(needTTS)
    } mutableCopy];
    if (isLiveCall) ext[@"needAsr"] = @YES; // Demo 实时电话路径添加
    if (useDeviceIdentity) ext[@"deviceId"] = deviceId;
    params.extParams = ext;
    [self.client createSessionWithQueryParams:params
                            reuseDataChannel:NO
                               cacheBasePath:cacheDirectory
                                     userData:@""
                                   completion:^(ThingStreamSessionInfo *info, NSError *error) {
        if (error || !info.sessionID.length) { /* 处理失败 */ return; }
        self.sessionId = info.sessionID;
        // Session 就绪后创建 Event。
    }];
};
if (self.client.isConnected) createSession();
else [self.client connect:^(__unused NSString *connectionId) { createSession(); }];
```

`isLiveCall` 是业务选择的接入模式，消息对话为 `NO`，实时电话为 `YES`。`cacheDirectory` 需是应用可写目录；Demo 使用 Documents 目录。`createSessionWithQueryParams:` 内部完成 Token 查询及 Session 创建，客户无需在此流程中自行拼装 Token。监听连接和 Session 状态并展示错误；连接成功回调不代表 Session 已就绪。`needTts` / `needAsr` 是 Demo 当前请求参数，具体能力还取决于云端配置。

## 5. 消息对话模块：文字输入与短语音输入

本模块提供同一聊天业务的两种输入方式，接入配置、Session 创建和回复接收共用。短语音是录音期间逐包发送，不是松开后才上传整个文件。

### 5.1 文字输入

Demo 对每次文字请求执行 `sendEventStart` → `sendTextData` → `sendEventEnd`，再通过 delegate 异步接收回复。事件发送完成不等于 AI 回复已完成。

```objc
[self.client sendEventStart:self.sessionId userData:nil success:^(NSString *eventId) {
    ThingStreamTextPacketModel *packet =
        [ThingStreamTextPacketModel packetWithText:text sessionID:self.sessionId dataChannel:nil];
    [self.client sendTextData:packet completion:^(BOOL success, NSError *error) {
        if (!success) { /* 处理发送失败和事件清理 */ return; }
        [self.client sendEventEnd:eventId sessionId:self.sessionId userData:nil
                      completion:^(BOOL ended, NSError *endError) {
            if (!ended) { /* 处理结束失败 */ }
        }];
    }];
} failure:^(NSError *error) { /* 处理事件创建失败 */ }];
```

Demo 拒绝空白文本，且在录音或上一条发送流程进行中限制新文本发送。实际产品应按业务管理并发与超时。

### 5.2 短语音输入

Demo 的短语音路径与实时通话分开：使用 `ThingStreamRecorderExtendConfig defaultOpusConfig`，创建 Event 后发送 `firstAudioPacket`，在 `recorderDidRecVoicePacket:` 中发送编码后的音频，结束时发送 `StreamEnd` 和 `sendEventEnd`。Demo 同时将采集的 PCM 保存为本地 WAV，用于回听；生产环境应按产品需求决定是否保留录音、保存位置及删除时机。

短语音和文字都通过第 5.3 节接收回复。`startAudioRecordingWithCompletion:` / `stopAudioRecordingWithCompletion:` 是 Demo 封装接口；SDK 本身对应录音器、Event 和音频包调用。用户取消输入时，Demo 停止录音并发送 `sendEventChatBreak`。

### 5.3 共用的结果接收：ASR、NLG 与 TTS

实现 `streamClientDidReceiveText:`：优先读取 `packet.text`，为空时将 `packet.payload` 按 UTF-8 解码。Demo 解析 JSON：

| `bizType` | Demo 读取字段 | 展示 |
| --- | --- | --- |
| `ASR` | `data.text` | 用户识别文本 |
| `NLG` | `data.content`、`data.appendMode` | AI 文本回复，结合流标志处理追加或替换 |

长对话可产生多轮回复，建议结合返回的 `bizId` / Event ID 和流标志管理每轮内容；不要把不同轮次拼接。字段和追加语义应以实际服务协议为准。字幕开关可只控制界面显示，无需停止接收。

实现 `streamClientDidReceiveAudio:`：Demo 在 `StreamStart` 或 `OnlyOne` 时，使用收到的 `sampleRate`、`channels`、`bitDepth`、`codecType` 配置 `ThingStreamPlayer`，设置 `supportPlayWhileRecord = YES` 后播放；后续通过 `feedData:isLast:` 输入数据，`StreamEnd` 标记最后一包。播放初始化失败和播放错误须反馈业务。当前 Demo 的播放开关只控制本地处理；若创建 Session 时 `needTts = NO`，之后打开本地开关不保证云端开始下发音频。

## 6. 实时电话模块

### 6.1 权限与事件

请求麦克风权限并创建带 `needAsr = YES` 的 Session。Demo 使用以下 JSON 创建长对话事件，开启云端 VAD 和打断配置；云端具体响应能力取决于方案配置。

```objc
NSString *userData = @"{\"chatAttributes\":{\"asr.enableVad\":true,\"processing.interrupt\":true}}";
[self.client sendEventStart:self.sessionId userData:userData success:^(NSString *eventId) {
    self.eventId = eventId;
    // 先发送音频首包，成功后启动录音。
} failure:^(NSError *error) { /* 处理失败 */ }];
```

### 6.2 发送音频

Demo 实时通话使用 PCM、16 kHz、单声道、16 bit；音频首包必须携带与采集数据一致的格式参数。示例使用 SDK 录音器，`vadModelPath = nil` 表示不启用其本地 VAD，并非关闭云端 VAD。

```objc
ThingStreamAudioPacketModel *first =
    [ThingStreamAudioPacketModel packetWithPayload:nil sessionID:self.sessionId
                                      dataChannel:nil streamFlag:ThingStreamPacketStreamFlagStreamStart
                                        codecType:ThingStreamAttributeAudioCodecPCM
                                         channels:ThingStreamAttributeAudioChannelsMono
                                       sampleRate:16000 bitDepth:16];
[self.client sendAudioData:first completion:^(BOOL success, NSError *error) {
    if (!success) { /* 停止并清理事件 */ return; }
    self.recorder = [[ThingStreamRecorder alloc] initWithDelegate:self];
    ThingStreamRecorderExtendConfig *config = [ThingStreamRecorderExtendConfig defaultConfig];
    config.vadModelPath = nil;
    [self.recorder updateRecorderExtendConfig:config];
    if (![self.recorder initVoiceDetector] || ![self.recorder startRecorder:YES]) {
        /* 处理录音启动失败 */
    }
}];
```

实现 `ThingStreamRecorderDelegate`，在 `recorderDidRecVoice:` 持续发送 PCM 数据：

```objc
- (void)recorderDidRecVoice:(NSData *)voiceData {
    if (!self.isCalling || self.isMuted || voiceData.length == 0) return;
    ThingStreamAudioPacketModel *packet =
        [ThingStreamAudioPacketModel packetWithPayload:voiceData sessionID:self.sessionId
                                          dataChannel:nil streamFlag:ThingStreamPacketStreamFlagStreaming
                                            codecType:ThingStreamAttributeAudioCodecPCM
                                             channels:ThingStreamAttributeAudioChannelsMono
                                           sampleRate:16000 bitDepth:16];
    [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
        if (!success) { /* 记录错误并处理连接状态 */ }
    }];
}
```

示例中的 `isCalling`、`isMuted`、`eventId` 等是业务自行维护的状态，不是 SDK 属性。静音时 Demo 跳过音频上行，录音器仍运行。实际项目需处理回调线程、包发送失败、启动和挂断并发及音频中断。`startRecorder:YES` 按 SDK 头文件表示需要保存录音文件；如业务不需要保存，应评估使用不保存的接口，并管理 SDK 缓存文件的生命周期。

### 6.3 实时字幕与双向音频

结果接收接口及字段见第 5.3 节。电话模块在持续上行麦克风音频的同时，接收云端返回的 ASR / NLG 文本及 TTS 音频；每轮结果需独立关联和展示。云端 VAD 用于识别语音边界，`processing.interrupt` 是请求的云端打断配置；客户端仍需按实际事件处理播放停止及后续音频，不能仅凭参数认定已实现完整打断体验。

通话页右上角字幕开关只隐藏或显示 ASR / NLG；麦克风静音仅跳过上行音频；播放开关仅控制本地 TTS 处理。三者的业务状态应分别维护。

### 6.4 结束和资源释放

正常挂断：停止录音 → 发送 `StreamEnd` → `sendEventEnd:eventId sessionId:userData:completion:` → `closeSession:withCode:completion:` → 移除 delegate 并关闭连接。设备身份使用 `destroy`，App 身份使用 `disconnect`，以当前 SDK 头文件为准。异常取消可使用 `sendEventChatBreak:sessionId:completion:`，并停止播放器和录音器。结束请求失败、网络断开或页面提前退出时也应确保本地资源被释放。

SDK 对 `ServerVAD` 事件的头文件说明指出，服务端可能不再处理该 Event 后续音频，建议停止该事件的数据发送，新的音频事件需重新发起。Demo 长对话代码仅转发此事件，并未实现重建策略；客户应结合实际云端长对话协议验证多轮交互，不能假设 Demo 自动重建事件。

## 7. 异常与联调

| 场景 | 接入处理 |
| --- | --- |
| Token / Session 创建失败 | 检查登录状态、智能体和家庭/设备归属、`miniProgramId`、服务开通情况及返回的错误信息 |
| 麦克风拒绝或录音启动失败 | 显示可理解的提示，结束已创建的事件并释放资源 |
| 连接断开或 Token 过期 | 停止发送并反馈状态；根据业务实现重新连接、重新查询 Token 和创建 Session。Demo 仅通知状态，不自动恢复 |
| 无 ASR / NLG | 检查 `needAsr`、事件属性、音频格式、上行是否成功以及云端能力配置 |
| 无 TTS | 检查创建 Session 时的 `needTts`、播放器格式初始化、音频路由及本地播放开关 |
| 连续说话无后续回复 | 检查 Event 和服务端 VAD 事件，验证当前服务的长对话及事件重建要求 |

联调建议先验证 Token 和 Session 创建，再验证单条文字、短语音、实时语音多轮、静音/取消静音、字幕及挂断；最后覆盖网络中断、权限拒绝、Token 过期和反复进入退出。使用真机检查麦克风、扬声器和耳机路由。

## 8. 参考代码与发布注意事项

- `tuya-aivoice-ios-sdk-sample-objc/Services/EmotionAIStreamService.h` 和 `.m`：Demo 封装及完整调用顺序。它们是示例业务代码，并非独立发布的 SDK；移植时需自行持有实例并处理状态和错误。
- `tuya-aivoice-ios-sdk-sample-objc/Views/EmotionChat/EmotionChatViewController.m`：家庭 ID 选择、权限、字幕和通话页面。
- `tuya-aivoice-ios-sdk-sample-objc/Views/Main/MainTabBarController.m`：仅供调试的示例配置。
- 上线前检查日志与隐私策略：Demo 会输出识别/回复文本及部分标识，并可能保存录音；客户应按自身隐私要求控制日志、授权、存储及清理，不应记录 Token、密钥或完整敏感对话。

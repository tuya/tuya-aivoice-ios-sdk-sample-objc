# 涂鸦 iOS Native SDK 转写 / 总结 / 翻译调用流程

本文描述使用 `TUniAudioDetectManager`（`7.11.15`）完成 **预检 → 发起任务 → 监听状态 → JSON 解析渲染 → 双端编辑** 的完整 Native 调用链路，不包含任何小程序桥接依赖。

## 1. 调用边界与前置检查

在发起转写、总结或翻译前，建议先完成两项准备：

1. **可用性预检（推荐）**：通过 `[ThingAudioAuthorizationManager sharedInstance] checkAvailabilityWithRequest:completion:` 统一校验登录态、麦克风权限、AI 协议、设备能力与账户权益（App 源自动传 `source="app"`、`devId=""`）。
2. **明确任务与监听边界**：
   - 准备同一条录音的 `fileId`（本地主键）与 `recordId`（业务唯一 ID）。
   - **先**调用 `addSyncListener:`，**再**发起 `processRecordTransferResult:taskType:progress:success:failure:`。
   - 接口 `success` 只表示请求已提交，**不能作为 AI 完成事件**；最终状态必须以 `uploadStatusResult:` 中对应字段为准。

## 2. 完整流程图

```mermaid
flowchart TB
    P["checkAvailabilityWithRequest（权限 / 协议 / 权益）"] --> A["准备 fileId + recordId"]
    A --> B["addSyncListener:listener"]
    B --> C["组装 params + taskType"]
    C --> D["processRecordTransferResult"]
    D --> E{"请求结果"}
    E -->|"failure"| F["处理 NSError / 重试"]
    E -->|"success"| G["等待 uploadStatusResult:"]
    G --> H["按 recordId 过滤状态"]
    H --> I{"处理状态"}
    I -->|"处理中"| G
    I -->|"成功"| J["按 fileId 查询最终结果"]
    I -->|"失败"| F
    J --> M["递归解析 JSON → 结构化分段 / Markdown / 智能章节 / 思维导图"]
    M --> K["展示内容（为空时展示空态图 + 生成按钮）"]
    K --> N["用户编辑 → ThingAudioNoteManager 双端保存"]
    K --> L["removeSyncListener:listener"]
    F --> L
```

> `taskType` 为 `0` 转写、`1` 总结、`2` 翻译；总结和翻译必须在正式转写完成后（`transferStatus == 2`）发起。

### 2.1 监听时序要求

- 必须先调用 `addSyncListener:`，再发起任务，避免错过快速返回的状态事件。
- 移除监听器时必须传入注册时的同一个对象实例。
- `uploadStatusResult:` 可能同时推送多条录音，必须按 **`item.recordId`** 过滤，不能使用 `fileId`。
- Delegate 回调线程由底层决定；更新 UI 前切回主线程。
- 页面销毁或离开时成对调用 `removeSyncListener:`。

## 3. 发起任务接口

```objc
- (nullable NSString *)processRecordTransferResult:(ThingAudioRecordUploadFileParams *)params
                                          taskType:(NSInteger)taskType
                                          progress:(nullable void (^)(double progress, int status))progress
                                           success:(nullable ThingAudioDetectNativeSuccess)success
                                           failure:(nullable ThingAudioDetectNativeFailure)failure;
```

### 3.1 `taskType` 与参数表

| `taskType` | 类型 | 必填/建议字段 |
| --- | --- | --- |
| `0` | 转写 | `fileId`、`recordId`、`language`（ASR 倾向语言）、`enableSpeaker` |
| `1` | 总结 | `fileId`、`recordId`、`summaryLang`；可选 `templateCode`（为空用默认模板）、`enableSpeaker` |
| `2` | 翻译 | `fileId`、`recordId`、`transLang`（必填，目标语言）；可选 `language` |

> **如何获取语言与总结模板**：不要在客户端写死语言表或模板列表。请调用 `[ThingAudioConfigurationManager sharedInstance]` 的 `getSupportedLanguagesForScene:`、`getTranslationLanguagesForScene:` 和 `getRecommendedSummaryTemplatesWithSuccess:`。

### 3.2 回调含义

| 回调 | 含义 |
| --- | --- |
| `progress(progress, status)` | 仅转写上传阶段回调；`status`: `0` 开始、`1` 更新、`2` 上传结束、`3` 取消 |
| `success` | 请求已提交，不表示 AI 处理已完成 |
| `failure(error)` | 请求阶段失败。若云端记录尚未同步导致 `AUDIO_RECORD_NOT_EXIST`，SDK 内部会自动执行一次同步并重试一次 |

## 4. Delegate 状态判断与最终结果查询

```objc
@protocol ThingAudioRecordSyncManagerDelegate <NSObject>
@optional
- (void)uploadStatusResult:(ThingFileUpdateStatusResult *)result;
@end
```

| 状态字段 | 值含义 | 成功值后的查询方法 |
| --- | --- | --- |
| `transferStatus` | `0` 未转写，`1` 处理中，`2` 成功，`3` 失败 | `2` → `getRecordTransferRecognizeResult:fileId:` |
| `summaryStatus` | `0` 旧数据，`1` 未总结，`2` 处理中，`3` 成功，`4` 失败 | `3` → `getRecordTransferSummaryResult:fileId:` |
| `translateStatus` | `0` 未翻译，`1` 处理中，`2` 成功，`3` 失败 | `2` → 重新调 `getRecordTransferRecognizeResult:fileId:` 读取含译文结果 |

## 5. JSON 结果解析与渲染规范（严禁直接展示原始 JSON）

`getRecordTransferRecognizeResult:` 与 `getRecordTransferSummaryResult:` 返回的字符串通常为 **JSON 或多层嵌套序列化 JSON**，客户端渲染前须按以下口径解包（与 `AINote` 小程序及 `BizBundleDemo` `AINoteDetailViewController` 对齐）：

### 5.1 转写 / 翻译 JSON 解包

可能出现以下形态：
- 直接数组：`[{"transcript":"...","translation":"...","timeOffset":"1.69s","speaker":"..."}]`
- 包裹对象：`{"text":"[...]"}` 或 `{"list":[...]}`

字段映射规则：
- `timeOffset`：若包含 `"s"` 后缀按秒解析，否则按毫秒除以 1000；
- `transcript`：原文；
- `translation`：译文（未翻译时为空）；
- `speaker` / `channel`：说话人标签与色板胶囊。

### 5.2 总结 JSON 解包

```json
{
  "title": "AI 智能生成的标题",
  "summary": "## 核心概要\n\n- 要点 1\n- 要点 2",
  "outline": "[{\"title\":\"开场\",\"time\":\"00:00\"}]",
  "question": "[...]",
  "imageUrl": "https://..."
}
```

- 需做**防御性递归 JSON 解析**，避免双重序列化导致把 `{...}` 原文直接展示给用户；
- `summary` 按 **Markdown** 渲染层级标题（`#`/`##`/`###`）、加粗（`**...**`）与列表；
- `outline` 需再次 `JSON.parse` 后用于渲染 **智能章节**（带可点击 Seek 的时间戳）与 **思维导图** Tab；
- 当某 Tab 内容为空时，展示 **空态占位图 + 主操作「生成」按钮**（点击拉起「智能匹配 / 自定义 → 选择模板 → 更多模板」3 步弹窗）。

## 6. 编辑内容的本地与云端双端一致性

使用 `ThingAudioNoteManager` 代替只写本地的旧接口，确保编辑结果同步到其他设备：

```objc
ThingAudioTranscriptionEditItem *item = [ThingAudioTranscriptionEditItem new];
item.index = segmentIndex; // content.edit v2.0 必传分段下标
item.transcript = editedText;

ThingAudioTranscriptionEditRequest *req = [ThingAudioTranscriptionEditRequest new];
req.recordId = self.recordId;
req.fileId = self.fileId;
req.deviceId = self.deviceId;
req.items = @[item];
req.fullLocalText = serializedSegmentsJSON;
req.scope = ThingAudioSaveScopeLocalAndCloud;

[[ThingAudioNoteManager sharedInstance] updateTranscriptionWithRequest:req
                                                            completion:^(ThingAudioSaveResult *result) {
    if (result.localSaved && result.cloudSaved) {
        // 本地与云端均已保存
    } else if (result.localSaved && result.pendingSync) {
        // 本地已保存，云端失败，提示用户待同步或重试
    }
}];
```

总结编辑同理，使用 `updateSummaryWithRequest:`（底层调用 `m.wearable.audio.summary.edit` v1.0 + 本地 `updateSummary:`）。

## 7. Native 完整调用示例

```objc
#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>

@interface AudioProcessClient : NSObject <ThingAudioRecordSyncManagerDelegate>
@property (nonatomic, assign) long long fileId;
@property (nonatomic, copy) NSString *recordId;
@end

@implementation AudioProcessClient

- (void)startListening {
    [[ThingAudioDetectManagerNative sharedInstance] addSyncListener:self];
}

- (void)stopListening {
    [[ThingAudioDetectManagerNative sharedInstance] removeSyncListener:self];
}

- (void)startTranscription {
    ThingAudioRecordUploadFileParams *params = [ThingAudioRecordUploadFileParams new];
    params.fileId = self.fileId;
    params.recordId = self.recordId;
    params.language = @"zh";
    params.enableSpeaker = YES;

    [[ThingAudioDetectManagerNative sharedInstance] processRecordTransferResult:params
                                                                       taskType:0
                                                                       progress:^(double progress, int status) {
        NSLog(@"上传进度 %.1f，状态 %d", progress, status);
    }
                                                                        success:^{
        NSLog(@"转写请求已提交，等待 uploadStatusResult:");
    }
                                                                        failure:^(NSError *error) {
        NSLog(@"转写请求失败：%@", error.localizedDescription);
    }];
}

- (void)uploadStatusResult:(ThingFileUpdateStatusResult *)result {
    for (ThingFileUpdateStatusItem *item in result.items) {
        if (![item.recordId isEqualToString:self.recordId]) continue;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (item.transferStatus == 2 || item.translateStatus == 2) {
                [self fetchTranscription];
            }
            if (item.summaryStatus == 3) {
                [self fetchSummary];
            }
        });
    }
}

- (void)fetchTranscription {
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferRecognizeResult:self.fileId
                                                                            success:^(NSString *text) {
        // 解析 JSON 后渲染分段，避免直接展示原始 JSON 字符串
    }
                                                                            failure:^(NSError *error) {
        NSLog(@"转写结果查询失败：%@", error.localizedDescription);
    }];
}

- (void)fetchSummary {
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferSummaryResult:self.fileId
                                                                          success:^(NSString *text) {
        // 递归解包 {title, summary, outline, question, imageUrl}
    }
                                                                          failure:^(NSError *error) {
        NSLog(@"总结结果查询失败：%@", error.localizedDescription);
    }];
}

@end
```

## 8. 调用方检查清单

- `fileId`、`recordId` 来自同一条录音，先 `addSyncListener:` 后提交任务，退出时 `removeSyncListener:`。
- `uploadStatusResult:` 严格按 `recordId` 过滤；成功状态：`transferStatus == 2`、`summaryStatus == 3`、`translateStatus == 2`。
- 转写与总结字符串完成 JSON 解包与 Markdown 渲染，空态展示占位图与生成入口。
- 编辑内容优先使用 `ThingAudioNoteManager`（`ThingAudioSaveScopeLocalAndCloud`），并对 `pendingSync` 给用户明确提示。

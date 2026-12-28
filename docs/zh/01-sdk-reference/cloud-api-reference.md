# 涂鸦 AI Voice 云端接口文档（ATOP）

> 本文汇总涂鸦 AI Voice / AI Note / AI Translate 业务使用的全部云端 ATOP 接口，既包含客户端直调参考（iOS `ThingSmartRequest` / Android `Business`），也标注了 `TUniAudioDetectManager`（`7.11.15`）新增 9 个 Native Manager 及 `ThingFileLibraryManager` 的内部封装映射。
> **建议优先调用 Native SDK 封装方法**，仅在自定义协议层或排查联调时直接调用 ATOP。

---

## 一、公共约定与小程序 ID 归属说明

### 1.1 调用方式

- **iOS**：通过 `ThingSmartRequest`（或 Native SDK 内部 `ThingAudioNativeRequestClient`）调用，回调中解析 `result`。
- **Android**：通过 `Business().asyncRequest` / `Business().asyncArrayList` 调用。

### 1.2 哪些接口需要绑定标识（零硬编码小程序 ID 说明）

排查 `AINote` 全部源码后确认，**核心业务接口均不依赖小程序 ID**（权益、云同步、语言、模板、热词、行业偏好、编辑、待办、反馈、分享导出、同传直播间等均可纯 Native 调用）。

仅以下 **6 个接口**需要调用方显式传入 `bindingObjectType` / `bindingObjectCode`、`objectId` 或 `miniapp`（`appChannel`），Native SDK 中已移除全部硬编码小程序 ID：

| 所属模块 | ATOP 接口 | 版本 | 需调用方传入的绑定字段 |
| --- | --- | --- | --- |
| 商业化/商城 | `m.ecm.mall.c.vas.mall.get` | `2.0` | `input.bindingObjectType`、`input.bindingObjectCode` |
| 商业化/商城 | `m.ecm.mall.c.vas.spu.list` | `1.0` | `input.bindingObjectType`、`input.bindingObjectCode` |
| 商业化/商城 | `m.ecm.mall.c.vas.sku.list` | `2.0` | `input.bindingObjectType`、`input.bindingObjectCode` |
| 商业化/推荐 | `m.wearable.product.recommendation.list` | `1.0` | `miniapp`（对应 `appChannel`） |
| 配置/Agent | `m.wearable.audio.agent.channel` | `1.0` | `objectId` |
| 配置/开关 | `m.wearable.app.popup.switch.config.get` | `1.0` | `miniapp`（对应 `appChannel`） |

### 1.3 全量云端接口速查总表

| 分类 | API 名称 | 版本 | Native SDK 封装入口 |
| --- | --- | --- | --- |
| **授权与隐私** | `thing.m.app.child.protocol.record` | `1.0` | `ThingAudioAuthorizationManager queryAIAgreementStatusForType:` |
| | `thing.m.app.child.protocol.agree` | `1.0` | `ThingAudioAuthorizationManager requestAIAgreementForType:` |
| | `thing.m.app.smart.privacy.setting` | `1.0` | `ThingAudioAuthorizationManager getPrivacyAgreementWithParams:` |
| **权益与统计** | `m.wearable.audio.account.detail` | **`4.0`** | `ThingAudioBenefitsManager getAccountBenefitsWithOwnerId:` |
| | `m.wearable.audio.account.quota` | `1.0` | `ThingAudioBenefitsManager checkQuotaWithRequest:` |
| | `m.wearable.audio.first.gift` | `1.0` | `ThingAudioBenefitsManager getFirstGiftInfoWithSuccess:` |
| | `m.wearable.audio.purchase.order` | **`3.0`** | `ThingAudioBenefitsManager getUsageDetailsWithOwnerId:` |
| | `m.wearable.audio.points.rule.get` | `1.0` | `ThingAudioBenefitsManager getPointsRulesWithLanguage:` |
| | `m.life.app.ai.quota.detail` | **`2.0`** | `ThingAudioBenefitsManager getUserQuotaDetailWithSuccess:` |
| | `m.wearable.user.statistics.overview` | `1.0` | `ThingAudioBenefitsManager getUsageStatisticsWithSuccess:` |
| **配置与模板** | `m.wearable.audio.lang.list` | `1.0` | `ThingAudioConfigurationManager getSupportedLanguagesForScene:` |
| | `m.wearable.audio.translate.lang.list` | `1.0` | `ThingAudioConfigurationManager getTranslationLanguagesForScene:` |
| | `m.wearable.summary.template.recommend.list.get` | `1.0` | `ThingAudioConfigurationManager getRecommendedSummaryTemplatesWithSuccess:` |
| | `m.wearable.summary.template.list.by.category.get` | `1.0` | `ThingAudioConfigurationManager getSummaryTemplatesByCategory:` |
| | `m.wearable.audio.agent.channel` | `1.0` | `ThingAudioConfigurationManager getAgentConfigurationWithObjectId:` |
| | `m.wearable.app.popup.switch.config.get` | `1.0` | `ThingAudioConfigurationManager getFeatureConfigurationWithAppChannel:` |
| | `thing.m.product.ext.prop.batch.get` | `1.0` | `ThingAudioConfigurationManager getDeviceConfigurationWithParams:` |
| | `m.wearable.mindmap.footer.config` | `1.0` | `ThingAudioConfigurationManager getMindMapConfigurationWithSuccess:` |
| **云同步** | `m.wearable.sync.switch.get` | `1.0` | `ThingAudioCloudSyncManager refreshConfigurationWithSuccess:` |
| | `m.wearable.sync.switch.save` | `1.0` | `ThingAudioCloudSyncManager updateConfigurationWithEnabled:syncType:` |
| **笔记与编辑** | `m.wearable.audio.record.detail.query` | `1.0` | 云端详情查询（客户端直调） |
| | `m.wearable.audio.stt.status` | `1.0` | `ThingAudioNoteManager getProcessingStatusWithRecordId:` |
| | `m.wearable.audio.stt.get` | `1.0` | `ThingAudioNoteManager getTranscriptionWithRecordId:` |
| | `m.wearable.audio.summary.get` | `1.0` | `ThingAudioNoteManager getSummaryWithRecordId:` |
| | `m.wearable.audio.content.edit` | **`2.0`** | `ThingAudioNoteManager updateTranscription/Translation/SpeakerWithRequest:` |
| | `m.wearable.audio.summary.edit` | `1.0` | `ThingAudioNoteManager updateSummaryWithRequest:` |
| | `m.wearable.audio.record.add` | `1.0` | `ThingAudioNoteManager updateRecordInfoWithParams:` |
| | `m.wearable.audio.record.read.update` | `1.0` | `ThingAudioNoteManager markRecordAsReadWithRecordId:visit:` |
| **待办与反馈** | `m.wearable.audio.summary.action.list` | `1.0` | `ThingAudioNoteManager getActionItemsWithRecordId:` |
| | `m.wearable.audio.summary.action.bind` | `1.0` | `ThingAudioNoteManager bindActionItemsWithRequest:` |
| | `m.wearable.audio.summary.action.status.update` | `1.0` | `ThingAudioNoteManager updateActionItemStatusWithRequest:` |
| | `m.wearable.audio.summary.action.delete` | `1.0` | `ThingAudioNoteManager deleteActionItemWithRequest:` |
| | `m.wearable.audio.feedback.tag.list` | `1.0` | `ThingAudioNoteManager getFeedbackTagListWithBizTypes:` |
| | `m.wearable.audio.feedback` | `1.0` | `ThingAudioNoteManager submitFeedbackWithRequest:` |
| | `m.wearable.audio.feedback.get` | `1.0` | `ThingAudioNoteManager getFeedbackDetailWithRecordId:bizTypes:` |
| **偏好与热词** | `m.wearable.audio.preference.get` / `.update` | `1.0` | `ThingAudioPreferenceManager get/updateUserPreferences` |
| | `m.wearable.hotword.list` / `.add` / `.save` | `1.0` | `ThingAudioPreferenceManager get/add/updatePersonalHotwords` |
| | `m.wearable.hotword.industry.list` / `.save` | `1.0` | `ThingAudioPreferenceManager get/updateIndustries` |
| | `m.wearable.template.prompt.create` / `.update` / `.delete` | `1.0` | `ThingAudioPreferenceManager create/update/deleteCustomTemplate` |
| | `m.wearable.generator.prompt` / `.count` | `1.0` | `ThingAudioPreferenceManager optimizeTemplatePrompt` / `getPromptOptimizeCount` |
| | `m.wearable.template.icon.list` | `1.0` | `ThingAudioPreferenceManager getTemplateIconListWithSuccess:` |
| **分享与导出** | `m.wearable.audio.share.link.query` | `1.0` | `ThingAudioShareManager getShareLinkDetailWithRecordId:` |
| | `m.wearable.audio.stt.share` | `1.0` | `ThingAudioShareManager startLegacyExportWithRecordId:` |
| | `m.wearable.audio.stt.share.link` | **`3.0`** | `ThingAudioShareManager exportDocumentWithRequest:` |
| **翻译与直播间** | `m.wearable.audio.tts.text` | `1.0` | 实时文本转短时效 mp3 URL（直调） |
| | `m.wearable.translation.live.room.create` / `.close` | `1.0` | `ThingAudioTranslationManager create/closeLiveRoom` |
| **商业化与商城** | `m.ecm.mall.c.vas.mall.get` | **`2.0`** | `ThingAudioCommerceManager getMallInfoWithRequest:` |
| | `m.ecm.mall.c.vas.spu.list` | `1.0` | `ThingAudioCommerceManager getProductsWithRequest:` |
| | `m.ecm.mall.c.vas.sku.list` | **`2.0`** | `ThingAudioCommerceManager getSkusWithRequest:` |
| | `m.wearable.audio.subscription.package` | `1.0` | `ThingAudioCommerceManager getSubscriptionPackagesWithSuccess:` |
| | `m.wearable.product.recommendation.list` | `1.0` | `ThingAudioCommerceManager getRecommendedProductCodesWithAppChannel:` |
| | `m.ecm.brand.c.commodity.recommended.list` | `1.0` | `ThingAudioCommerceManager getRecommendedProductsWithRequest:` |
| | `m.ecm.mall.c.vas.credential.list` | `1.0` | `ThingAudioCommerceManager getCredentialsWithCatalogCode:` |
| | `thing.mall.app.order.list` | `1.0` | `ThingAudioCommerceManager getOrdersWithRequest:` |
| **时长统计** | `m.wearable.audio.device.usage.get` | `1.0` | 本周/本月转写物理时长（直调） |
| | `m.wearable.audio.device.usage.range` | `1.0` | 任意区间（≤1 年）转写物理时长（直调） |
| **录音标签** | `m.wearable.audio.tag.list` / `.add` / `.delete` / `.update` / `.history` | `1.0` | 增删排建议走 `updateRecordTagResult:`；历史标签走 `ThingAudioNoteManager` |
| **文件库** | `m.life.ai.filebox.user.tags` | `1.0` | `ThingFileLibraryManager fetchTagsWithPageNo:pageSize:` |
| | `m.life.ai.filebox.user.list.search` | `1.0` | `ThingFileLibraryManager searchFilesWithParams:` |

---

## 二、语言列表与总结模板

### 2.1 获取翻译语言列表 `m.wearable.audio.translate.lang.list`（v1.0）

**iOS**

```objc
NSDictionary *postData = @{@"source": @[@"asr-llm"]};
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.translate.lang.list"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result 为语言对象数组
} failure:^(NSError *error) {
    // 请求失败
}];
```

**Android**

```kotlin
val apiParams = ApiParams("m.wearable.audio.translate.lang.list", "1.0").apply {
    putPostData("source", arrayOf("asr-llm")) // 或 arrayOf("asr-llm-tts")
}
Business().asyncArrayList(apiParams, LangBean::class.java, listener)
```

> **参数类型核验提示**：历史直调文档示例为数组 `@[@"asr-llm"]`；而 `TUniAudioDetectManager` 中的 `ThingAudioConfigurationManager` 按 `AINote` 接口风格发送字符串 `source`（`@"asr"` / `@"asr-llm"` / `@"asr-llm-tts"`）。若联调环境严格校验参数类型，请与后端确认当前网关接受字符串还是数组。

| `source` 取值 | 含义 |
| --- | --- |
| `asr` | 仅 ASR 语音识别 |
| `asr-llm` | ASR + LLM 能力 |
| `asr-llm-tts` | 含 TTS 语音合成能力 |

返回示例：

```json
[
  { "selfDescribing": "中文（简体）", "code": "zh" },
  { "selfDescribing": "English", "code": "en" },
  { "selfDescribing": "日本語", "code": "ja" },
  { "selfDescribing": "한국어", "code": "ko" },
  { "selfDescribing": "Deutsch", "code": "de" },
  { "selfDescribing": "Français", "code": "fr" }
]
```

### 2.2 获取总结模板推荐列表 `m.wearable.summary.template.recommend.list.get`（v1.0）

**iOS**

```objc
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.summary.template.recommend.list.get"
                                   postData:nil
                                    version:@"1.0"
                                    success:^(id result) {
    // result 为分组数组，每个分组含 nodeCode / nodeName / templates
} failure:^(NSError *error) {}];
```

分组 `nodeCode` 常见值：`recommend`（推荐）、`universal`（通用）、`content_interview`（内容与访谈）、`industry_expert`（行业专家）。

模板对象关键字段：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | `NSString` | 模板 ID |
| `templateCode` | `NSString` | **传给 `processRecordTransferResult` 的 `templateCode` 参数** |
| `templateName` / `templateDesc` | `NSString` | 模板名称与描述 |
| `icon` / `objectKey` | `NSString` | 图标 URL 与对象 Key |
| `sort` | `NSInteger` | 分组内排序（升序） |
| `customize` / `needColorAdapt` | `BOOL` | 是否自定义 / 是否适配色彩 |

分类分页查询可使用 `m.wearable.summary.template.list.by.category.get` v1.0（参数：`categoryCode`、`pageNo`、`pageSize`）。

---

## 三、文件详情与转写 / 总结 / 翻译查询

> ⚠️ **发起转写 / 总结 / 翻译仍须通过 Native SDK 的 `processRecordTransferResult:taskType:` 调用**，云端接口仅用于状态查询、结果读取与内容编辑。

### 3.1 文件详情查询 `m.wearable.audio.record.detail.query`（v1.0）

请求参数：`@{@"recordId": @"ej_PHONE_IMPORT00BIO7kN_1785149135723"}`。

返回对象含 `baseInfo`（`recordId`/`deviceId`/`name`/`recordTime` 毫秒/`duration` 秒/`syncStatus`/`transcriptionStatus`/`translateStatus`/`summaryStatus`/`summaryImageStatus`/`origLang`/`targetLang`）、`fileInfo`（`storageKey`/`cloudBucketName`/`fileName`/`cloudFileId`/`cloudFileSize`/`amplitude`）、`encryptionInfo`、`tags`。

状态值约定：

| 字段 | 状态值 |
| --- | --- |
| `transcriptionStatus` / `translateStatus` | `0` 未处理、`1` 初始化、`2` 处理中、`9` 成功、`100` 失败 |
| `summaryStatus` | `0`/空 未开始、`1` 初始化、`2` 处理中、`9` 成功、`100` 失败 |

### 3.2 获取转写和翻译结果 `m.wearable.audio.stt.get`（v1.0）

翻译结果不设独立查询接口，译文返回在同一接口分段的 `translation` 字段中。

```objc
NSDictionary *postData = @{@"key": recordId}; // 设备录音可附加 @"devId": deviceId
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.stt.get"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result 为分段数组
} failure:^(NSError *error) {}];
```

分段字段：`transcript`（原文）、`translation`（译文）、`timeOffset`（如 `"1.69s"` 或毫秒数）、`speaker` / `speakerId`、`lang`、`startTime` / `endTime`、`requestId`、`words`。

> 客户端渲染提示：部分本地/桥接接口可能返回序列化后的 JSON 字符串（`"[...]"` 或 `"{\"text\":\"[...]\"}"` / `"{\"list\":[...]}"`），渲染前请递归解包 JSON 并映射为说话人胶囊、时间戳与正文，避免直接展示原始 JSON。

### 3.3 获取总结结果 `m.wearable.audio.summary.get`（v1.0）

请求参数：`@{@"key": recordId}`（设备录音可选 `devId`）。

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `title` | `String / null` | AI 标题或用户修改后的标题 |
| `summary` | `String` | 总结正文（通常为 **Markdown**，客户端应渲染层级标题/加粗/列表） |
| `outline` | `String / null` | **序列化后的 JSON 字符串**，需二次 `JSON.parse` 获取智能章节与思维导图节点 |
| `question` | `String / null` | 关联问题 JSON 字符串 |
| `imageUrl` | `String / null` | 信息图/总结图片临时 URL |

### 3.4 转写内容编辑 `m.wearable.audio.content.edit`（**v2.0**）

**重要变更**：v2.0 改为**增量数组提交**，`content` 为变更项数组 JSON 字符串，每项必传 `index`：

```json
{
  "key": "ej_PHONE_IMPORT00BIO7kN_1785149135723",
  "devId": "optional_device_id",
  "content": "[{\"index\":0,\"transcript\":\"修改后原文\",\"translation\":\"Updated text\",\"speaker\":\"张三\"}]"
}
```

### 3.5 总结编辑 `m.wearable.audio.summary.edit`（v1.0）

```objc
NSDictionary *content = @{
    @"title": @"AI Agent 数据飞轮与",
    @"summary": @"## 核心概要\n\n- AI 产品必须内置数据飞轮..."
};
NSData *jsonData = [NSJSONSerialization dataWithJSONObject:content options:0 error:nil];
NSString *contentString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
NSDictionary *postData = @{@"content": contentString, @"key": recordId};
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.summary.edit"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {}
                                    failure:^(NSError *error) {}];
```

### 3.6 元数据与已读状态

- `m.wearable.audio.record.add`（v1.0）：参数 `audioRecordRequest`（JSON 字符串，含 `recordId`、`name`、可选 `ownerId`）。
- `m.wearable.audio.record.read.update`（v1.0）：参数 `recordId`、`visit`（`1` 未读→已读，`3` 已转录未读→已转录已读）。
- `m.wearable.audio.stt.status`（v1.0）：参数 `key`（`recordId`）、可选 `devId`。

---

## 四、权益 V4.0、消耗 V3.0 与云同步开关

### 4.1 账户权益详情 `m.wearable.audio.account.detail`（**v4.0**）

参数：`@{@"ownerId": ownerId}`。返回：
- `mixed`（`BOOL`）：是否同时存在分钟卡与积分卡；
- `legacyPlanReminder`（`BOOL`）：是否提示老套餐迁移；
- `cards`：权益卡数组（`cardType`: `minutes`/`points`，`scope`: `mall`/`device`/`heyThing`，`total`/`used`/`left`，`timeType`: `expire`/`renew`/`refresh`，`timeValue`: `-1` 表示永久）。

### 4.2 配额校验 `m.wearable.audio.account.quota`（v1.0）

参数：`@{@"ownerId": ownerId, @"devId": devId, @"source": @"app" | @"device"}`。
> **规则**：手机录音、本地导入、PC 录音必须传 `source = @"app"` 且 `devId = @""`。返回值：`0` 不可用 / `1` 可用 / `2` 仅限设备赠送。

### 4.3 消耗历史 `m.wearable.audio.purchase.order`（**v3.0**）

参数：`ownerId`、`offset`（默认 `0`）、`limit`（如 `200`）。返回项：`purchaseTime`（ms）、`bizType`（`transcribe`/`summary`/`realtime_translate`/`text_translate`）、`deductType`（`minutes`/`points`）、`amount`（积分=点数；分钟=秒）。

### 4.4 积分规则 / HeyThing 积分 / 统计 / 新人礼

- `m.wearable.audio.points.rule.get`（v1.0）：参数 `lang`，返回 `bizType`、`rateDesc`、`rate`、`unit`。
- `m.life.app.ai.quota.detail`（**v2.0**）：无业务入参，返回 `totalQuota`、`usedPoints`、`remainingPoints`、`pointsSource`、`pointsCenterUrl`。
- `m.wearable.user.statistics.overview`（v1.0）：返回累计转写分钟数、字数、总结次数、使用天数。
- `m.wearable.audio.first.gift`（v1.0）：返回 `isNewUser`、`quota`（秒）、`ttlDays`、`unit`。

### 4.5 云同步开关

- `m.wearable.sync.switch.get`（v1.0）：无业务入参，返回 `enabled`、`syncType`（`all`/`wifi`）、`updateTime`。
- `m.wearable.sync.switch.save`（v1.0）：参数 `enabled`（BOOL）、`syncType`（`"all"` 或 `"wifi"`）。建议保存成功后再次调 `get` 回读确认。

---

## 五、偏好、热词、自定义模板、待办与反馈

### 5.1 用户偏好与热词

- `m.wearable.audio.preference.get` / `update`（v1.0）：`update` 传 `preferences` JSON 字符串，含 `transcribeOptimizeEnabled`、`usePersonalHotword`、`useIndustryHotword`、`autoTranscribeSummaryEnabled`、`defaultSummaryTemplateId`（字符串）、`defaultSummaryLanguage`、`defaultSummarySpeakerEnabled`、`autoTranscribeSummaryMode`、`defaultSummaryImageTextEnabled`。
- `m.wearable.hotword.list`（v1.0）：获取个人热词列表。
- `m.wearable.hotword.add`（v1.0）：参数 `rawText`（换行/逗号分隔）、可选 `remark`；返回 `added`、`ignoredDuplicate`、`remaining`。
- `m.wearable.hotword.save`（v1.0）：参数 `newHotwords`、`updateHotwords`、`deleteHotwords`（均为 JSON 数组字符串）。
- `m.wearable.hotword.industry.list` / `save`（v1.0）：`save` 参数 `industryCodes`（逗号分隔字符串）。

### 5.2 自定义总结模板

- `m.wearable.template.prompt.create`（v1.0）：`templateName`、`prompt`、可选 `icon`（`objectKey`）。
- `m.wearable.template.prompt.update`（v1.0）：`templateId`、可选 `templateName`/`prompt`/`icon`。
- `m.wearable.template.prompt.delete`（v1.0）：`templateId`。
- `m.wearable.generator.prompt`（v1.0）：`prompt` → 返回 AI 润色后提示词。
- `m.wearable.generator.prompt.count`（v1.0）：查询润色已用/总次数。
- `m.wearable.template.icon.list`（v1.0）：获取可选图标列表。

### 5.3 行动项（Action Items）与 AI 反馈

- 行动项：`m.wearable.audio.summary.action.list`（`recordId`）、`.bind`（`recordId`/`actionItemIds`/`gid`/`timeZoneId`）、`.status.update`（`recordId`/`actionItemId`/`taskStatus`）、`.delete`（`recordId`/`actionItemId`），均为 v1.0。
- AI 反馈：`m.wearable.audio.feedback.tag.list`（`bizTypes`）、`m.wearable.audio.feedback`（`recordId`/`bizType`/`feedbackType`/`tagIds`/`remark`）、`m.wearable.audio.feedback.get`（`recordId`/`bizTypes`），均为 v1.0。`bizType`: `1` 转写、`2` 总结、`3` 思维导图。

---

## 六、分享导出 v3.0、实时 TTS 与同传直播间

### 6.1 文档导出 `m.wearable.audio.stt.share.link`（**v3.0**）

直接创建导出文件并返回临时下载链接（有效期 1 天）：

```json
{
  "shareRequest": "{\"key\":\"<recordId>\",\"devId\":\"<optional>\",\"exportType\":\"TRANSCRIPTION\",\"format\":\"pdf\",\"contentOption\":\"ORIGINAL_AND_TRANSLATION\",\"paragraphTime\":true,\"speakerLabel\":true}"
}
```

- `exportType`：`TRANSCRIPTION` | `SUMMARY`
- `format`：`pdf` | `docx` | `md` | `jpg`
- `contentOption`（仅转写）：`ORIGINAL` | `TRANSLATION` | `ORIGINAL_AND_TRANSLATION`
- 分享详情查询：`m.wearable.audio.share.link.query` v1.0（参数：`recordId`）。

### 6.2 实时文本转 TTS `m.wearable.audio.tts.text`（v1.0）

不校验设备在线状态，单次 `text` 不超过 **500 字**，返回带签名短时效 `mp3` URL（约 **5 分钟**有效）：

```objc
NSDictionary *postData = @{@"text": @"What are those concepts?", @"lang": @"en"};
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.tts.text"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result.audioUrl / result.expireAt / result.format ("mp3")
} failure:^(NSError *error) {}];
```

### 6.3 同传直播间

- `m.wearable.translation.live.room.create`（v1.0）：创建直播间，返回 `roomId`、`shareUrl`、`passcode`、`viewerCount`、`expireTime`。
- `m.wearable.translation.live.room.close`（v1.0）：参数 `roomId`。

---

## 七、授权协议、商业化与文件库

- **协议与隐私**：`thing.m.app.child.protocol.record`（v1.0）、`thing.m.app.child.protocol.agree`（v1.0）、`thing.m.app.smart.privacy.setting`（v1.0）。
- **商业化 / VAS**：`m.ecm.mall.c.vas.mall.get`（**v2.0**）、`m.ecm.mall.c.vas.spu.list`（v1.0）、`m.ecm.mall.c.vas.sku.list`（**v2.0**）、`m.wearable.audio.subscription.package`（v1.0）、`m.wearable.product.recommendation.list`（v1.0）、`m.ecm.brand.c.commodity.recommended.list`（v1.0）、`m.ecm.mall.c.vas.credential.list`（v1.0）、`thing.mall.app.order.list`（v1.0）。
- **文件库（Filebox）**：`m.life.ai.filebox.user.tags`（v1.0，参数 `pageNo`/`pageSize`）、`m.life.ai.filebox.user.list.search`（v1.0，支持标签组 `tag`、语言 `lang`、`topK` 1–100、文本/向量权重）。

---

## 八、设备转写时长查询

统一统计口径：按**物理时长**计算（实时转写与文件转写分别计入）；已删除记录**计入**；失败任务不计入；进行中会话结束后计入；仅允许查询当前登录账号（或其家庭）名下设备。

### 8.1 本周 / 本月转写时长 `m.wearable.audio.device.usage.get`（v1.0）

参数：`@{@"devId": @"<deviceId>"}`。返回 `weekSeconds`（周一 00:00 起）、`monthSeconds`（自然月 1 日 00:00 起）、`weekStart`、`monthStart`、`endTime`、`timeZone`（采用设备时区）。

### 8.2 任意区间转写时长 `m.wearable.audio.device.usage.range`（v1.0）

参数：`devId`、`startTime`（epoch 毫秒）、`endTime`（epoch 毫秒，跨度 ≤ **1 年**且不晚于当前时刻）、可选 `timeZoneId`。返回 `totalSeconds`、`startTime`、`endTime`、`timeZone`。

---

## 九、录音标签接口（v1.0）

公共约束：单条录音最多 **10 个**有效标签（手动优先）、最长 **100 字符**；`tagSource = 0` AI 生成、`1` 手动添加；`sortOrder` 升序。

| API | 请求参数 | 说明 |
| --- | --- | --- |
| `m.wearable.audio.tag.list` | `recordId` | 查询指定录音全部有效标签 |
| `m.wearable.audio.tag.add` | `recordId`、`tag` | 新增单个手动标签 |
| `m.wearable.audio.tag.delete` | `recordId`、可选 `tag` | 软删除单个标签（不传 `tag` 清空全部） |
| `m.wearable.audio.tag.update` | `recordId`、`tags`（JSON 字符串） | 必须传完整有序数组 |
| `m.wearable.audio.tag.history` | 无 | 查询最近最多 30 个手动历史标签（REST: `GET /v1.0/m/wearable/audio/tags/history`） |

---

## 十、常见云端错误码与处理建议

| `errorCode` | 触发场景 | 处理建议 |
| --- | --- | --- |
| `OVER_LENGTH` | TTS 接口 `text` 超 500 字 | 按句分段逐次调用 |
| `TRANSCRIBE_LANG_NOT_SUPPORT` | TTS 语种不支持 | 提示暂不支持该语种 |
| `TTS_SYNTHESIZE_FAILED` | 云端 TTS 合成异常 | 最多重试 1 次 |
| `USAGE_TIME_RANGE_INVALID` | 时长区间缺失或 `startTime ≥ endTime` | 提示时间参数有误 |
| `USAGE_TIME_RANGE_OVER_LIMIT` | 时长区间跨度超 1 年或含未来时间 | 限制日期选择器跨度 |
| `PERMISSION_DENY` | 查询非本账号/家庭名下设备 | 校验设备与账号绑定关系 |
| `PARAMS_INVALID` | 标签/排序 JSON 非法或空 | 校验入参格式 |
| `NOTE_TAG_TOO_LONG` / `INVALID_CHAR` | 标签超 100 字符或含非法字符 | 提交前清洗并提示 |
| `NOTE_TAG_LIMIT_EXCEEDED` / `ALREADY_EXISTS` | 标签数超 10 或同名已存在 | 刷新列表并提示用户 |

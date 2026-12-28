# Tuya AI Voice Cloud API Reference (ATOP)

> Comprehensive catalog of ATOP cloud endpoints backing Tuya AI Voice / AI Note / AI Translate, including both direct client invocations (iOS `ThingSmartRequest` / Android `Business`) and the corresponding wrappers inside `TUniAudioDetectManager` (`7.11.15`) and `ThingFileLibraryManager`.
> **Prefer calling the Native SDK managers**; invoke ATOP directly only for custom protocol layers or debugging.

---

## 1. Conventions & Mini-Program ID Scope

### 1.1 Calling Pattern

- **iOS**: `ThingSmartRequest` (or `ThingAudioNativeRequestClient` inside the Native SDK), reading `result` in the success block.
- **Android**: `Business().asyncRequest` / `Business().asyncArrayList`.

### 1.2 Which APIs Require Binding Identifiers? (Zero Hardcoded Mini-Program IDs)

Auditing `AINote` confirms that **all core business APIs require no mini-program ID** (benefits, cloud sync, languages, templates, hotwords, industry preferences, content/summary editing, action items, feedback, share/export, and live rooms all work purely from Native).

Only the following **6 APIs** require caller-supplied `bindingObjectType` / `bindingObjectCode`, `objectId`, or `miniapp` (`appChannel`). No mini-program ID is hardcoded anywhere inside the Native SDK:

| Domain | ATOP API | Version | Caller-Supplied Fields |
| --- | --- | --- | --- |
| Commerce / Mall | `m.ecm.mall.c.vas.mall.get` | `2.0` | `input.bindingObjectType`, `input.bindingObjectCode` |
| Commerce / Mall | `m.ecm.mall.c.vas.spu.list` | `1.0` | `input.bindingObjectType`, `input.bindingObjectCode` |
| Commerce / Mall | `m.ecm.mall.c.vas.sku.list` | `2.0` | `input.bindingObjectType`, `input.bindingObjectCode` |
| Commerce / Recommendation | `m.wearable.product.recommendation.list` | `1.0` | `miniapp` (`appChannel`) |
| Config / Agent | `m.wearable.audio.agent.channel` | `1.0` | `objectId` |
| Config / Feature Switches | `m.wearable.app.popup.switch.config.get` | `1.0` | `miniapp` (`appChannel`) |

### 1.3 Complete Endpoint Index

| Category | API Name | Version | Native SDK Wrapper |
| --- | --- | --- | --- |
| **Auth & Privacy** | `thing.m.app.child.protocol.record` | `1.0` | `ThingAudioAuthorizationManager queryAIAgreementStatusForType:` |
| | `thing.m.app.child.protocol.agree` | `1.0` | `ThingAudioAuthorizationManager requestAIAgreementForType:` |
| | `thing.m.app.smart.privacy.setting` | `1.0` | `ThingAudioAuthorizationManager getPrivacyAgreementWithParams:` |
| **Benefits & Usage** | `m.wearable.audio.account.detail` | **`4.0`** | `ThingAudioBenefitsManager getAccountBenefitsWithOwnerId:` |
| | `m.wearable.audio.account.quota` | `1.0` | `ThingAudioBenefitsManager checkQuotaWithRequest:` |
| | `m.wearable.audio.first.gift` | `1.0` | `ThingAudioBenefitsManager getFirstGiftInfoWithSuccess:` |
| | `m.wearable.audio.purchase.order` | **`3.0`** | `ThingAudioBenefitsManager getUsageDetailsWithOwnerId:` |
| | `m.wearable.audio.points.rule.get` | `1.0` | `ThingAudioBenefitsManager getPointsRulesWithLanguage:` |
| | `m.life.app.ai.quota.detail` | **`2.0`** | `ThingAudioBenefitsManager getUserQuotaDetailWithSuccess:` |
| | `m.wearable.user.statistics.overview` | `1.0` | `ThingAudioBenefitsManager getUsageStatisticsWithSuccess:` |
| **Config & Templates** | `m.wearable.audio.lang.list` | `1.0` | `ThingAudioConfigurationManager getSupportedLanguagesForScene:` |
| | `m.wearable.audio.translate.lang.list` | `1.0` | `ThingAudioConfigurationManager getTranslationLanguagesForScene:` |
| | `m.wearable.summary.template.recommend.list.get` | `1.0` | `ThingAudioConfigurationManager getRecommendedSummaryTemplatesWithSuccess:` |
| | `m.wearable.summary.template.list.by.category.get` | `1.0` | `ThingAudioConfigurationManager getSummaryTemplatesByCategory:` |
| | `m.wearable.audio.agent.channel` | `1.0` | `ThingAudioConfigurationManager getAgentConfigurationWithObjectId:` |
| | `m.wearable.app.popup.switch.config.get` | `1.0` | `ThingAudioConfigurationManager getFeatureConfigurationWithAppChannel:` |
| | `thing.m.product.ext.prop.batch.get` | `1.0` | `ThingAudioConfigurationManager getDeviceConfigurationWithParams:` |
| | `m.wearable.mindmap.footer.config` | `1.0` | `ThingAudioConfigurationManager getMindMapConfigurationWithSuccess:` |
| **Cloud Sync** | `m.wearable.sync.switch.get` | `1.0` | `ThingAudioCloudSyncManager refreshConfigurationWithSuccess:` |
| | `m.wearable.sync.switch.save` | `1.0` | `ThingAudioCloudSyncManager updateConfigurationWithEnabled:syncType:` |
| **Note & Editing** | `m.wearable.audio.record.detail.query` | `1.0` | Cloud detail query (direct call) |
| | `m.wearable.audio.stt.status` | `1.0` | `ThingAudioNoteManager getProcessingStatusWithRecordId:` |
| | `m.wearable.audio.stt.get` | `1.0` | `ThingAudioNoteManager getTranscriptionWithRecordId:` |
| | `m.wearable.audio.summary.get` | `1.0` | `ThingAudioNoteManager getSummaryWithRecordId:` |
| | `m.wearable.audio.content.edit` | **`2.0`** | `ThingAudioNoteManager updateTranscription/Translation/SpeakerWithRequest:` |
| | `m.wearable.audio.summary.edit` | `1.0` | `ThingAudioNoteManager updateSummaryWithRequest:` |
| | `m.wearable.audio.record.add` | `1.0` | `ThingAudioNoteManager updateRecordInfoWithParams:` |
| | `m.wearable.audio.record.read.update` | `1.0` | `ThingAudioNoteManager markRecordAsReadWithRecordId:visit:` |
| **Action Items & Feedback** | `m.wearable.audio.summary.action.list` | `1.0` | `ThingAudioNoteManager getActionItemsWithRecordId:` |
| | `m.wearable.audio.summary.action.bind` | `1.0` | `ThingAudioNoteManager bindActionItemsWithRequest:` |
| | `m.wearable.audio.summary.action.status.update` | `1.0` | `ThingAudioNoteManager updateActionItemStatusWithRequest:` |
| | `m.wearable.audio.summary.action.delete` | `1.0` | `ThingAudioNoteManager deleteActionItemWithRequest:` |
| | `m.wearable.audio.feedback.tag.list` | `1.0` | `ThingAudioNoteManager getFeedbackTagListWithBizTypes:` |
| | `m.wearable.audio.feedback` | `1.0` | `ThingAudioNoteManager submitFeedbackWithRequest:` |
| | `m.wearable.audio.feedback.get` | `1.0` | `ThingAudioNoteManager getFeedbackDetailWithRecordId:bizTypes:` |
| **Preferences & Hotwords** | `m.wearable.audio.preference.get` / `.update` | `1.0` | `ThingAudioPreferenceManager get/updateUserPreferences` |
| | `m.wearable.hotword.list` / `.add` / `.save` | `1.0` | `ThingAudioPreferenceManager get/add/updatePersonalHotwords` |
| | `m.wearable.hotword.industry.list` / `.save` | `1.0` | `ThingAudioPreferenceManager get/updateIndustries` |
| | `m.wearable.template.prompt.create` / `.update` / `.delete` | `1.0` | `ThingAudioPreferenceManager create/update/deleteCustomTemplate` |
| | `m.wearable.generator.prompt` / `.count` | `1.0` | `ThingAudioPreferenceManager optimizeTemplatePrompt` / `getPromptOptimizeCount` |
| | `m.wearable.template.icon.list` | `1.0` | `ThingAudioPreferenceManager getTemplateIconListWithSuccess:` |
| **Share & Export** | `m.wearable.audio.share.link.query` | `1.0` | `ThingAudioShareManager getShareLinkDetailWithRecordId:` |
| | `m.wearable.audio.stt.share` | `1.0` | `ThingAudioShareManager startLegacyExportWithRecordId:` |
| | `m.wearable.audio.stt.share.link` | **`3.0`** | `ThingAudioShareManager exportDocumentWithRequest:` |
| **TTS & Live Rooms** | `m.wearable.audio.tts.text` | `1.0` | Real-time text-to-TTS MP3 URL (direct call) |
| | `m.wearable.translation.live.room.create` / `.close` | `1.0` | `ThingAudioTranslationManager create/closeLiveRoom` |
| **Commerce / VAS** | `m.ecm.mall.c.vas.mall.get` | **`2.0`** | `ThingAudioCommerceManager getMallInfoWithRequest:` |
| | `m.ecm.mall.c.vas.spu.list` | `1.0` | `ThingAudioCommerceManager getProductsWithRequest:` |
| | `m.ecm.mall.c.vas.sku.list` | **`2.0`** | `ThingAudioCommerceManager getSkusWithRequest:` |
| | `m.wearable.audio.subscription.package` | `1.0` | `ThingAudioCommerceManager getSubscriptionPackagesWithSuccess:` |
| | `m.wearable.product.recommendation.list` | `1.0` | `ThingAudioCommerceManager getRecommendedProductCodesWithAppChannel:` |
| | `m.ecm.brand.c.commodity.recommended.list` | `1.0` | `ThingAudioCommerceManager getRecommendedProductsWithRequest:` |
| | `m.ecm.mall.c.vas.credential.list` | `1.0` | `ThingAudioCommerceManager getCredentialsWithCatalogCode:` |
| | `thing.mall.app.order.list` | `1.0` | `ThingAudioCommerceManager getOrdersWithRequest:` |
| **Device Usage** | `m.wearable.audio.device.usage.get` | `1.0` | Weekly/monthly physical transcription duration (direct call) |
| | `m.wearable.audio.device.usage.range` | `1.0` | Custom range (≤1 year) transcription duration (direct call) |
| **Tags** | `m.wearable.audio.tag.list` / `.add` / `.delete` / `.update` / `.history` | `1.0` | Writes via `updateRecordTagResult:`; history via `ThingAudioNoteManager` |
| **File Library** | `m.life.ai.filebox.user.tags` | `1.0` | `ThingFileLibraryManager fetchTagsWithPageNo:pageSize:` |
| | `m.life.ai.filebox.user.list.search` | `1.0` | `ThingFileLibraryManager searchFilesWithParams:` |

---

## 2. Languages & Summary Templates

### 2.1 Translation Language List `m.wearable.audio.translate.lang.list` (v1.0)

**iOS**

```objc
NSDictionary *postData = @{@"source": @[@"asr-llm"]};
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.translate.lang.list"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result is an array of language objects
} failure:^(NSError *error) {
    // request failed
}];
```

**Android**

```kotlin
val apiParams = ApiParams("m.wearable.audio.translate.lang.list", "1.0").apply {
    putPostData("source", arrayOf("asr-llm")) // or arrayOf("asr-llm-tts")
}
Business().asyncArrayList(apiParams, LangBean::class.java, listener)
```

> **Parameter type verification note**: The legacy direct-call sample passes an array (`@[@"asr-llm"]`), whereas `ThingAudioConfigurationManager` in `TUniAudioDetectManager` sends a string (`@"asr"` / `@"asr-llm"` / `@"asr-llm-tts"`) matching `AINote`. Confirm which schema your target gateway enforces during integration testing.

| `source` Value | Meaning |
| --- | --- |
| `asr` | ASR speech recognition only |
| `asr-llm` | ASR + LLM capabilities |
| `asr-llm-tts` | Includes TTS speech synthesis |

Sample response:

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

### 2.2 Recommended Summary Templates `m.wearable.summary.template.recommend.list.get` (v1.0)

**iOS**

```objc
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.summary.template.recommend.list.get"
                                   postData:nil
                                    version:@"1.0"
                                    success:^(id result) {
    // result is an array of category buckets containing nodeCode / nodeName / templates
} failure:^(NSError *error) {}];
```

Common `nodeCode` values: `recommend`, `universal`, `content_interview`, `industry_expert`.

Template object fields:

| Field | Type | Description |
| --- | --- | --- |
| `id` | `NSString` | Template ID |
| `templateCode` | `NSString` | **Passed to `processRecordTransferResult`'s `templateCode` parameter** |
| `templateName` / `templateDesc` | `NSString` | Display name and description |
| `icon` / `objectKey` | `NSString` | Icon URL and object key |
| `sort` | `NSInteger` | Sort order within bucket (ascending) |
| `customize` / `needColorAdapt` | `BOOL` | Whether custom / requires color adaptation |

For paged lookup by category, use `m.wearable.summary.template.list.by.category.get` v1.0 (`categoryCode`, `pageNo`, `pageSize`).

---

## 3. Record Details, Transcription, Summary & Editing

> ⚠️ **Always trigger transcription, summary, and translation jobs via the Native SDK (`processRecordTransferResult:taskType:`)**. Cloud APIs are strictly for status queries, result retrieval, and content editing.

### 3.1 Record Detail `m.wearable.audio.record.detail.query` (v1.0)

Input: `@{@"recordId": @"ej_PHONE_IMPORT00BIO7kN_1785149135723"}`.

Returns `baseInfo` (`recordId` / `deviceId` / `name` / `recordTime` ms / `duration` s / `syncStatus` / `transcriptionStatus` / `translateStatus` / `summaryStatus` / `summaryImageStatus` / `origLang` / `targetLang`), `fileInfo` (`storageKey` / `cloudBucketName` / `fileName` / `cloudFileId` / `cloudFileSize` / `amplitude`), `encryptionInfo`, and `tags`.

Status codes:

| Field | Values |
| --- | --- |
| `transcriptionStatus` / `translateStatus` | `0` idle, `1` init, `2` processing, `9` succeeded, `100` failed |
| `summaryStatus` | `0`/null not started, `1` init, `2` processing, `9` succeeded, `100` failed |

### 3.2 Transcription & Translation Result `m.wearable.audio.stt.get` (v1.0)

Translations do not use a separate query endpoint; each segment contains its `translation` field.

```objc
NSDictionary *postData = @{@"key": recordId}; // add @"devId": deviceId for device recordings
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.stt.get"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result is an array of segments
} failure:^(NSError *error) {}];
```

Segment fields: `transcript`, `translation`, `timeOffset` (e.g. `"1.69s"` or milliseconds), `speaker` / `speakerId`, `lang`, `startTime` / `endTime`, `requestId`, `words`.

> Rendering tip: some local/bridge responses return serialized JSON strings (`"[...]"` or `"{\"text\":\"[...]\"}"` / `"{\"list\":[...]}"`). Recursively decode JSON and render speaker pills, timestamps, and body text instead of raw JSON.

### 3.3 Summary Result `m.wearable.audio.summary.get` (v1.0)

Input: `@{@"key": recordId}` (optional `devId`).

| Field | Type | Description |
| --- | --- | --- |
| `title` | `String / null` | AI-generated or user-edited title |
| `summary` | `String` | Summary body (typically **Markdown** — render headings/bold/bullets) |
| `outline` | `String / null` | **Serialized JSON string**; decode again for smart chapters & mind map nodes |
| `question` | `String / null` | Serialized JSON string for related Q&A |
| `imageUrl` | `String / null` | Temporary infographic URL |

### 3.4 Incremental Transcript Edit `m.wearable.audio.content.edit` (**v2.0**)

**Important**: v2.0 accepts **incremental segment patches** as a JSON array string where each entry requires `index`:

```json
{
  "key": "ej_PHONE_IMPORT00BIO7kN_1785149135723",
  "devId": "optional_device_id",
  "content": "[{\"index\":0,\"transcript\":\"Edited text\",\"translation\":\"Updated text\",\"speaker\":\"Speaker 1\"}]"
}
```

### 3.5 Summary Edit `m.wearable.audio.summary.edit` (v1.0)

```objc
NSDictionary *content = @{
    @"title": @"AI Agent Data Flywheel",
    @"summary": @"## Overview\n\n- Every AI product needs a data flywheel..."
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

### 3.6 Metadata & Read State

- `m.wearable.audio.record.add` (v1.0): `audioRecordRequest` (JSON string with `recordId`, `name`, optional `ownerId`).
- `m.wearable.audio.record.read.update` (v1.0): `recordId`, `visit` (`1` unread → read, `3` transcribed unread → read).
- `m.wearable.audio.stt.status` (v1.0): `key` (`recordId`), optional `devId`.

---

## 4. Benefits V4.0, Usage V3.0 & Cloud Sync Switch

### 4.1 Account Benefits `m.wearable.audio.account.detail` (**v4.0**)

Input: `@{@"ownerId": ownerId}`. Returns:
- `mixed` (`BOOL`): whether the account holds both minutes and points cards;
- `legacyPlanReminder` (`BOOL`): whether to display a legacy plan notice;
- `cards`: array of benefit cards (`cardType`: `minutes`/`points`, `scope`: `mall`/`device`/`heyThing`, `total`/`used`/`left`, `timeType`: `expire`/`renew`/`refresh`, `timeValue`: `-1` = lifetime).

### 4.2 Quota Verification `m.wearable.audio.account.quota` (v1.0)

Input: `@{@"ownerId": ownerId, @"devId": devId, @"source": @"app" | @"device"}`.
> **Rule**: Phone recordings, local imports, and PC recordings must pass `source = @"app"` and `devId = @""`. Returns `0` unavailable / `1` available / `2` restricted device gift.

### 4.3 Usage / Deduction History `m.wearable.audio.purchase.order` (**v3.0**)

Input: `ownerId`, `offset` (default `0`), `limit` (e.g. `200`). Item fields: `purchaseTime` (ms), `bizType` (`transcribe`/`summary`/`realtime_translate`/`text_translate`), `deductType` (`minutes`/`points`), `amount` (points for `points`, seconds for `minutes`).

### 4.4 Points Rules, HeyThing Quota, Statistics & First Gift

- `m.wearable.audio.points.rule.get` (v1.0): input `lang`; returns `bizType`, `rateDesc`, `rate`, `unit`.
- `m.life.app.ai.quota.detail` (**v2.0**): no business inputs; returns `totalQuota`, `usedPoints`, `remainingPoints`, `pointsSource`, `pointsCenterUrl`.
- `m.wearable.user.statistics.overview` (v1.0): cumulative transcribe minutes, words, summary count, and active days.
- `m.wearable.audio.first.gift` (v1.0): returns `isNewUser`, `quota` (seconds), `ttlDays`, `unit`.

### 4.5 Cloud Sync Switch

- `m.wearable.sync.switch.get` (v1.0): no inputs; returns `enabled`, `syncType` (`all`/`wifi`), `updateTime`.
- `m.wearable.sync.switch.save` (v1.0): `enabled` (BOOL), `syncType` (`"all"` or `"wifi"`). Follow with a confirmation `get`.

---

## 5. Preferences, Hotwords, Custom Templates, Action Items & Feedback

### 5.1 User Preferences & Hotwords

- `m.wearable.audio.preference.get` / `update` (v1.0): `update` sends JSON string `preferences` with `transcribeOptimizeEnabled`, `usePersonalHotword`, `useIndustryHotword`, `autoTranscribeSummaryEnabled`, `defaultSummaryTemplateId` (string), `defaultSummaryLanguage`, `defaultSummarySpeakerEnabled`, `autoTranscribeSummaryMode`, `defaultSummaryImageTextEnabled`.
- `m.wearable.hotword.list` (v1.0): list personal hotwords.
- `m.wearable.hotword.add` (v1.0): `rawText` (newline/comma separated), optional `remark`; returns `added`, `ignoredDuplicate`, `remaining`.
- `m.wearable.hotword.save` (v1.0): JSON array strings `newHotwords`, `updateHotwords`, `deleteHotwords`.
- `m.wearable.hotword.industry.list` / `save` (v1.0): `save` accepts comma-separated `industryCodes`.

### 5.2 Custom Summary Templates

- `m.wearable.template.prompt.create` (v1.0): `templateName`, `prompt`, optional `icon` (`objectKey`).
- `m.wearable.template.prompt.update` (v1.0): `templateId`, optional `templateName` / `prompt` / `icon`.
- `m.wearable.template.prompt.delete` (v1.0): `templateId`.
- `m.wearable.generator.prompt` (v1.0): `prompt` → AI-polished prompt.
- `m.wearable.generator.prompt.count` (v1.0): polish usage count / limit.
- `m.wearable.template.icon.list` (v1.0): available icon list.

### 5.3 Action Items & AI Feedback

- Action items (all v1.0): `m.wearable.audio.summary.action.list` (`recordId`), `.bind` (`recordId`/`actionItemIds`/`gid`/`timeZoneId`), `.status.update` (`recordId`/`actionItemId`/`taskStatus`), `.delete` (`recordId`/`actionItemId`).
- AI feedback (all v1.0): `m.wearable.audio.feedback.tag.list` (`bizTypes`), `m.wearable.audio.feedback` (`recordId`/`bizType`/`feedbackType`/`tagIds`/`remark`), `m.wearable.audio.feedback.get` (`recordId`/`bizTypes`). `bizType`: `1` transcription, `2` summary, `3` mind map.

---

## 6. Document Export v3.0, Real-Time TTS & Live Rooms

### 6.1 Document Export `m.wearable.audio.stt.share.link` (**v3.0**)

Creates an export file and returns a temporary download URL (valid 1 day):

```json
{
  "shareRequest": "{\"key\":\"<recordId>\",\"devId\":\"<optional>\",\"exportType\":\"TRANSCRIPTION\",\"format\":\"pdf\",\"contentOption\":\"ORIGINAL_AND_TRANSLATION\",\"paragraphTime\":true,\"speakerLabel\":true}"
}
```

- `exportType`: `TRANSCRIPTION` | `SUMMARY`
- `format`: `pdf` | `docx` | `md` | `jpg`
- `contentOption` (transcription only): `ORIGINAL` | `TRANSLATION` | `ORIGINAL_AND_TRANSLATION`
- Share link detail: `m.wearable.audio.share.link.query` v1.0 (`recordId`).

### 6.2 Real-Time Text-to-TTS `m.wearable.audio.tts.text` (v1.0)

Does not require the device to be online. Max **500 characters** per request; returns a signed `mp3` URL (~**5 min** TTL):

```objc
NSDictionary *postData = @{@"text": @"What are those concepts?", @"lang": @"en"};
[[ThingSmartRequest new] requestWithApiName:@"m.wearable.audio.tts.text"
                                   postData:postData
                                    version:@"1.0"
                                    success:^(id result) {
    // result.audioUrl / result.expireAt / result.format ("mp3")
} failure:^(NSError *error) {}];
```

### 6.3 Live Translation Rooms

- `m.wearable.translation.live.room.create` (v1.0) → `roomId`, `shareUrl`, `passcode`, `viewerCount`, `expireTime`.
- `m.wearable.translation.live.room.close` (v1.0) → input `roomId`.

---

## 7. Agreements, Commerce & File Library

- **Agreements & Privacy**: `thing.m.app.child.protocol.record` (v1.0), `thing.m.app.child.protocol.agree` (v1.0), `thing.m.app.smart.privacy.setting` (v1.0).
- **Commerce / VAS**: `m.ecm.mall.c.vas.mall.get` (**v2.0**), `m.ecm.mall.c.vas.spu.list` (v1.0), `m.ecm.mall.c.vas.sku.list` (**v2.0**), `m.wearable.audio.subscription.package` (v1.0), `m.wearable.product.recommendation.list` (v1.0), `m.ecm.brand.c.commodity.recommended.list` (v1.0), `m.ecm.mall.c.vas.credential.list` (v1.0), `thing.mall.app.order.list` (v1.0).
- **Filebox**: `m.life.ai.filebox.user.tags` (v1.0, `pageNo`/`pageSize`), `m.life.ai.filebox.user.list.search` (v1.0, tag groups `tag`, `lang`, `topK` 1–100, text/vector weights).

---

## 8. Device Transcription Duration Queries

Physical duration accounting: real-time and file transcription counted separately; deleted records remain counted; failed jobs excluded; in-progress sessions counted after completion; restricted to devices bound to the current account/home.

### 8.1 Weekly / Monthly Duration `m.wearable.audio.device.usage.get` (v1.0)

Input: `@{@"devId": @"<deviceId>"}`. Returns `weekSeconds` (Mon 00:00), `monthSeconds` (1st of month 00:00), `weekStart`, `monthStart`, `endTime`, `timeZone` (device timezone).

### 8.2 Custom Range Duration `m.wearable.audio.device.usage.range` (v1.0)

Input: `devId`, `startTime` (epoch ms), `endTime` (epoch ms, span ≤ **1 year**, not in future), optional `timeZoneId`. Returns `totalSeconds`, `startTime`, `endTime`, `timeZone`.

---

## 9. Recording Tag APIs (v1.0)

Limits: max **10 active tags** per recording (manual tags take priority), max **100 characters** per tag; `tagSource = 0` AI / `1` manual; ascending `sortOrder`.

| API | Parameters | Purpose |
| --- | --- | --- |
| `m.wearable.audio.tag.list` | `recordId` | List all active tags |
| `m.wearable.audio.tag.add` | `recordId`, `tag` | Add one manual tag |
| `m.wearable.audio.tag.delete` | `recordId`, optional `tag` | Soft-delete one tag (omit `tag` to clear all) |
| `m.wearable.audio.tag.update` | `recordId`, `tags` (JSON string) | Must submit complete ordered array |
| `m.wearable.audio.tag.history` | None | Recent ≤30 manual tags (REST: `GET /v1.0/m/wearable/audio/tags/history`) |

---

## 10. Common Cloud Error Codes

| `errorCode` | Trigger | Recommended Handling |
| --- | --- | --- |
| `OVER_LENGTH` | TTS `text` > 500 chars | Split by sentence and call sequentially |
| `TRANSCRIBE_LANG_NOT_SUPPORT` | Unsupported TTS language | Inform the user |
| `TTS_SYNTHESIZE_FAILED` | Cloud synthesis error | Retry at most once |
| `USAGE_TIME_RANGE_INVALID` | Missing or `startTime >= endTime` | Show invalid range error |
| `USAGE_TIME_RANGE_OVER_LIMIT` | Span > 1 year or future `endTime` | Constrain date picker to ≤ 1 year |
| `PERMISSION_DENY` | Device not owned by user/home | Check account-device binding |
| `PARAMS_INVALID` | Empty/invalid tag or order JSON | Validate inputs |
| `NOTE_TAG_TOO_LONG` / `INVALID_CHAR` | Tag > 100 chars or disallowed chars | Sanitize before submitting |
| `NOTE_TAG_LIMIT_EXCEEDED` / `ALREADY_EXISTS` | >10 active tags or duplicate name | Refresh list and warn user |

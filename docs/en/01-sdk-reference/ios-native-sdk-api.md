# Tuya AI Voice iOS Native SDK API Reference

> Designed for iOS Native integrators building completely custom UI without the mini-program runtime.
> **Umbrella header**: `#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>`
> **Legacy entry (100% backward compatible)**: `#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>` (all 62 original method signatures preserved with zero breaking changes)

| Item | Description |
| --- | --- |
| Delivered Pod | **`TUniAudioDetectManager` (`7.11.15`, branch `v7.11.0/develop`)** — single-Pod release for this iteration |
| Unmodified Dependency Pods | `ThingAudioRecordInterface` (`1.14.2`), `ThingAudioRecordModule` (`1.15.14`) — zero code changes |
| Umbrella Header | `<TUniAudioDetectManager/ThingAudioNativeSDK.h>` |
| Architecture | `ThingAudioDetectManagerNative` (62 methods) + `ThingFileLibraryManager` + `Common` layer + **9 independent domain singleton managers** |
| Minimum iOS Target | `TUniAudioDetectManager.podspec`: `iOS 11.0`; `ThingAudioRecordModule`: `iOS 12.0`; `BizBundleDemo Podfile`: `iOS 15.0` |
| System Frameworks | `AVFoundation`, `CoreBluetooth` (declared in `TUniAudioDetectManager.podspec`) |
| Callback Threading | All 9 new modular managers and `ThingFileLibraryManager` **always deliver callbacks on the main thread**; `ThingAudioDetectManagerNative` inherits the underlying service thread (dispatch to main before updating UI) |
| Mini-Program ID Policy | **Zero hardcoded mini-program IDs**: core business APIs require no mini-program ID; binding/channel fields for commerce, recommendations, agent, and feature switches are strictly caller-supplied |

---

## 1. Version Baseline & Pod Integration

### 1.1 Single-Pod Release Strategy

This modular integration uses a **single-Pod incremental release** strategy to avoid coordinated upgrades across lower-level libraries:

- **Modified and released**: `TUniAudioDetectManager` (`7.11.15`, `v7.11.0/develop`).
  - Cloud sync switch refresh and updates (`ThingAudioCloudSyncManager`) call `m.wearable.sync.switch.get` / `save` (v1.0) directly via `ThingAudioNativeRequestClient`, without adding new protocol methods to `ThingAudioRecordInterface` or `ThingAudioRecordModule`.
  - Text-translation TTS callbacks (`ThingAudioTranslationManager`) dynamically bridge `ThingAudioRecordTranslateManagerDelegate` via `respondsToSelector:` and fall back automatically to `ThingAudioDetectManager_textTranslateTtsCompleteNotification` on older underlying versions.
- **Unmodified**: `ThingAudioRecordInterface` (`1.14.2`) and `ThingAudioRecordModule` (`1.15.14`) require no edits or synchronized releases.

### 1.2 Recommended Podfile (Binary Spec Source + Local Dev Override)

`BizBundleDemo` uses the public precompiled xcframework spec source (`tuya-pod-specs.git`) with a local `:path` override for `TUniAudioDetectManager`:

```ruby
source 'https://github.com/CocoaPods/Specs.git'
# Public Tuya precompiled xcframework binary source
source 'https://github.com/tuya/tuya-pod-specs.git'

platform :ios, '15.0'
use_modular_headers!
use_frameworks! :linkage => :static

target 'YourApp' do
  pod 'ThingSmartCryption', :path => './ios_core_sdk'
  pod 'ThingSmartAIVoiceBizBundle', '~> 7.11.0' # 7.11.0.8 pins TUniAudioDetectManager 7.11.15
  # Local source development only; remove for production releases
  pod 'TUniAudioDetectManager', :path => '../../../TuyaSmart/ModulesFlexible/TUNIAudioDetectManager'
end
```

> **Note on `ThingHealthWatchManager`**: `ThingSmartAIVoiceBizBundle` (`7.11.0.x`) depends on both `ThingHealthWatchManager (1.3.14)` and `TUNIWatchManager (1.3.11)`, and `TUNIWatchManager+Ext.h` explicitly imports `ThingHealthWatchManager/ThingWatchStockManager.h`. Therefore **`ThingHealthWatchManager` cannot be stripped individually**. If you lack access to the private `TYHealthWatchManager.git` repository, use the public binary source `tuya-pod-specs.git` or internal `TYSpecsXCFramework` source to fetch precompiled xcframeworks.

### 1.3 Umbrella Header Exports

Import `#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>` to include all public headers:

| Layer | Header | Primary Class / Responsibility |
| --- | --- | --- |
| Existing Core Entry | `ThingAudioDetectManagerNative.h` | `ThingAudioDetectManagerNative`: recording, real-time transcription, offline jobs, file management, offline transfer, import, merge, share, text translation, listeners (62 methods) |
| File Library | `ThingFileLibraryManager.h` | `ThingFileLibraryManager`: cloud filebox tags, hybrid recall search, resumable downloads, local cache |
| Common | `ThingAudioNativeError.h` | `ThingAudioNativeErrorDomain`, `ThingAudioNativeErrorCode` (1001–1012), `ThingAudioNativeMakeError` |
| Common | `ThingAudioBusinessContext.h` | `ThingAudioSourceType`, `ThingAudioBusinessContext` (reuses `ThingAudioBusinessType`) |
| Common | `ThingAudioNativeRequestClient.h` | `ThingAudioNativeRequestClient`: shared ATOP request client (login check + main-thread callbacks) |
| Core Foundation | `ThingAudioAuthorizationManager.h` | `ThingAudioAuthorizationManager`: OS permissions, AI/privacy agreements, device capabilities, non-side-effect availability check |
| Core Foundation | `ThingAudioBenefitsManager.h` | `ThingAudioBenefitsManager`: Benefits V4.0, quota check V1.0, usage details V3.0, points rules, statistics |
| Core Foundation | `ThingAudioConfigurationManager.h` | `ThingAudioConfigurationManager`: languages, summary templates, agent/feature/device/mind-map config, recording config factory |
| Core Foundation | `ThingAudioCloudSyncManager.h` | `ThingAudioCloudSyncManager`: sync switch read/save/confirm, sync trigger, batch downloads, safe cache cleanup |
| Business Domain | `ThingAudioNoteManager.h` | `ThingAudioNoteManager`: dual-save editing (`content.edit` v2.0 / `summary.edit` v1.0), status/results, folders & recycle bin, action items, feedback |
| Business Domain | `ThingAudioTranslationManager.h` | `ThingAudioTranslationManager`: text translation task polling/cancel, TTS callback bridge, live translation room create/close |
| Business Domain | `ThingAudioPreferenceManager.h` | `ThingAudioPreferenceManager`: normalized preferences, personal hotwords, industry preferences, custom templates & AI prompt polish |
| Business Domain | `ThingAudioShareManager.h` | `ThingAudioShareManager`: share links, PDF/DOCX/MD/JPG document export v3.0, safe playable audio URL resolution & cleanup |
| Business Domain | `ThingAudioCommerceManager.h` | `ThingAudioCommerceManager`: VAS mall/SPU/SKU, subscription packages, hardware recommendations, credentials, orders, purchase entry |

---

## 2. Architecture & Foundations

### 2.1 Layered Architecture

```mermaid
flowchart TB
    App["Custom Native UI / BizBundleDemo"]
    Umbrella["ThingAudioNativeSDK.h"]

    subgraph CoreManagers["Core Foundation Layer (4 Singletons)"]
        Auth["ThingAudioAuthorizationManager"]
        Ben["ThingAudioBenefitsManager"]
        Cfg["ThingAudioConfigurationManager"]
        Sync["ThingAudioCloudSyncManager"]
    end

    subgraph BizManagers["Business Domain Layer (5 Singletons)"]
        Note["ThingAudioNoteManager"]
        Trans["ThingAudioTranslationManager"]
        Pref["ThingAudioPreferenceManager"]
        Share["ThingAudioShareManager"]
        Comm["ThingAudioCommerceManager"]
    end

    subgraph Existing["Existing Core Capabilities"]
        Native["ThingAudioDetectManagerNative (62 methods)"]
        FileLib["ThingFileLibraryManager"]
    end

    Common["Common: Error / BusinessContext / RequestClient"]
    Under["Unmodified Pods: ThingAudioRecordInterface + ThingAudioRecordModule + ThingSmartRequest"]

    App --> Umbrella
    Umbrella --> CoreManagers
    Umbrella --> BizManagers
    Umbrella --> Existing
    CoreManagers --> Common
    BizManagers --> Common
    Common --> Under
    Existing --> Under
```

### 2.2 Key Identifier Conventions

| Identifier | Type | Purpose |
| --- | --- | --- |
| `deviceId` | `NSString` | Recording device ID; use `@"PHONE"` for app-originated audio (normalized to empty string for quota checks) |
| `recordId` | `NSString` | Globally unique recording ID (details, tags, cloud queries, edits, share/export, folders, sync event filtering) |
| `fileId` | `long long` | Local database primary key (offline jobs, local result queries, metadata updates, deletion) |
| `asrId` | `long long` | Real-time ASR sentence primary key |
| `sessionId` | `long` | Device offline file transfer session ID |
| `objectKey` | `NSString` | Cloud filebox object identifier and local cache key in `ThingFileLibraryManager` |
| `ownerId` | `NSString` | Owner scope ID (typically stringified `homeId`) used for benefits, quota, and usage history |

### 2.3 Error Domains & Codes

#### A. Modular Native SDK Errors (`ThingAudioNativeErrorDomain`)

```objc
typedef NS_ENUM(NSInteger, ThingAudioNativeErrorCode) {
    ThingAudioNativeErrorInvalidParams = 1001,        // Invalid or missing parameter
    ThingAudioNativeErrorNotLoggedIn = 1002,          // Not logged in or expired session
    ThingAudioNativeErrorPermissionDenied = 1003,     // OS permission denied or restricted
    ThingAudioNativeErrorAIAgreementRequired = 1004,  // AI / privacy agreement not accepted
    ThingAudioNativeErrorDeviceUnsupported = 1005,    // Device offline, unsupported, or missing capability
    ThingAudioNativeErrorBenefitInsufficient = 1006,  // Insufficient benefit balance
    ThingAudioNativeErrorBenefitRestricted = 1007,    // Restricted benefit (e.g. device-bound gift)
    ThingAudioNativeErrorNetwork = 1008,              // Network or ATOP request failure
    ThingAudioNativeErrorInvalidResponse = 1009,      // Unexpected or malformed response payload
    ThingAudioNativeErrorSyncFailed = 1010,           // Cloud sync or download failure
    ThingAudioNativeErrorFileNotFound = 1011,         // Local or remote file not found
    ThingAudioNativeErrorServiceUnavailable = 1012,   // Underlying ThingModule service not registered
};
```

Helper: `ThingAudioNativeMakeError(code, message, underlyingError)`.

#### B. File Library Errors (`ThingFileLibraryErrorDomain`)

| Code | Enum | Description |
| --- | --- | --- |
| 1001 | `ThingFileLibraryErrorNotLoggedIn` | Not logged in or session expired |
| 1002 | `ThingFileLibraryErrorInvalidParams` | Invalid parameter |
| 1003 | `ThingFileLibraryErrorInvalidResponse` | Unexpected response payload |
| 1004 | `ThingFileLibraryErrorNetwork` | Network error (partial bytes kept for resume) |
| 1005 | `ThingFileLibraryErrorInsufficientStorage` | Insufficient disk space |
| 1006 | `ThingFileLibraryErrorFileNotFound` | Cloud object missing (HTTP 404) |
| 1007 | `ThingFileLibraryErrorVerifyFailed` | Size verification failed (local file removed; retry download) |
| 1008 | `ThingFileLibraryErrorURLExpired` | Temporary download URL expired (HTTP 401/403; search again) |
| 1009 | `ThingFileLibraryErrorCancelled` | Cancelled by caller (partial bytes kept) |
| 1010 | `ThingFileLibraryErrorServer` | Other HTTP server error (see `ThingFileLibraryHTTPStatusCodeKey`) |
| 1011 | `ThingFileLibraryErrorLocalIO` | Local file I/O failure |

#### C. Legacy Native Entry Errors (`ThingAudioDetectManagerNativeErrorDomain`)

Code `1` indicates that the underlying `ThingModule` service is unregistered or unavailable; all other errors pass through the underlying SDK `NSError`:

| Group | Code | Enum | Description |
| --- | --- | --- | --- |
| General | 10001 | `ThingAudioRecordInnerError` | Internal error |
| General | 10002 | `ThingAudioRecordPidNotAssociated` | Device PID not bound to an agent |
| General | 10003 | `ThingAudioRecordLanguageError` | Invalid language parameter |
| Network / Transfer | 10011 | `ThingAudioRecordNetworkError` | Network error |
| Network / Transfer | 10012 | `ThingAudioRecordNotExistsError` | Recording does not exist |
| Timeout | 10021 | `ThingAudioRecordTimeoutError` | Operation timed out |
| Timeout | 10022 | `ThingAudioRecordCallHangUpError` | Interrupted by phone call hang-up |
| File | 10031 | `ThingAudioRecordCreateDirectoryError` | Failed to create directory |
| File | 10032 | `ThingAudioRecordCreateFileError` | Failed to create file |
| File | 10033 | `ThingAudioRecordFileRemoteRemoveError` | Remote file deletion failed |
| State | 10041–10049 | `OperateError` / `AlreadyStart` / `AlreadyPause` / `AlreadyResume` / `AlreadyStop` / `AlreadyInRequest` / `DeviceAlreadyInRecord` / `DeviceNotInRecord` / `ResumeNotInPause` | Recording state machine conflict |
| Device | 10061–10064 | `DeviceError` / `DPError` / `DPValueError` / `DeviceNotAllConnect` | Device capability / DP / connection issue |
| Audio | 10071–10075 | `AudioFormatError` / `AudioNotExistsError` / `AudioEngineInitError` / `AudioEngineResumeError` / `AudioEngineInterruptResumeError` | Audio format / engine error |
| Translation | 10100–10101, -1002 | `TranslateCommonError` / `TranslateTTSUrlError` / `TranslateFileNotExistError` | Translation / TTS error |
| Share | 20201–20204 | `ShareSensitiveWordDetected` / `ShareFailed` / `SharePasswordInvalid` / `ShareTranscriptRequired` | Share link validation error |

---

## 3. Common Layer

### 3.1 `ThingAudioBusinessContext`

Shared request context reusing `ThingAudioBusinessType` (`0` Note / `1` Translate) from `ThingAudioRecordInterfaceConstants.h`:

```objc
typedef NS_ENUM(NSInteger, ThingAudioSourceType) {
    ThingAudioSourceTypePhone = 0,   // Phone microphone or system Bluetooth
    ThingAudioSourceTypeDevice = 1,  // Dedicated hardware device (earphone / recorder card)
    ThingAudioSourceTypeImport = 2,  // Local audio import
    ThingAudioSourceTypePC = 3,      // Desktop / PC client recording
};
```

| Property / Method | Type | Description |
| --- | --- | --- |
| `ownerId` | `NSString *` | Home / owner ID |
| `deviceId` | `NSString *` | Device ID (`@"PHONE"` / `@"IMPORT"` / `@"PC"` or empty for app sources) |
| `businessType` | `ThingAudioBusinessType` | `Note (0)` or `Translate (1)` |
| `source` | `ThingAudioSourceType` | Input source category |
| `bindingObjectType` | `NSNumber *` | Commerce / channel binding type (caller-supplied) |
| `bindingObjectCode` | `NSString *` | Commerce / channel binding code (caller-supplied, never hardcoded) |
| `appChannel` | `NSString *` | Feature switch / recommendation channel (caller-supplied, never hardcoded) |
| `-isAppSource` | `BOOL` | Returns `YES` for `Phone`, `Import`, or `PC` |
| `-normalizedQuotaDeviceId` | `NSString *` | Returns `@""` for app sources |
| `-normalizedQuotaSource` | `NSString *` | Returns `@"app"` or `@"device"` |

### 3.2 `ThingAudioNativeRequestClient`

Shared ATOP client backed by `ThingSmartRequest`. Checks login state before dispatching, emits English lifecycle logs, and always invokes `success` / `failure` on the main thread:

```objc
[[ThingAudioNativeRequestClient sharedClient] requestWithAPIName:@"m.wearable.audio.account.detail"
                                                         version:@"4.0"
                                                        postData:@{@"ownerId": ownerId}
                                                         success:^(id _Nullable result) { ... }
                                                         failure:^(NSError *error) { ... }];
```

---

## 4. Authorization & Availability (`ThingAudioAuthorizationManager`)

> Headers: `ThingAudioAuthorizationManager.h`, `ThingAudioAuthorizationModels.h`
> Singleton: `[ThingAudioAuthorizationManager sharedInstance]`

Provides side-effect-free OS permission checks, AI/privacy agreement handling, device capability snapshots, and composite availability verification.

### 4.1 Enums

- **`ThingAudioPermissionType`**: `Microphone (0)`, `Bluetooth (1)`, `LocalNetwork (2)`
- **`ThingAudioPermissionStatus`**: `NotDetermined (0)`, `Authorized (1)`, `Denied (2)`, `Restricted (3)`, `Unsupported (4)`
- **`ThingAudioAIAgreementType`**: `General (0)`, `Transcription (1)`, `Summary (2)`, `Translation (3)`
- **`ThingAudioAIAgreementStatus`**: `Unknown (0)`, `Agreed (1)`, `NotAgreed (2)`
- **`ThingAudioAvailabilitySuggestedAction`**: `None (0)`, `LoginRequired (1)`, `RequestPermission (2)`, `OpenSystemSettings (3)`, `AcceptAIAgreement (4)`, `ConnectDevice (5)`, `PurchaseBenefit (6)`, `SwitchSource (7)`

### 4.2 Core Methods

| Method | Description |
| --- | --- |
| `-queryPermissionStatusForType:` | Synchronously reads permission status without prompting |
| `-requestPermissionForType:completion:` | Requests OS permission and returns updated status on main thread |
| `-queryAIAgreementStatusForType:completion:` | Queries agreement status (`thing.m.app.child.protocol.record` v1.0) |
| `-queryAIAgreementStatusForType:protocolParams:completion:` | Supports custom protocol parameters |
| `-requestAIAgreementForType:completion:` | Records agreement acceptance (`thing.m.app.child.protocol.agree` v1.0) |
| `-requestAIAgreementForType:protocolParams:completion:` | Supports custom protocol parameters |
| `-getPrivacyAgreementWithParams:success:failure:` | Fetches privacy / terms URLs (`thing.m.app.smart.privacy.setting` v1.0) |
| `-getDeviceCapabilitiesForDeviceId:success:failure:` | Queries online/BT state, BLE/Wi-Fi/AP transfer, recording, call translate, TTS, and `configMetas` (`@"PHONE"` returns app-source capabilities) |
| `-checkAvailabilityWithRequest:completion:` | Composite pre-flight check across login, permissions, agreements, device capability, and quota; returns `ThingAudioAvailabilityResult` with prioritized `suggestedAction` |

### 4.3 Example: Pre-Flight Check Before Recording

```objc
ThingAudioBusinessContext *ctx = [ThingAudioBusinessContext new];
ctx.ownerId = ownerId;
ctx.deviceId = deviceId; // @"PHONE" or real device ID
ctx.source = [deviceId isEqualToString:@"PHONE"] ? ThingAudioSourceTypePhone : ThingAudioSourceTypeDevice;
ctx.businessType = ThingAudioBusinessTypeNote;

ThingAudioAvailabilityRequest *req = [ThingAudioAvailabilityRequest new];
req.context = ctx;
req.requiredPermissions = @[@(ThingAudioPermissionTypeMicrophone)];
req.requiredAgreementTypes = @[@(ThingAudioAIAgreementTypeTranscription)];
req.checkDeviceCapability = !ctx.isAppSource;
req.checkBenefit = YES;

[[ThingAudioAuthorizationManager sharedInstance] checkAvailabilityWithRequest:req
                                                                   completion:^(ThingAudioAvailabilityResult *result) {
    if (result.available) {
        // Proceed to start recording
        return;
    }
    // Route user based on result.suggestedAction
    NSLog(@"Unavailable: %@, action=%ld", result.unavailableReasons, (long)result.suggestedAction);
}];
```

---

## 5. Benefits, Quota & Usage (`ThingAudioBenefitsManager`)

> Headers: `ThingAudioBenefitsManager.h`, `ThingAudioBenefitsModels.h`
> Singleton: `[ThingAudioBenefitsManager sharedInstance]`

Modeled directly on **Account Detail V4.0 + Purchase Order V3.0**, supporting **mixed minutes + points** benefit cards.

### 5.1 Methods & Cloud API Mapping

| Method | Cloud API | Return Model |
| --- | --- | --- |
| `-getAccountBenefitsWithOwnerId:success:failure:` | `m.wearable.audio.account.detail` v4.0 | `ThingAudioAccountBenefits` (`mixed`, `legacyPlanReminder`, `cards`) |
| `-refreshBenefitsWithOwnerId:success:failure:` | `m.wearable.audio.account.detail` v4.0 | Refreshes `cachedBenefits` and notifies listeners |
| `-checkQuotaWithRequest:success:failure:` | `m.wearable.audio.account.quota` v1.0 | `ThingAudioQuotaCheckStatus` (`0` Unavailable / `1` Available / `2` RestrictedDeviceGift) |
| `-getFirstGiftInfoWithSuccess:failure:` | `m.wearable.audio.first.gift` v1.0 | `ThingAudioFirstGiftInfo` |
| `-getUsageDetailsWithOwnerId:offset:limit:success:failure:` | `m.wearable.audio.purchase.order` v3.0 | `NSArray<ThingAudioUsageDetailItem *>` |
| `-getPointsRulesWithLanguage:success:failure:` | `m.wearable.audio.points.rule.get` v1.0 | `NSArray<ThingAudioPointsRuleItem *>` |
| `-getUserQuotaDetailWithSuccess:failure:` | `m.life.app.ai.quota.detail` v2.0 | `ThingAudioUserQuotaDetail` (HeyThing unified points) |
| `-getUsageStatisticsWithSuccess:failure:` | `m.wearable.user.statistics.overview` v1.0 | `ThingAudioUsageStatistics` |
| `-addListener:` / `-removeListener:` | Weak listener table | `ThingAudioBenefitsManagerDelegate` |

> **Critical rule**: For `Phone`, `Import`, or `PC` sources, `checkQuotaWithRequest:` automatically sends `source = @"app"` and `devId = @""` so device-bound gifts are never misapplied to app audio.

### 5.2 Key Models

- **`ThingAudioBenefitCard`**: `cardType` (`minutes`/`points`), `type` (`usage`/`day`/`day_locked`/`usage_locked`), `scope` (`mall`/`device`/`heyThing`), `vasType` (`cycle`/`single`), `subscriptionPeriod` (`year`/`month`), `total` / `used` / `left`, `timeType` (`expire`/`renew`/`refresh`), `timeValue` (`-1` lifetime), `subscription`, `deviceName`; helpers `-isPointsCard`, `-isMinutesCard`, `-isUnlimitedLifetime`, `-isExpired`.
- **`ThingAudioUsageDetailItem`**: `purchaseTime` (ms), `bizType` (`transcribe`/`summary`/`realtime_translate`/`text_translate`), `deductType` (`minutes`/`points`), `amount` (points for `points`, seconds for `minutes`).

---

## 6. Configuration & Recording Config Factory (`ThingAudioConfigurationManager`)

> Headers: `ThingAudioConfigurationManager.h`, `ThingAudioConfigurationModels.h`
> Singleton: `[ThingAudioConfigurationManager sharedInstance]`

Replaces hardcoded language tables and recording config assembly without embedding any mini-program IDs or channels.

### 6.1 `ThingAudioScene` Enum

| Enum | Scene | Language Capability `source` |
| --- | --- | --- |
| `ThingAudioSceneMeeting (0)` | Meeting / on-site recording | `asr-llm` |
| `ThingAudioSceneCall (1)` | Call recording | `asr-llm` |
| `ThingAudioSceneRealtime (2)` | Real-time transcription | `asr` |
| `ThingAudioSceneSimultaneous (3)` | Simultaneous interpretation | `asr-llm-tts` |
| `ThingAudioSceneFaceToFace (4)` | Face-to-face translation | `asr-llm-tts` |
| `ThingAudioSceneCallTranslate (5)` | Call translation | `asr-llm-tts` |
| `ThingAudioSceneTextTranslate (6)` | Text translation | `asr-llm` |

### 6.2 Core Methods

| Method | Cloud API / Behavior |
| --- | --- |
| `-getSupportedLanguagesForScene:success:failure:` | `m.wearable.audio.lang.list` v1.0 |
| `-getTranslationLanguagesForScene:success:failure:` | `m.wearable.audio.translate.lang.list` v1.0 |
| `-getRecommendedSummaryTemplatesWithSuccess:failure:` | `m.wearable.summary.template.recommend.list.get` v1.0 |
| `-getSummaryTemplatesByCategory:success:failure:` | `m.wearable.summary.template.list.by.category.get` v1.0 (paged) |
| `-getAgentConfigurationWithObjectId:success:failure:` | `m.wearable.audio.agent.channel` v1.0 (`objectId` required) |
| `-getFeatureConfigurationWithAppChannel:success:failure:` | `m.wearable.app.popup.switch.config.get` v1.0 (`appChannel` required; anonymized property: `ThingAudioFeatureConfiguration.heyThingPoints`) |
| `-getDeviceConfigurationWithParams:success:failure:` | `thing.m.product.ext.prop.batch.get` v1.0 |
| `-getMindMapConfigurationWithSuccess:failure:` | `m.wearable.mindmap.footer.config` v1.0 |
| `-recordingConfigForScene:deviceId:sourceLanguage:targetLanguage:` | Synchronous factory building `ThingAudioRecordConfig` with `recordType`, `businessType`, `audioSource`, `audio3AConfig`, and `ttsConfig` |

> Note: `ThingAudioConfigurationManager` sends `source` as a string (e.g. `@"asr-llm"`). If your backend expects an array payload for `translate.lang.list`, verify against the [Cloud API Reference](./cloud-api-reference.md).

---

## 7. Cloud Sync & Safe Cache Cleanup (`ThingAudioCloudSyncManager`)

> Headers: `ThingAudioCloudSyncManager.h`, `ThingAudioCloudSyncModels.h`
> Singleton: `[ThingAudioCloudSyncManager sharedInstance]`

Manages sync switch updates directly via ATOP **without modifying `ThingAudioRecordModule`**, and protects unuploaded/in-progress recordings during cache cleanup.

| Method | Description |
| --- | --- |
| `-getConfigurationWithSuccess:failure:` | Reads cached sync switch config |
| `-refreshConfigurationWithSuccess:failure:` | Bypasses memory cache, calls `m.wearable.sync.switch.get` v1.0, and notifies listeners |
| `-updateConfigurationWithEnabled:syncType:success:failure:` | Calls `m.wearable.sync.switch.save` v1.0 (`all`/`wifi`), verifies via follow-up `get` (`confirmed = YES/NO`), notifies listeners, and triggers `startSyncWithCompletion:` when enabled |
| `-startSyncWithCompletion:` | Syncs pending local records and pulls remote changes |
| `-downloadAudioWithRecordId:` | Downloads audio for one `recordId` |
| `-batchDownloadAudioWithRecordIds:progress:completion:` | Batch download returning `ThingAudioBatchDownloadResult` |
| `-cancelDownloadAudioWithRecordIds:` | Cancels ongoing downloads |
| `-isSyncing` | Whether a sync cycle is currently running |
| `-getLocalAudioSizeWithSuccess:failure:` | Returns total local audio disk size in bytes |
| `-clearLocalAudioCacheWithCompletion:` | Deletes only **cloud-uploaded** local copies while protecting unuploaded, local-only, failed-upload, and transferring records (`deletedCount`, `protectedCount`, `freedBytes`, `errors`) |
| `-addListener:` / `-removeListener:` | `ThingAudioCloudSyncManagerDelegate` |

---

## 8. AI Note Domain (`ThingAudioNoteManager`)

> Headers: `ThingAudioNoteManager.h`, `ThingAudioNoteModels.h`
> Singleton: `[ThingAudioNoteManager sharedInstance]`

### 8.1 Editing & Dual Persistence

Uses `ThingAudioSaveScope` (`Local` / `LocalAndCloud`) and returns `ThingAudioSaveResult` (`localSaved`, `cloudSaved`, `pendingSync`, `error`):

| Method | Cloud API / Local Behavior |
| --- | --- |
| `-updateTranscriptionWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0** (incremental `items` with required `index`) + local `updateRecognize:` |
| `-updateSummaryWithRequest:completion:` | `m.wearable.audio.summary.edit` v1.0 + local `updateSummary:` |
| `-updateTranslationWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0** + local `updateRecognize:` |
| `-updateSpeakerWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0** + local `updateRecognize:` |
| `-updateRealtimeTranscriptWithParams:success:failure:` | Updates local real-time ASR row |
| `-updateRecordInfoWithParams:ownerId:success:failure:` | Updates local metadata; syncs `m.wearable.audio.record.add` v1.0 when `recordId` and `name` are present |
| `-markRecordAsReadWithRecordId:visit:completion:` | `m.wearable.audio.record.read.update` v1.0 (`visit`: `1` or `3`) |

### 8.2 Cloud Status & Results

| Method | Cloud API |
| --- | --- |
| `-getProcessingStatusWithRecordId:deviceId:success:failure:` | `m.wearable.audio.stt.status` v1.0 (normalized to `ThingAudioTaskStatus`) |
| `-getTranscriptionWithRecordId:deviceId:success:failure:` | `m.wearable.audio.stt.get` v1.0 |
| `-getSummaryWithRecordId:deviceId:success:failure:` | `m.wearable.audio.summary.get` v1.0 |
| `-getTagHistoryWithSuccess:failure:` | `m.wearable.audio.tag.history` v1.0 |

### 8.3 Categories, Folders & Recycle Bin (via `ThingAudioRecordFolderManageInterface`)

- `addFolderListener:` / `removeFolderListener:`
- `getCategoryOverviewWithSuccess:failure:` (status groups, user folders, `UNFILED`, `RECYCLE_BIN`, source groups)
- `queryFilesByCategoryWithParams:success:failure:`
- `createFolderWithName:success:failure:` / `renameFolderWithId:name:success:failure:` / `deleteFolderWithId:success:failure:`
- `moveFilesToFolderWithRecordIds:targetFolderId:success:failure:`
- `moveFilesToRecycleBinWithRecordIds:success:failure:` / `restoreFilesFromRecycleBinWithRecordIds:success:failure:`
- `syncFoldersWithSuccess:failure:`

### 8.4 Action Items & AI Feedback

| Method | Cloud API |
| --- | --- |
| `-getActionItemsWithRecordId:success:failure:` | `m.wearable.audio.summary.action.list` v1.0 |
| `-bindActionItemsWithRequest:success:failure:` | `m.wearable.audio.summary.action.bind` v1.0 |
| `-updateActionItemStatusWithRequest:success:failure:` | `m.wearable.audio.summary.action.status.update` v1.0 |
| `-deleteActionItemWithRequest:success:failure:` | `m.wearable.audio.summary.action.delete` v1.0 |
| `-getFeedbackTagListWithBizTypes:success:failure:` | `m.wearable.audio.feedback.tag.list` v1.0 |
| `-submitFeedbackWithRequest:success:failure:` | `m.wearable.audio.feedback` v1.0 |
| `-getFeedbackDetailWithRecordId:bizTypes:success:failure:` | `m.wearable.audio.feedback.get` v1.0 |

---

## 9. AI Translation Domain (`ThingAudioTranslationManager`)

> Headers: `ThingAudioTranslationManager.h`, `ThingAudioTranslationModels.h`
> Singleton: `[ThingAudioTranslationManager sharedInstance]`

| Method | Description |
| --- | --- |
| `-getTextTranslateResultWithTaskId:success:failure:` | Polls text translation result by `taskId` |
| `-cancelTranslateTask:` / `-cancelAllTranslateTasks` | Cancels single or all active text translation tasks |
| `-addTTSListener:` / `-removeTTSListener:` | Registers `ThingAudioTranslationTTSDelegate` (`-audioTranslationTTSDidComplete:`). Dynamically bridges `ThingAudioRecordTranslateManagerDelegate` when available, falling back to `ThingAudioDetectManager_textTranslateTtsCompleteNotification` |
| `-createLiveRoomWithRequest:success:failure:` | Creates live simultaneous translation room (`m.wearable.translation.live.room.create` v1.0) |
| `-closeLiveRoomWithRoomId:success:failure:` | Closes live room (`m.wearable.translation.live.room.close` v1.0) |

> Start text translation, history list/detail, Send-to-Note, and batch deletion remain on `ThingAudioDetectManagerNative` (Section 14.7).

---

## 10. Preferences, Hotwords & Custom Templates (`ThingAudioPreferenceManager`)

> Headers: `ThingAudioPreferenceManager.h`, `ThingAudioPreferenceModels.h`
> Singleton: `[ThingAudioPreferenceManager sharedInstance]`

`ThingAudioUserPreferences` automatically normalizes legacy single-toggle responses into three explicit booleans: `transcribeOptimizeEnabled`, `usePersonalHotword`, `useIndustryHotword`, plus `autoTranscribeSummaryEnabled`, `defaultSummaryTemplateId` (`NSString` to preserve snowflake ID precision), `defaultSummaryLanguage`, `defaultSummarySpeakerEnabled`, `autoTranscribeSummaryMode` (`SMART_MATCH` / `CUSTOM`), and `defaultSummaryImageTextEnabled`.

| Group | Method | Cloud API |
| --- | --- | --- |
| Preferences | `-getUserPreferencesWithSuccess:failure:` / `-updateUserPreferences:success:failure:` | `m.wearable.audio.preference.get/update` v1.0 |
| Personal Hotwords | `-getPersonalHotwordsWithSuccess:failure:` | `m.wearable.hotword.list` v1.0 |
| Personal Hotwords | `-addPersonalHotwordsWithRawText:remark:success:failure:` | `m.wearable.hotword.add` v1.0 (newline/comma batch) |
| Personal Hotwords | `-updatePersonalHotwordsWithDelta:success:failure:` | `m.wearable.hotword.save` v1.0 (remark updates / deletions) |
| Industries | `-getIndustriesWithSuccess:failure:` / `-updateIndustriesWithCodes:success:failure:` | `m.wearable.hotword.industry.list/save` v1.0 |
| Custom Templates | `-createCustomTemplateWithRequest:success:failure:` / `-update...` / `-delete...` | `m.wearable.template.prompt.create/update/delete` v1.0 |
| AI Prompt Polish | `-optimizeTemplatePrompt:success:failure:` / `-getPromptOptimizeCountWithSuccess:failure:` | `m.wearable.generator.prompt` / `.count` v1.0 |
| Template Icons | `-getTemplateIconListWithSuccess:failure:` | `m.wearable.template.icon.list` v1.0 |

---

## 11. Sharing, Export & Safe Playable Audio (`ThingAudioShareManager`)

> Headers: `ThingAudioShareManager.h`, `ThingAudioShareModels.h`
> Singleton: `[ThingAudioShareManager sharedInstance]`

| Method | Description |
| --- | --- |
| `-createOrUpdateShareLinkWithConfig:success:failure:` | Creates or updates a share link (compatible with legacy `NSString` and newer response models) |
| `-closeShareLinkWithRecordId:success:failure:` | Closes an active share link |
| `-getShareLinkDetailWithRecordId:success:failure:` | Queries share link details (`m.wearable.audio.share.link.query` v1.0) |
| `-startLegacyExportWithRecordId:deviceId:format:success:failure:` | Starts legacy export (`m.wearable.audio.stt.share` v1.0) |
| `-exportDocumentWithRequest:success:failure:` | **Recommended**: exports `PDF`/`DOCX`/`MD`/`JPG` and returns temporary download URL (`m.wearable.audio.stt.share.link` **v3.0**) |
| `-getPlayableAudioURLWithRecordId:success:failure:` | Resolves safe local playable URL (validates relative paths under `Documents/voiceRecord/`, blocks `..` traversal, copies into `NSTemporaryDirectory()/ThingAudioPlayable` when needed) |
| `-cleanupPlayableAudioSafePath:recordId:success:failure:` | Deletes temporary copy (**strictly enforces `NSTemporaryDirectory()` boundary; never deletes originals in `Documents/voiceRecord/`**) |

> **Safety reminder**: Callers storing `safePath` for cleanup in `dealloc` must only delete paths inside `NSTemporaryDirectory()`.

---

## 12. Commerce & VAS (`ThingAudioCommerceManager`)

> Headers: `ThingAudioCommerceManager.h`, `ThingAudioCommerceModels.h`
> Singleton: `[ThingAudioCommerceManager sharedInstance]`

**Zero hardcoded mini-program IDs**: all binding/channel fields (`bindingObjectType`, `bindingObjectCode`, `appChannel`) must be provided by the caller. Checkout UI is owned by the host app.

| Method | Cloud API |
| --- | --- |
| `-getMallInfoWithRequest:success:failure:` | `m.ecm.mall.c.vas.mall.get` **v2.0** |
| `-getProductsWithRequest:success:failure:` | `m.ecm.mall.c.vas.spu.list` v1.0 |
| `-getSkusWithRequest:success:failure:` | `m.ecm.mall.c.vas.sku.list` **v2.0** |
| `-getSubscriptionPackagesWithSuccess:failure:` | `m.wearable.audio.subscription.package` v1.0 |
| `-getRecommendedProductCodesWithAppChannel:position:success:failure:` | `m.wearable.product.recommendation.list` v1.0 |
| `-getRecommendedProductsWithRequest:success:failure:` | `m.ecm.brand.c.commodity.recommended.list` v1.0 |
| `-getCredentialsWithCatalogCode:success:failure:` | `m.ecm.mall.c.vas.credential.list` v1.0 |
| `-getOrdersWithRequest:success:failure:` | `thing.mall.app.order.list` v1.0 |
| `-getPurchaseEntryWithProduct:request:success:failure:` | Builds caller-scoped `ThingAudioPurchaseEntry` descriptor locally |

---

## 13. Cloud File Library (`ThingFileLibraryManager`)

> Headers: `ThingFileLibraryManager.h`, `ThingFileLibraryModels.h`
> Singleton: `[ThingFileLibraryManager sharedInstance]`

Headless filebox API for tag browsing, hybrid text/vector search, resumable downloads, and per-account local storage (`Library/Application Support/ThingFileLibrary/`, excluded from iCloud backup).

| Property / Method | Description |
| --- | --- |
| `maxConcurrentDownloads` | Maximum concurrent downloads (default `2`) |
| `-fetchTagsWithPageNo:pageSize:success:failure:` | Paged tag keys (`m.life.ai.filebox.user.tags` v1.0) |
| `-searchFilesWithParams:success:failure:` | Tag-group / language / `topK` (1–100) / recall weights (`m.life.ai.filebox.user.list.search` v1.0) |
| `-downloadFile:progress:completion:` | Resumable download; on `ThingFileLibraryErrorURLExpired` (1008), re-search to refresh URL |
| `-cancelDownloadWithObjectKey:` / `-isDownloadingObjectKey:` | Cancel download (retaining partial bytes) / check status |
| `-localURLForFile:` / `-localURLForObjectKey:` | Retrieve local file URL (first checks size/uploadTime freshness) |
| `-removeLocalFileWithObjectKey:error:` / `-removeAllLocalFiles` | Remove one or all local files for the current account |
| `-localFilesTotalSize` | Total local bytes including unfinished data |

---

## 14. Existing Core Entry (`ThingAudioDetectManagerNative` — All 62 Methods)

> Header: `<TUniAudioDetectManager/ThingAudioDetectManagerNative.h>`
> Singleton: `[ThingAudioDetectManagerNative sharedInstance]` (`init`/`new` unavailable)

Unlike the earlier trimmed draft, this reference matches the actual public header and documents **all 62 instance methods** unchanged.

### 14.1 Recording Control (7)

| Method Signature | Purpose |
| --- | --- |
| `-recordTransferTaskWithDeviceId:` | Synchronously query active recording task (prevent duplicate starts) |
| `-startAudioRecordingWithDeviceId:config:success:failure:` | Create and start a recording or real-time transcription task |
| `-updateParamsWithDeviceId:config:success:failure:` | Dynamically update language, translation, TTS, source, or 3A mid-recording |
| `-pauseRecordTransferWithDeviceId:success:failure:` | Pause the active recording task |
| `-resumeRecordTransferWithDeviceId:success:failure:` | Resume a paused recording task |
| `-stopRecordTransferWithDeviceId:success:failure:` | Stop and persist the recording task |
| `-switchRecordChannelWithDeviceId:recordChannel:success:failure:` | Switch capture channel (BLE / System BT / Phone Mic) |

#### Common `ThingAudioRecordConfig` Fields

| Field | Type | Description |
| --- | --- | --- |
| `saveDataWhenError` | `BOOL` | Keep recorded data if an error interrupts the session |
| `recordType` | `ThingAudioRecordType` | Call / Meet / Simultaneous / Face-to-Face / Import |
| `transferType` | `ThingAudioRecordTransferType` | `0` offline file transcription, `1` real-time transcription |
| `audioSource` / `audioSourceList` | `ThingAudioSource` / `NSArray` | Primary and multi-source audio inputs |
| `originalLanguage` / `targetLanguage` | `NSString *` | Source / target language codes |
| `needAsr` / `needTranslate` / `needTTS` / `needAmplitude` | `BOOL` | Feature toggles |
| `ttsConfig` / `ttsConfigList` / `ttsEncode` / `ttsPlaybackMode` | — | TTS output, encoding, and playback mode (`nil` = default) |
| `audio3AConfig` | `ThingAudio3AConfig *` | Prefer `[ThingAudio3AConfig optimalConfigForSupportTTS:]` |
| `businessType` | `ThingAudioBusinessType` | `0` Note, `1` Translate |
| `f2fChannel` | `int` | Face-to-Face side: `0` left, `1` right |
| `needAutoRecognize` | `BOOL` | Auto-detect spoken language |
| `controlTimeout` / `dataTimeout` | `int` | Control / audio timeouts in seconds |
| `audioRecordUpstreamFormat` | `NSInteger` | `0` PCM, `1` Opus |
| `startLivingStatus` | `NSInteger` | `0` off, `1` start, `2` update params |
| `forceCreateToken` | `BOOL` | Force token refresh (do not set for Face-to-Face) |

### 14.2 Transcription & Summary (7)

| Method Signature | Purpose |
| --- | --- |
| `-processRecordTransferResult:taskType:progress:success:failure:` | Submit async job (`0` transcribe, `1` summary, `2` translate; auto-syncs & retries once on `AUDIO_RECORD_NOT_EXIST`; **`success` confirms submission only**) |
| `-getRecordTransferRecognizeResult:success:failure:` | Query final transcription/translation text by `fileId` |
| `-getRecordTransferSummaryResult:success:failure:` | Query summary text by `fileId` |
| `-saveRecordTransferRecognizeResult:text:success:failure:` | Save local transcription text (prefer `ThingAudioNoteManager` for dual write) |
| `-saveRecordTransferSummaryResult:text:success:failure:` | Save local summary text |
| `-getRecordTransferRealTimeResult:success:failure:` | Query real-time/historical ASR utterances |
| `-saveRecordTransferRealTimeRecognizeResult:success:failure:` | Update a single real-time ASR row by `asrId` |

### 14.3 File Management (8)

| Method Signature | Purpose |
| --- | --- |
| `-getRecordTransferResultList:success:failure:` | Query stored recording files with filters, sorting, and cursor paging |
| `-getRecordTransferResultDetail:amplitudeMaxCount:success:failure:` | Fetch single file detail by `recordId` |
| `-searchRecordTransferResult:success:failure:` | Hybrid search across title, tags, summary, and transcript (`content`) |
| `-updateRecordTransferResult:success:failure:` | Update file metadata (`fileId` required) |
| `-removeFileList:success:failure:` | Batch delete (`isDeleteAll = YES` removes cloud copy too) |
| `-getAudioFilesSizeWithSuccess:failure:` | Total disk bytes of local audio |
| `-updateRecordTagResult:success:failure:` | Tag operations (`bizType`: `0` add, `1` delete, `2` reorder full array; max 10 tags / 100 chars) |
| `-operateAudioFileSafePath:params:success:failure:` | Create or remove a shareable safe audio copy |

### 14.4 Offline File Transfer (3)

| Method Signature | Purpose |
| --- | --- |
| `-getDeviceOfflineFileStatus:success:failure:` | Query offline file list and download session state |
| `-loadOfflineFileWithDeviceId:channel:sessionId:success:failure:` | Start or resume BLE/AP offline download (`sessionId = 0` starts new session) |
| `-switchModeLoadOfflineFileWithDeviceId:channel:sessionId:success:failure:` | Switch between BLE and AP channels in an existing session |

### 14.5 Audio Import & Cloud Sync (8)

| Method Signature | Purpose |
| --- | --- |
| `-startImportWithSuccess:failure:` | Launch system file picker to import local audio |
| `-retryImportWithSuccess:failure:` | Retry the last failed import task |
| `-cancelImportWithSuccess:failure:` | Cancel the current import task |
| `-cancelRetryWithSuccess:failure:` | Cancel the current retry task |
| `-getAudioImportStatusWithSuccess:failure:` | Query latest import snapshot and failed files |
| `-getCloudSyncSwitchStatusWithSuccess:failure:` | Read sync switch (use `ThingAudioCloudSyncManager` for refresh/save) |
| `-syncNoteRecordWithCompletion:` | Upload pending local Note records and pull cloud updates |
| `-syncDownloadNoteAudioWithRecordId:` | Trigger audio download for a Note `recordId` |

### 14.6 Device, Merge, Share, Floating Window & Quick Entries (10)

| Method Signature | Purpose |
| --- | --- |
| `-getEarPhoneBTConnectedStatus:success:failure:` | Query classic Bluetooth connection state of earphone |
| `-operateEventLimit:limited:success:` | Bridge-compatibility no-op (events are unthrottled in Native mode) |
| `-readyToSetupNativeChannelWithSuccess:` | Bridge-compatibility no-op |
| `-mergeRecordList:success:failure:` | Merge multiple recordings in input order |
| `-cancelMergeRecordListWithSuccess:failure:` | Cancel active merge task |
| `-getFileMergeStatusWithSuccess:failure:` | Query merge task progress snapshot |
| `-operateRecordShareLink:success:failure:` | Create/update/close share link (prefer `ThingAudioShareManager`) |
| `-operateRecordingFloat:success:failure:` | Show or hide native floating recording window |
| `-getQuickEntryListWithSuccess:failure:` | Query widget/shortcut/control-center quick entry status |
| `-setQuickEntryEnabled:success:failure:` | Enable or disable a quick entry |

> **Call Recording (`ThingAudioRecordTypeCall`) Notes**: Ensure the device is `pro_version` (`configMetas[@"tyabiw4jrd"]`), supports recording (`configMetas[@"tyabim4spe"] == 1`), is online live (`ThingSmartDevice.deviceModel.isOnline`), and has classic Bluetooth connected (`-getEarPhoneBTConnectedStatus:`). Set `audioSource` to `ThingEarPhonePro16KStereo` (`21`) and pass `agentId` from `m.wearable.audio.agent.channel` (v1.0) when available. In dual-channel ASR callbacks, `channel == 0` is the remote party and `channel == 1` is self. Pause the active recording task immediately upon runtime errors such as `10061 DeviceError`.

### 14.7 Text Translation & History (5)

| Method Signature | Purpose |
| --- | --- |
| `-startTranslate:success:failure:` | Start text translation (`q` / `from` / `to`) |
| `-getTranslateFileList:success:failure:` | Paged query of translation history |
| `-getTranslateFileDetail:success:failure:` | Single translation record detail |
| `-sendToNote:success:failure:` | Convert translation record into an AI Note and trigger cloud upload |
| `-batchRemoveTranslationFiles:success:failure:` | Batch delete translation history records |

### 14.8 Event Listeners (14 — 7 add/remove pairs)

| Add | Remove | Protocol | Scope |
| --- | --- | --- | --- |
| `addRecordListener:deviceId:` | `removeRecordListener:deviceId:` | `ThingAudioRecordManagerDelegate` | Per device |
| `addOfflineFileListener:deviceId:` | `removeOfflineFileListener:deviceId:` | `ThingAudioRecordFileTransferManagerDelegate` | Per device |
| `addSyncListener:` | `removeSyncListener:` | `ThingAudioRecordSyncManagerDelegate` | Global |
| `addCloudSyncSwitchListener:` | `removeCloudSyncSwitchListener:` | `ThingAudioCloudSyncSwitchManagerDelegate` | Global |
| `addFileImportListener:` | `removeFileImportListener:` | `ThingAudioFileImportManagerDelegate` | Global |
| `addDeviceListener:deviceId:` | `removeDeviceListener:deviceId:` | `ThingAudioRecordDeviceManageManagerDelegate` | Per device |
| `addMergeListener:` | `removeMergeListener:` | `ThingAudiorecordAudioMergeManagerDelegate` | Global |

---

## 15. Common Flows & Enum Reference

### 15.1 Face-to-Face Translation Rules

- Left side uses `f2fChannel = 0`, right side uses `f2fChannel = 1`, each with independent `audioSource`, languages, `needTTS`, and `ttsConfig` (`nil` when `needTTS = NO`).
- Flow: idle/paused → tap one side → `startAudioRecordingWithDeviceId:config:` → tap active side → `pauseRecordTransferWithDeviceId:` → after pause succeeds, switch side and `start` again.
- Never call `resumeRecordTransfer` or `stopRecordTransfer` when switching sides; call `stopRecordTransfer` only when leaving the screen. Do not set `forceCreateToken`.

### 15.2 Recording Tag Rules

- Max **10 active tags** per recording (manual tags prioritized); max **100 characters** per tag.
- `tagSource = 1` manual; `tagSource = 0` AI-generated (AI tags never overwrite manual tags).
- `bizType = 0` add, `1` delete (single item at index 0); `bizType = 2` reorder (must submit **complete ordered array**, index = `sortOrder`).
- Fetch historical manual tags via `[ThingAudioNoteManager sharedInstance] getTagHistoryWithSuccess:failure:`.

### 15.3 Core Enums

- **`ThingAudioRecordState`**: `0` Unknown, `1` Ongoing, `2` Paused, `3` Finish
- **`ThingAudioRecordType`**: `0` Call, `1` Meet, `2` SimultaneousInterpretation, `3` FaceToFace, `5` Audio Import
- **`ThingAudioRecordChannel`**: `0` Opus/BLE, `1` System Bluetooth, `2` Phone Mic
- **`ThingAudioRecordTransferType`**: `0` Offline file transcription, `1` Real-time transcription
- **`ThingAudioBusinessType`**: `0` Note, `1` Translate

---

## 16. Integration Checklist

1. Import `<TUniAudioDetectManager/ThingAudioNativeSDK.h>`; no changes needed in `ThingAudioRecordInterface` or `ThingAudioRecordModule`.
2. Call `recordTransferTaskWithDeviceId:` and `checkAvailabilityWithRequest:` before starting recordings.
3. Distinguish `recordId` (cloud/details/tags/filtering/folders/export) from `fileId` (offline jobs/local results/update/delete).
4. Supply host-owned binding values explicitly when calling `ThingAudioCommerceManager` or agent/feature switch APIs.
5. Pair every `add*Listener` with `remove*Listener` using the exact same instance (and `deviceId`).
6. Dispatch UI updates to the main thread for `ThingAudioDetectManagerNative` callbacks.
7. Only clean up playable audio copies located under `NSTemporaryDirectory()`.
8. Related Docs:
   - [Cloud API Reference (ATOP)](./cloud-api-reference.md)
   - [Transcribe / Summary / Translate Flow Guide](../02-guides/transcribe-summary-translate-flow.md)
   - [BizBundleDemo 4-Tab Architecture Guide](../02-guides/demo-architecture-guide.md)

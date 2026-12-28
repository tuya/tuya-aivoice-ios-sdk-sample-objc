# Tuya AI Voice iOS Native SDK 接口文档

> 面向脱离小程序运行环境、完全自主开发 UI 的 iOS Native 接入方。
> **统一总头文件**：`#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>`
> **兼容原入口**：`#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>`（完整保留 62 个原有方法签名，零破坏性变更）

| 项目 | 说明 |
| --- | --- |
| 交付 Pod | **`TUniAudioDetectManager`（`7.11.15`，分支 `v7.11.0/develop`）** — 本期仅改并发布该单 Pod |
| 未改动依赖 Pod | `ThingAudioRecordInterface`（`1.14.2`）、`ThingAudioRecordModule`（`1.15.14`）保持零改动 |
| 总头文件 | `<TUniAudioDetectManager/ThingAudioNativeSDK.h>` |
| 核心模块架构 | `ThingAudioDetectManagerNative`（62 方法）+ `ThingFileLibraryManager` + `Common` 公共层 + **9 个独立业务单例 Manager** |
| 系统最低版本 | `TUniAudioDetectManager.podspec`：`iOS 11.0`；`ThingAudioRecordModule`：`iOS 12.0`；`BizBundleDemo Podfile`：`iOS 15.0` |
| 系统框架依赖 | `AVFoundation`、`CoreBluetooth`（已在 `TUniAudioDetectManager.podspec` 中声明） |
| 回调线程约定 | 新增 9 个模块化 Manager 及 `ThingFileLibraryManager` **统一在主线程回调**；`ThingAudioDetectManagerNative` 回调线程由底层服务决定，更新 UI 前请切回主线程 |
| 小程序 ID 约束 | **零硬编码小程序 ID**：核心业务无需小程序 ID；商城/推荐/Agent/功能开关等绑定字段均由调用方显式传入 |

---

## 一、版本基线与 Pod 集成

### 1.1 单 Pod 发布与依赖说明

本次 SDK 模块化整合采用 **单 Pod 增量发布** 策略，避免联动升级底层库：

- **改动并发布**：`TUniAudioDetectManager`（`7.11.15`，`v7.11.0/develop`）。
  - 云同步开关刷新与更新（`ThingAudioCloudSyncManager`）直接在 Pod 内通过 `ThingAudioNativeRequestClient` 调用 `m.wearable.sync.switch.get` / `save`（v1.0），不依赖 `ThingAudioRecordInterface` / `ThingAudioRecordModule` 新增协议方法。
  - 文本翻译 TTS 回调（`ThingAudioTranslationManager`）通过动态 `respondsToSelector:` 桥接 `ThingAudioRecordTranslateManagerDelegate`，并在旧底层版本上自动回退监听 `ThingAudioDetectManager_textTranslateTtsCompleteNotification`。
- **保持原样**：`ThingAudioRecordInterface`（`1.14.2`）与 `ThingAudioRecordModule`（`1.15.14`）无需修改或同步发版。

### 1.2 Podfile 配置建议（二进制源 + 本地源码联调）

`BizBundleDemo` 当前使用公有预编译二进制源 `tuya-pod-specs.git` 搭配本地 `:path` 联调 `TUniAudioDetectManager`：

```ruby
source 'https://github.com/CocoaPods/Specs.git'
# tuya 公有源（预编译 xcframework 二进制包）
source 'https://github.com/tuya/tuya-pod-specs.git'

platform :ios, '15.0'
use_modular_headers!
use_frameworks! :linkage => :static

target 'YourApp' do
  pod 'ThingSmartCryption', :path => './ios_core_sdk'
  pod 'ThingSmartAIVoiceBizBundle', '~> 7.11.0' # 7.11.0.8 锁定 TUniAudioDetectManager 7.11.15
  # 仅本地源码联调时添加；正式发版直接随 BizBundle 或指定版本号拉取
  pod 'TUniAudioDetectManager', :path => '../../../TuyaSmart/ModulesFlexible/TUNIAudioDetectManager'
end
```

> **关于 `ThingHealthWatchManager` 依赖提示**：`ThingSmartAIVoiceBizBundle`（`7.11.0.x`）同时依赖 `ThingHealthWatchManager (1.3.14)` 与 `TUNIWatchManager (1.3.11)`，且 `TUNIWatchManager+Ext.h` 硬性引用 `ThingHealthWatchManager/ThingWatchStockManager.h`，因此**不能单独裁剪 `ThingHealthWatchManager`**。若无私有仓 `TYHealthWatchManager.git` 访问权限，请使用公有二进制源 `tuya-pod-specs.git` 或内部 `TYSpecsXCFramework` 源拉取预编译 xcframework。

### 1.3 总头文件导出清单

导入 `#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>` 即可一次引入全部公开接口：

| 分层 | 头文件 | 核心类 / 职责 |
| --- | --- | --- |
| 原有核心入口 | `ThingAudioDetectManagerNative.h` | `ThingAudioDetectManagerNative`：录音、实时转写、离线任务、文件管理、离线传输、导入、合并、分享、文本翻译、事件监听（62 方法） |
| 文件库 | `ThingFileLibraryManager.h` | `ThingFileLibraryManager`：云端文件盒标签、检索召回、断点续传下载与本地缓存管理 |
| 公共层 | `ThingAudioNativeError.h` | `ThingAudioNativeErrorDomain`、`ThingAudioNativeErrorCode`（1001–1012）、`ThingAudioNativeMakeError` |
| 公共层 | `ThingAudioBusinessContext.h` | `ThingAudioSourceType`、`ThingAudioBusinessContext`（复用了 `ThingAudioBusinessType`） |
| 公共层 | `ThingAudioNativeRequestClient.h` | `ThingAudioNativeRequestClient`：统一 ATOP 请求封装（登录校验 + 主线程回调） |
| 核心基础 | `ThingAudioAuthorizationManager.h` | `ThingAudioAuthorizationManager`：系统权限、AI/隐私协议、设备能力与无副作用可用性预检 |
| 核心基础 | `ThingAudioBenefitsManager.h` | `ThingAudioBenefitsManager`：权益详情 V4.0、余额校验 V1.0、消费历史 V3.0、积分规则、统计概览 |
| 核心基础 | `ThingAudioConfigurationManager.h` | `ThingAudioConfigurationManager`：语言列表、总结模板、Agent/开关/设备/导图配置、录音配置工厂 |
| 核心基础 | `ThingAudioCloudSyncManager.h` | `ThingAudioCloudSyncManager`：云同步开关读写确认、同步触发、批量下载、安全缓存清理 |
| 业务模块 | `ThingAudioNoteManager.h` | `ThingAudioNoteManager`：编辑双写（`content.edit` v2.0 / `summary.edit` v1.0）、状态结果、文件夹/回收站、待办、反馈 |
| 业务模块 | `ThingAudioTranslationManager.h` | `ThingAudioTranslationManager`：文本翻译查询/取消、TTS 回调桥接、同传直播间创建/关闭 |
| 业务模块 | `ThingAudioPreferenceManager.h` | `ThingAudioPreferenceManager`：转写偏好归一、个人词库、行业偏好、自定义模板与 AI 润色 |
| 业务模块 | `ThingAudioShareManager.h` | `ThingAudioShareManager`：分享链接、PDF/DOCX/MD/JPG 文档导出 v3.0、安全播放路径解析与清理 |
| 业务模块 | `ThingAudioCommerceManager.h` | `ThingAudioCommerceManager`：VAS 商城/SPU/SKU、订阅套餐、硬件推荐、凭证、订单与购买入口 |

---

## 二、架构总览与基础约定

### 2.1 SDK 分层架构

```mermaid
flowchart TB
    App["客户自研 UI / BizBundleDemo"]
    Umbrella["ThingAudioNativeSDK.h"]

    subgraph CoreManagers["核心基础层（4 个单例 Manager）"]
        Auth["ThingAudioAuthorizationManager"]
        Ben["ThingAudioBenefitsManager"]
        Cfg["ThingAudioConfigurationManager"]
        Sync["ThingAudioCloudSyncManager"]
    end

    subgraph BizManagers["业务领域层（5 个单例 Manager）"]
        Note["ThingAudioNoteManager"]
        Trans["ThingAudioTranslationManager"]
        Pref["ThingAudioPreferenceManager"]
        Share["ThingAudioShareManager"]
        Comm["ThingAudioCommerceManager"]
    end

    subgraph Existing["原有核心能力"]
        Native["ThingAudioDetectManagerNative (62 方法)"]
        FileLib["ThingFileLibraryManager"]
    end

    Common["Common：Error / BusinessContext / RequestClient"]
    Under["底层未改动 Pod：ThingAudioRecordInterface + ThingAudioRecordModule + ThingSmartRequest"]

    App --> Umbrella
    Umbrella --> CoreManagers
    Umbrella --> BizManagers
    Umbrella --> Existing
    CoreManagers --> Common
    BizManagers --> Common
    Common --> Under
    Existing --> Under
```

### 2.2 关键 ID 约定

| ID | 类型 | 作用 |
| --- | --- | --- |
| `deviceId` | `NSString` | 录音设备标识；手机/导入等 App 源使用 `@"PHONE"`（配额校验自动转空串） |
| `recordId` | `NSString` | 业务录音全局唯一 ID（详情、标签、云端查询、编辑、分享、导出、文件夹、同步事件过滤） |
| `fileId` | `long long` | 本地数据库文件主键（发起离线转写/总结/翻译、结果查询、元数据更新、删除） |
| `asrId` | `long long` | 实时 ASR 分句主键 |
| `sessionId` | `long` | 设备离线文件下载会话 ID |
| `objectKey` | `NSString` | `ThingFileLibraryManager` 云端文件唯一标识及本地缓存主键 |
| `ownerId` | `NSString` | 归属 ID（通常为当前家庭 `homeId` 字符串），用于权益详情/余额/消耗历史查询 |

### 2.3 错误域与错误码

#### A. 模块化 Native SDK 错误码（`ThingAudioNativeErrorDomain`）

```objc
typedef NS_ENUM(NSInteger, ThingAudioNativeErrorCode) {
    ThingAudioNativeErrorInvalidParams = 1001,        // 参数缺失或非法
    ThingAudioNativeErrorNotLoggedIn = 1002,          // 未登录或会话过期
    ThingAudioNativeErrorPermissionDenied = 1003,     // 系统权限被拒绝或受限
    ThingAudioNativeErrorAIAgreementRequired = 1004,  // 未同意 AI / 隐私协议
    ThingAudioNativeErrorDeviceUnsupported = 1005,    // 设备离线、不支持或缺少能力
    ThingAudioNativeErrorBenefitInsufficient = 1006,  // 账户权益余额不足
    ThingAudioNativeErrorBenefitRestricted = 1007,    // 权益受限（如设备赠送权益限制）
    ThingAudioNativeErrorNetwork = 1008,              // 网络或 ATOP 请求失败
    ThingAudioNativeErrorInvalidResponse = 1009,      // 响应结构异常
    ThingAudioNativeErrorSyncFailed = 1010,           // 云同步或下载失败
    ThingAudioNativeErrorFileNotFound = 1011,         // 本地或远端文件不存在
    ThingAudioNativeErrorServiceUnavailable = 1012,   // 底层 ThingModule 服务未注册或不可用
};
```

辅助构造：`ThingAudioNativeMakeError(code, message, underlyingError)`。

#### B. 文件库错误码（`ThingFileLibraryErrorDomain`）

| 错误码 | 枚举值 | 说明 |
| --- | --- | --- |
| 1001 | `ThingFileLibraryErrorNotLoggedIn` | 未登录或会话过期 |
| 1002 | `ThingFileLibraryErrorInvalidParams` | 参数非法 |
| 1003 | `ThingFileLibraryErrorInvalidResponse` | 响应结构异常 |
| 1004 | `ThingFileLibraryErrorNetwork` | 网络错误（保留已下载数据，可续传） |
| 1005 | `ThingFileLibraryErrorInsufficientStorage` | 磁盘空间不足 |
| 1006 | `ThingFileLibraryErrorFileNotFound` | 云端文件不存在（HTTP 404） |
| 1007 | `ThingFileLibraryErrorVerifyFailed` | 校验失败（已删本地文件，请重下） |
| 1008 | `ThingFileLibraryErrorURLExpired` | 临时下载链接过期（HTTP 401/403，请重新搜索） |
| 1009 | `ThingFileLibraryErrorCancelled` | 调用方取消（保留已下载数据） |
| 1010 | `ThingFileLibraryErrorServer` | 其他下载服务错误（见 `ThingFileLibraryHTTPStatusCodeKey`） |
| 1011 | `ThingFileLibraryErrorLocalIO` | 本地文件读写失败 |

#### C. 原入口错误域（`ThingAudioDetectManagerNativeErrorDomain`）

错误码 `1` 表示底层 `ThingModule` 服务未注册或不可用；其余错误透传底层 SDK 的 `NSError`：

| 分段 | 错误码 | 枚举值 | 说明 |
| --- | --- | --- | --- |
| 通用 | 10001 | `ThingAudioRecordInnerError` | 内部错误 |
| 通用 | 10002 | `ThingAudioRecordPidNotAssociated` | 设备 PID 未关联 Agent |
| 通用 | 10003 | `ThingAudioRecordLanguageError` | 语言参数错误 |
| 网络/传输 | 10011 | `ThingAudioRecordNetworkError` | 网络错误 |
| 网络/传输 | 10012 | `ThingAudioRecordNotExistsError` | 录音记录不存在 |
| 超时 | 10021 | `ThingAudioRecordTimeoutError` | 操作超时 |
| 超时 | 10022 | `ThingAudioRecordCallHangUpError` | 电话挂断导致中断 |
| 文件 | 10031 | `ThingAudioRecordCreateDirectoryError` | 创建目录失败 |
| 文件 | 10032 | `ThingAudioRecordCreateFileError` | 创建文件失败 |
| 文件 | 10033 | `ThingAudioRecordFileRemoteRemoveError` | 远端文件删除失败 |
| 操作状态 | 10041–10049 | `OperateError` / `AlreadyStart` / `AlreadyPause` / `AlreadyResume` / `AlreadyStop` / `AlreadyInRequest` / `DeviceAlreadyInRecord` / `DeviceNotInRecord` / `ResumeNotInPause` | 录音状态机冲突 |
| 设备 | 10061–10064 | `DeviceError` / `DPError` / `DPValueError` / `DeviceNotAllConnect` | 设备能力/DP/连接异常 |
| 音频 | 10071–10075 | `AudioFormatError` / `AudioNotExistsError` / `AudioEngineInitError` / `AudioEngineResumeError` / `AudioEngineInterruptResumeError` | 音频格式与引擎异常 |
| 翻译 | 10100–10101, -1002 | `TranslateCommonError` / `TranslateTTSUrlError` / `TranslateFileNotExistError` | 翻译与 TTS 异常 |
| 分享 | 20201–20204 | `ShareSensitiveWordDetected` / `ShareFailed` / `SharePasswordInvalid` / `ShareTranscriptRequired` | 分享链接校验失败 |

---

## 三、Common 公共层

### 3.1 `ThingAudioBusinessContext`

统一封装业务上下文，直接复用 `ThingAudioRecordInterfaceConstants.h` 中的 `ThingAudioBusinessType`（`0` Note / `1` Translate）：

```objc
typedef NS_ENUM(NSInteger, ThingAudioSourceType) {
    ThingAudioSourceTypePhone = 0,   // 手机麦克风或系统蓝牙录音
    ThingAudioSourceTypeDevice = 1,  // 专用硬件设备（耳机 / 录音卡）
    ThingAudioSourceTypeImport = 2,  // 本地音频导入
    ThingAudioSourceTypePC = 3,      // PC / 桌面端录音
};
```

| 属性 / 方法 | 类型 | 说明 |
| --- | --- | --- |
| `ownerId` | `NSString *` | 家庭 / 归属 ID |
| `deviceId` | `NSString *` | 设备 ID（App 源可为空或 `@"PHONE"` / `@"IMPORT"` / `@"PC"`） |
| `businessType` | `ThingAudioBusinessType` | `Note (0)` 或 `Translate (1)` |
| `source` | `ThingAudioSourceType` | 音源类别 |
| `bindingObjectType` | `NSNumber *` | 商城/渠道绑定类型（调用方传入） |
| `bindingObjectCode` | `NSString *` | 商城/渠道绑定编码（调用方传入，绝不硬编码） |
| `appChannel` | `NSString *` | 开关/推荐频道标识（调用方传入，绝不硬编码） |
| `-isAppSource` | `BOOL` | 当 `source` 为 `Phone`/`Import`/`PC` 时返回 `YES` |
| `-normalizedQuotaDeviceId` | `NSString *` | 配额接口用 `devId`（App 源返回 `@""`） |
| `-normalizedQuotaSource` | `NSString *` | 配额接口用 `source`（`@"app"` 或 `@"device"`） |

### 3.2 `ThingAudioNativeRequestClient`

所有模块化 Manager 底层共享的 ATOP 请求器（基于 `ThingSmartRequest`），发起前校验登录态，记录英文请求日志，并保证 `success` / `failure` 在主线程回调：

```objc
[[ThingAudioNativeRequestClient sharedClient] requestWithAPIName:@"m.wearable.audio.account.detail"
                                                         version:@"4.0"
                                                        postData:@{@"ownerId": ownerId}
                                                         success:^(id _Nullable result) { ... }
                                                         failure:^(NSError *error) { ... }];
```

---

## 四、授权与可用性预检（`ThingAudioAuthorizationManager`）

> 头文件：`ThingAudioAuthorizationManager.h`、`ThingAudioAuthorizationModels.h`
> 单例：`[ThingAudioAuthorizationManager sharedInstance]`

提供无 UI 副作用的权限查询、AI/隐私协议状态管理、设备能力快照与组合可用性预检。

### 4.1 枚举定义

- **`ThingAudioPermissionType`**：`Microphone (0)`、`Bluetooth (1)`、`LocalNetwork (2)`
- **`ThingAudioPermissionStatus`**：`NotDetermined (0)`、`Authorized (1)`、`Denied (2)`、`Restricted (3)`、`Unsupported (4)`
- **`ThingAudioAIAgreementType`**：`General (0)`、`Transcription (1)`、`Summary (2)`、`Translation (3)`
- **`ThingAudioAIAgreementStatus`**：`Unknown (0)`、`Agreed (1)`、`NotAgreed (2)`
- **`ThingAudioAvailabilitySuggestedAction`**：`None (0)`、`LoginRequired (1)`、`RequestPermission (2)`、`OpenSystemSettings (3)`、`AcceptAIAgreement (4)`、`ConnectDevice (5)`、`PurchaseBenefit (6)`、`SwitchSource (7)`

### 4.2 核心方法

| 方法 | 说明 |
| --- | --- |
| `-queryPermissionStatusForType:` | 同步查询系统权限状态（不触发弹窗） |
| `-requestPermissionForType:completion:` | 申请指定系统权限并主线程返回最新状态 |
| `-queryAIAgreementStatusForType:completion:` | 查询协议状态（`thing.m.app.child.protocol.record` v1.0） |
| `-queryAIAgreementStatusForType:protocolParams:completion:` | 支持传入自定义协议参数查询 |
| `-requestAIAgreementForType:completion:` | 提交同意协议（`thing.m.app.child.protocol.agree` v1.0） |
| `-requestAIAgreementForType:protocolParams:completion:` | 支持传入自定义协议参数提交 |
| `-getPrivacyAgreementWithParams:success:failure:` | 获取隐私/服务协议 URL（`thing.m.app.smart.privacy.setting` v1.0） |
| `-getDeviceCapabilitiesForDeviceId:success:failure:` | 查询设备能力（在线、蓝牙、BLE/Wi-Fi/AP 传输、录音、通话翻译、TTS、configMetas）；传 `@"PHONE"` 自动返回 App 源能力 |
| `-checkAvailabilityWithRequest:completion:` | 组合预检（登录、权限、AI 协议、设备能力、账户权益），返回 `ThingAudioAvailabilityResult` 与最高优先级 `suggestedAction` |

### 4.3 示例：启动录音前组合预检

```objc
ThingAudioBusinessContext *ctx = [ThingAudioBusinessContext new];
ctx.ownerId = ownerId;
ctx.deviceId = deviceId; // @"PHONE" 或真实设备 ID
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
        // 开始录音
        return;
    }
    // 根据 result.suggestedAction 引导登录 / 授权 / 开设置 / 同意协议 / 连设备 / 购买权益 / 切换音源
    NSLog(@"Unavailable: %@, action=%ld", result.unavailableReasons, (long)result.suggestedAction);
}];
```

---

## 五、权益、配额与消耗统计（`ThingAudioBenefitsManager`）

> 头文件：`ThingAudioBenefitsManager.h`、`ThingAudioBenefitsModels.h`
> 单例：`[ThingAudioBenefitsManager sharedInstance]`

基于 **Account Detail V4.0 + Purchase Order V3.0** 建模，同时兼容**分钟卡 + 积分卡**混合权益体系。

### 5.1 核心方法与云端映射

| 方法 | 对应云端 API | 返回模型 |
| --- | --- | --- |
| `-getAccountBenefitsWithOwnerId:success:failure:` | `m.wearable.audio.account.detail` v4.0 | `ThingAudioAccountBenefits`（含 `mixed`、`legacyPlanReminder`、`cards`） |
| `-refreshBenefitsWithOwnerId:success:failure:` | `m.wearable.audio.account.detail` v4.0 | 同上，并更新 `cachedBenefits` 及通知监听者 |
| `-checkQuotaWithRequest:success:failure:` | `m.wearable.audio.account.quota` v1.0 | `ThingAudioQuotaCheckStatus`（`0` 不可用 / `1` 可用 / `2` 仅限设备赠送） |
| `-getFirstGiftInfoWithSuccess:failure:` | `m.wearable.audio.first.gift` v1.0 | `ThingAudioFirstGiftInfo` |
| `-getUsageDetailsWithOwnerId:offset:limit:success:failure:` | `m.wearable.audio.purchase.order` v3.0 | `NSArray<ThingAudioUsageDetailItem *>` |
| `-getPointsRulesWithLanguage:success:failure:` | `m.wearable.audio.points.rule.get` v1.0 | `NSArray<ThingAudioPointsRuleItem *>` |
| `-getUserQuotaDetailWithSuccess:failure:` | `m.life.app.ai.quota.detail` v2.0 | `ThingAudioUserQuotaDetail`（HeyThing 统一积分） |
| `-getUsageStatisticsWithSuccess:failure:` | `m.wearable.user.statistics.overview` v1.0 | `ThingAudioUsageStatistics` |
| `-addListener:` / `-removeListener:` | 内存弱引用监听 | `ThingAudioBenefitsManagerDelegate` |

> **关键规则**：调用 `checkQuotaWithRequest:` 时，若 `source` 为 `Phone` / `Import` / `PC`（App 源），Manager 会**自动发送 `source = @"app"` 与 `devId = @""`**，避免误用设备专属赠送权益。

### 5.2 关键数据模型

- **`ThingAudioBenefitCard`**：`cardType`（`minutes`/`points`）、`type`（`usage`/`day`/`day_locked`/`usage_locked`）、`scope`（`mall`/`device`/`heyThing`）、`vasType`（`cycle`/`single`）、`subscriptionPeriod`（`year`/`month`）、`total` / `used` / `left`、`timeType`（`expire`/`renew`/`refresh`）、`timeValue`（`-1` 永久）、`subscription`、`deviceName`；提供快捷方法 `-isPointsCard`、`-isMinutesCard`、`-isUnlimitedLifetime`、`-isExpired`。
- **`ThingAudioUsageDetailItem`**：`purchaseTime`（毫秒）、`bizType`（`transcribe`/`summary`/`realtime_translate`/`text_translate`）、`deductType`（`minutes`/`points`）、`amount`（积分=点数；分钟=秒）。

---

## 六、配置管理与录音配置工厂（`ThingAudioConfigurationManager`）

> 头文件：`ThingAudioConfigurationManager.h`、`ThingAudioConfigurationModels.h`
> 单例：`[ThingAudioConfigurationManager sharedInstance]`

替代业务层硬编码语言表与参数组装，且不内置任何小程序 ID 或渠道名。

### 6.1 场景枚举 `ThingAudioScene`

| 枚举值 | 场景 | 对应语言能力 `source` |
| --- | --- | --- |
| `ThingAudioSceneMeeting (0)` | 现场/会议录音 | `asr-llm` |
| `ThingAudioSceneCall (1)` | 电话录音 | `asr-llm` |
| `ThingAudioSceneRealtime (2)` | 实时转写 | `asr` |
| `ThingAudioSceneSimultaneous (3)` | 同声传译 | `asr-llm-tts` |
| `ThingAudioSceneFaceToFace (4)` | 面对面翻译 | `asr-llm-tts` |
| `ThingAudioSceneCallTranslate (5)` | 通话翻译 | `asr-llm-tts` |
| `ThingAudioSceneTextTranslate (6)` | 文本翻译 | `asr-llm` |

### 6.2 核心方法

| 方法 | 对应云端 API / 行为 |
| --- | --- |
| `-getSupportedLanguagesForScene:success:failure:` | `m.wearable.audio.lang.list` v1.0 |
| `-getTranslationLanguagesForScene:success:failure:` | `m.wearable.audio.translate.lang.list` v1.0 |
| `-getRecommendedSummaryTemplatesWithSuccess:failure:` | `m.wearable.summary.template.recommend.list.get` v1.0 |
| `-getSummaryTemplatesByCategory:success:failure:` | `m.wearable.summary.template.list.by.category.get` v1.0（分页） |
| `-getAgentConfigurationWithObjectId:success:failure:` | `m.wearable.audio.agent.channel` v1.0（`objectId` 必传） |
| `-getFeatureConfigurationWithAppChannel:success:failure:` | `m.wearable.app.popup.switch.config.get` v1.0（`appChannel` 必传；匿名化说明：`ThingAudioFeatureConfiguration.heyThingPoints`） |
| `-getDeviceConfigurationWithParams:success:failure:` | `thing.m.product.ext.prop.batch.get` v1.0 |
| `-getMindMapConfigurationWithSuccess:failure:` | `m.wearable.mindmap.footer.config` v1.0 |
| `-recordingConfigForScene:deviceId:sourceLanguage:targetLanguage:` | 同步工厂方法，自动装配 `recordType`、`businessType`、`audioSource`、`audio3AConfig`、`ttsConfig` 等 |

> 注意：`ThingAudioConfigurationManager` 调用 `m.wearable.audio.lang.list` 与 `translate.lang.list` 时发送字符串 `source`（例如 `@"asr-llm"`）。若服务端部署环境要求数组参数，请对照 [云端接口文档](./cloud-api-reference.md) 核验。

---

## 七、云同步与本地缓存管理（`ThingAudioCloudSyncManager`）

> 头文件：`ThingAudioCloudSyncManager.h`、`ThingAudioCloudSyncModels.h`
> 单例：`[ThingAudioCloudSyncManager sharedInstance]`

在**不修改底层 `ThingAudioRecordModule`** 的前提下，直接通过 ATOP 实现开关刷新、保存与回读确认，并安全清理已上传音频缓存。

| 方法 | 说明 |
| --- | --- |
| `-getConfigurationWithSuccess:failure:` | 读取当前云同步开关配置（走底层缓存） |
| `-refreshConfigurationWithSuccess:failure:` | 绕过内存缓存，直调 `m.wearable.sync.switch.get` v1.0 刷新并通知监听者 |
| `-updateConfigurationWithEnabled:syncType:success:failure:` | 直调 `m.wearable.sync.switch.save` v1.0（`all`/`wifi`）→ 成功后自动 `get` 回读确认（`confirmed = YES/NO`）→ 通知监听者；开启时自动触发 `startSyncWithCompletion:` |
| `-startSyncWithCompletion:` | 启动待上传记录同步与远端记录拉取 |
| `-downloadAudioWithRecordId:` | 触发单条录音音频下载 |
| `-batchDownloadAudioWithRecordIds:progress:completion:` | 批量下载，返回 `ThingAudioBatchDownloadResult`（成功列表 + 失败映射） |
| `-cancelDownloadAudioWithRecordIds:` | 取消指定录音下载 |
| `-isSyncing` | 当前是否正在执行同步 |
| `-getLocalAudioSizeWithSuccess:failure:` | 查询本地录音占用磁盘字节数 |
| `-clearLocalAudioCacheWithCompletion:` | 安全清理**已上传云端**的本地音频，自动跳过保护未上传、纯本地、上传失败及传输中的记录，返回 `deletedCount`、`protectedCount`、`freedBytes`、`errors` |
| `-addListener:` / `-removeListener:` | `ThingAudioCloudSyncManagerDelegate`（开关变化、上传状态、列表刷新状态） |

---

## 八、AI Note 领域服务（`ThingAudioNoteManager`）

> 头文件：`ThingAudioNoteManager.h`、`ThingAudioNoteModels.h`
> 单例：`[ThingAudioNoteManager sharedInstance]`

### 8.1 编辑与双端持久化

使用 `ThingAudioSaveScope`（`Local` / `LocalAndCloud`）控制保存范围，统一返回 `ThingAudioSaveResult`（`localSaved`、`cloudSaved`、`pendingSync`、`error`）：

| 方法 | 云端 API / 本地行为 |
| --- | --- |
| `-updateTranscriptionWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0**（增量 `items`，每项必带 `index`）+ 本地 `updateRecognize:` |
| `-updateSummaryWithRequest:completion:` | `m.wearable.audio.summary.edit` v1.0 + 本地 `updateSummary:` |
| `-updateTranslationWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0** + 本地 `updateRecognize:` |
| `-updateSpeakerWithRequest:completion:` | `m.wearable.audio.content.edit` **v2.0** + 本地 `updateRecognize:` |
| `-updateRealtimeTranscriptWithParams:success:failure:` | 更新本地实时 ASR 分句 |
| `-updateRecordInfoWithParams:ownerId:success:failure:` | 更新本地元数据；当含 `recordId` 与 `name` 时同步调用 `m.wearable.audio.record.add` v1.0 |
| `-markRecordAsReadWithRecordId:visit:completion:` | `m.wearable.audio.record.read.update` v1.0（`visit`: `1` 或 `3`） |

### 8.2 处理状态与云端结果

| 方法 | 对应云端 API |
| --- | --- |
| `-getProcessingStatusWithRecordId:deviceId:success:failure:` | `m.wearable.audio.stt.status` v1.0（映射为统一 `ThingAudioTaskStatus`） |
| `-getTranscriptionWithRecordId:deviceId:success:failure:` | `m.wearable.audio.stt.get` v1.0 |
| `-getSummaryWithRecordId:deviceId:success:failure:` | `m.wearable.audio.summary.get` v1.0 |
| `-getTagHistoryWithSuccess:failure:` | `m.wearable.audio.tag.history` v1.0 |

### 8.3 分类、文件夹与回收站（透传 `ThingAudioRecordFolderManageInterface`）

| 方法 | 说明 |
| --- | --- |
| `-addFolderListener:` / `-removeFolderListener:` | 监听文件夹增删改与移动事件 |
| `-getCategoryOverviewWithSuccess:failure:` | 纯本地聚合总览（状态分组、用户文件夹、未分类 `UNFILED`、回收站 `RECYCLE_BIN`、来源分组） |
| `-queryFilesByCategoryWithParams:success:failure:` | 纯本地按状态/文件夹/来源筛选 |
| `-createFolderWithName:success:failure:` | 新建文件夹 |
| `-renameFolderWithId:name:success:failure:` | 重命名文件夹 |
| `-deleteFolderWithId:success:failure:` | 删除文件夹 |
| `-moveFilesToFolderWithRecordIds:targetFolderId:success:failure:` | 移动录音（`targetFolderId` 为 nil/空时移回未分类） |
| `-moveFilesToRecycleBinWithRecordIds:success:failure:` | 移入回收站（`RECYCLE_BIN`） |
| `-restoreFilesFromRecycleBinWithRecordIds:success:failure:` | 从回收站恢复 |
| `-syncFoldersWithSuccess:failure:` | 全量同步云端文件夹及归属关系 |

### 8.4 行动项（Action Items）与 AI 反馈

| 方法 | 对应云端 API |
| --- | --- |
| `-getActionItemsWithRecordId:success:failure:` | `m.wearable.audio.summary.action.list` v1.0 |
| `-bindActionItemsWithRequest:success:failure:` | `m.wearable.audio.summary.action.bind` v1.0 |
| `-updateActionItemStatusWithRequest:success:failure:` | `m.wearable.audio.summary.action.status.update` v1.0 |
| `-deleteActionItemWithRequest:success:failure:` | `m.wearable.audio.summary.action.delete` v1.0 |
| `-getFeedbackTagListWithBizTypes:success:failure:` | `m.wearable.audio.feedback.tag.list` v1.0 |
| `-submitFeedbackWithRequest:success:failure:` | `m.wearable.audio.feedback` v1.0 |
| `-getFeedbackDetailWithRecordId:bizTypes:success:failure:` | `m.wearable.audio.feedback.get` v1.0 |

---

## 九、AI 翻译领域服务（`ThingAudioTranslationManager`）

> 头文件：`ThingAudioTranslationManager.h`、`ThingAudioTranslationModels.h`
> 单例：`[ThingAudioTranslationManager sharedInstance]`

| 方法 | 说明 |
| --- | --- |
| `-getTextTranslateResultWithTaskId:success:failure:` | 轮询文本翻译结果 |
| `-cancelTranslateTask:` / `-cancelAllTranslateTasks` | 取消单个或全部文本翻译任务 |
| `-addTTSListener:` / `-removeTTSListener:` | 注册 `ThingAudioTranslationTTSDelegate`（`-audioTranslationTTSDidComplete:`）。优先动态桥接底层 `ThingAudioRecordTranslateManagerDelegate`（含 `taskId`），旧底层版本自动回退监听 `ThingAudioDetectManager_textTranslateTtsCompleteNotification` |
| `-createLiveRoomWithRequest:success:failure:` | 创建同声传译分享直播间（`m.wearable.translation.live.room.create` v1.0） |
| `-closeLiveRoomWithRoomId:success:failure:` | 关闭同传直播间（`m.wearable.translation.live.room.close` v1.0） |

> 注：发起文本翻译、查询翻译历史/详情、发送到 AI Note、批量删除仍直接复用 `ThingAudioDetectManagerNative`（见第十三节）。

---

## 十、偏好、词库与自定义模板（`ThingAudioPreferenceManager`）

> 头文件：`ThingAudioPreferenceManager.h`、`ThingAudioPreferenceModels.h`
> 单例：`[ThingAudioPreferenceManager sharedInstance]`

### 10.1 偏好设置（自动兼容新老字段）

`ThingAudioUserPreferences` 将老版单开关载荷自动归一为 3 个显式布尔开关：
- `transcribeOptimizeEnabled`（口语纠错与可读性优化）
- `usePersonalHotword`（个人词库）
- `useIndustryHotword`（行业词库）
- 以及自动转写总结配置：`autoTranscribeSummaryEnabled`、`defaultSummaryTemplateId`（`NSString` 防雪花 ID 精度丢失）、`defaultSummaryLanguage`、`defaultSummarySpeakerEnabled`、`autoTranscribeSummaryMode`（`SMART_MATCH` / `CUSTOM`）、`defaultSummaryImageTextEnabled`。

### 10.2 核心方法

| 分组 | 方法 | 对应云端 API |
| --- | --- | --- |
| 用户偏好 | `-getUserPreferencesWithSuccess:failure:` / `-updateUserPreferences:success:failure:` | `m.wearable.audio.preference.get/update` v1.0 |
| 个人热词 | `-getPersonalHotwordsWithSuccess:failure:` | `m.wearable.hotword.list` v1.0 |
| 个人热词 | `-addPersonalHotwordsWithRawText:remark:success:failure:` | `m.wearable.hotword.add` v1.0（支持换行/逗号批量） |
| 个人热词 | `-updatePersonalHotwordsWithDelta:success:failure:` | `m.wearable.hotword.save` v1.0（增量备注更新/删除） |
| 行业偏好 | `-getIndustriesWithSuccess:failure:` / `-updateIndustriesWithCodes:success:failure:` | `m.wearable.hotword.industry.list/save` v1.0 |
| 自定义模板 | `-createCustomTemplateWithRequest:success:failure:` | `m.wearable.template.prompt.create` v1.0 |
| 自定义模板 | `-updateCustomTemplateWithRequest:success:failure:` | `m.wearable.template.prompt.update` v1.0 |
| 自定义模板 | `-deleteCustomTemplateWithId:success:failure:` | `m.wearable.template.prompt.delete` v1.0 |
| AI 润色 | `-optimizeTemplatePrompt:success:failure:` / `-getPromptOptimizeCountWithSuccess:failure:` | `m.wearable.generator.prompt` / `.count` v1.0 |
| 模板图标 | `-getTemplateIconListWithSuccess:failure:` | `m.wearable.template.icon.list` v1.0 |

---

## 十一、分享、导出与安全播放路径（`ThingAudioShareManager`）

> 头文件：`ThingAudioShareManager.h`、`ThingAudioShareModels.h`
> 单例：`[ThingAudioShareManager sharedInstance]`

| 方法 | 说明 |
| --- | --- |
| `-createOrUpdateShareLinkWithConfig:success:failure:` | 创建或更新分享链接（兼容底层旧 `NSString` 与新响应对象） |
| `-closeShareLinkWithRecordId:success:failure:` | 关闭指定录音分享链接 |
| `-getShareLinkDetailWithRecordId:success:failure:` | 查询分享详情（`m.wearable.audio.share.link.query` v1.0） |
| `-startLegacyExportWithRecordId:deviceId:format:success:failure:` | 发起旧版导出任务（`m.wearable.audio.stt.share` v1.0） |
| `-exportDocumentWithRequest:success:failure:` | **推荐**：导出 `PDF`/`DOCX`/`MD`/`JPG` 并返回临时下载 URL（`m.wearable.audio.stt.share.link` **v3.0**） |
| `-getPlayableAudioURLWithRecordId:success:failure:` | 解析安全可播放音频 URL（支持相对路径按 `Documents/voiceRecord/` 校验并拒绝 `..` 穿越；缺失时复制至 `NSTemporaryDirectory()/ThingAudioPlayable`） |
| `-cleanupPlayableAudioSafePath:recordId:success:failure:` | 清理临时副本（**严格校验路径位于 `NSTemporaryDirectory()` 内，绝不删除 `Documents/voiceRecord/` 原始录音**） |

> **安全提醒**：调用方持有 `safePath` 并准备在 `dealloc` 中清理时，也应只记录位于 `NSTemporaryDirectory()` 内的副本路径，禁止传入原始录音路径。

---

## 十二、商业化与增值服务（`ThingAudioCommerceManager`）

> 头文件：`ThingAudioCommerceManager.h`、`ThingAudioCommerceModels.h`
> 单例：`[ThingAudioCommerceManager sharedInstance]`

**零硬编码小程序 ID**：所有涉及商城绑定与渠道的方法都要求调用方显式传入 `bindingObjectType`、`bindingObjectCode` 或 `appChannel`。支付 UI 由宿主 App 自行承接。

| 方法 | 对应云端 API |
| --- | --- |
| `-getMallInfoWithRequest:success:failure:` | `m.ecm.mall.c.vas.mall.get` **v2.0** |
| `-getProductsWithRequest:success:failure:` | `m.ecm.mall.c.vas.spu.list` v1.0 |
| `-getSkusWithRequest:success:failure:` | `m.ecm.mall.c.vas.sku.list` **v2.0** |
| `-getSubscriptionPackagesWithSuccess:failure:` | `m.wearable.audio.subscription.package` v1.0 |
| `-getRecommendedProductCodesWithAppChannel:position:success:failure:` | `m.wearable.product.recommendation.list` v1.0 |
| `-getRecommendedProductsWithRequest:success:failure:` | `m.ecm.brand.c.commodity.recommended.list` v1.0 |
| `-getCredentialsWithCatalogCode:success:failure:` | `m.ecm.mall.c.vas.credential.list` v1.0 |
| `-getOrdersWithRequest:success:failure:` | `thing.mall.app.order.list` v1.0 |
| `-getPurchaseEntryWithProduct:request:success:failure:` | 纯本地构造携带调用方绑定信息的购买入口描述符 `ThingAudioPurchaseEntry` |

---

## 十三、云端文件库（`ThingFileLibraryManager`）

> 头文件：`ThingFileLibraryManager.h`、`ThingFileLibraryModels.h`
> 单例：`[ThingFileLibraryManager sharedInstance]`

无 UI 文件盒 SDK，支持标签检索、向量+文本混合召回、断点续传下载与按账号隔离的本地缓存（`Library/Application Support/ThingFileLibrary/`，排除 iCloud 备份）。

| 属性 / 方法 | 说明 |
| --- | --- |
| `maxConcurrentDownloads` | 最大并发下载数，默认 `2` |
| `-fetchTagsWithPageNo:pageSize:success:failure:` | 分页查询标签键（`m.life.ai.filebox.user.tags` v1.0） |
| `-searchFilesWithParams:success:failure:` | 按标签组、语言、`topK`（1–100）、文本/向量权重召回文件（`m.life.ai.filebox.user.list.search` v1.0） |
| `-downloadFile:progress:completion:` | 断点续传下载；若遇到 `ThingFileLibraryErrorURLExpired`（1008），请重新检索获取新 URL 后继续下载 |
| `-cancelDownloadWithObjectKey:` / `-isDownloadingObjectKey:` | 取消下载（保留断点数据）/ 查询下载中状态 |
| `-localURLForFile:` / `-localURLForObjectKey:` | 获取本地文件 URL（前者会校验大小和上传时间是否过期） |
| `-removeLocalFileWithObjectKey:error:` / `-removeAllLocalFiles` | 删除单个或当前账号全部本地文件 |
| `-localFilesTotalSize` | 查询当前账号本地占用总字节数（含未完成断点数据） |

---

## 十四、原有核心入口（`ThingAudioDetectManagerNative` — 完整 62 方法）

> 头文件：`<TUniAudioDetectManager/ThingAudioDetectManagerNative.h>`
> 单例：`[ThingAudioDetectManagerNative sharedInstance]`（线程安全，`init`/`new` 不可用）

此前精简版文档曾隐藏离线传输、音频导入、云同步、合并与快捷入口等方法；**本版本与实际公开头文件对齐，完整列出全部 62 个方法签名**（无任何签名变更）。

### 14.1 录音控制（7 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-recordTransferTaskWithDeviceId:` | 同步查询指定设备当前活动录音任务（进入录音页防重复启动） |
| `-startAudioRecordingWithDeviceId:config:success:failure:` | 创建并启动录音或实时转写任务 |
| `-updateParamsWithDeviceId:config:success:failure:` | 录音中动态更新语言、翻译、TTS、音源或 3A 配置 |
| `-pauseRecordTransferWithDeviceId:success:failure:` | 暂停录音任务 |
| `-resumeRecordTransferWithDeviceId:success:failure:` | 恢复已暂停的录音任务 |
| `-stopRecordTransferWithDeviceId:success:failure:` | 停止并结束录音任务（完成后入库） |
| `-switchRecordChannelWithDeviceId:recordChannel:success:failure:` | 切换录音采集通道（BLE / 系统蓝牙 / 手机麦克风） |

#### `ThingAudioRecordConfig` 常用字段

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `saveDataWhenError` | `BOOL` | 异常时是否保留已录数据 |
| `recordType` | `ThingAudioRecordType` | 录音类型（电话/会议/同传/面对面/导入等） |
| `transferType` | `ThingAudioRecordTransferType` | `0` 文件转写，`1` 实时转写 |
| `audioSource` / `audioSourceList` | `ThingAudioSource` / `NSArray` | 主音源与多音源列表 |
| `originalLanguage` / `targetLanguage` | `NSString *` | 源语言 / 目标语言 |
| `needAsr` / `needTranslate` / `needTTS` / `needAmplitude` | `BOOL` | 实时 ASR、翻译、TTS、振幅开关 |
| `ttsConfig` / `ttsConfigList` / `ttsEncode` / `ttsPlaybackMode` | — | TTS 输出、编码与播报模式（`0` 实时播报 / 仅缓存 / 播报并缓存，nil 为默认） |
| `audio3AConfig` | `ThingAudio3AConfig *` | 降噪/增益/回声消除，推荐 `[ThingAudio3AConfig optimalConfigForSupportTTS:]` |
| `businessType` | `ThingAudioBusinessType` | `0` Note，`1` Translate |
| `f2fChannel` | `int` | 面对面翻译通道：`0` 左侧，`1` 右侧 |
| `needAutoRecognize` | `BOOL` | 是否自动识别语种 |
| `controlTimeout` / `dataTimeout` | `int` | 控制/音频超时（秒） |
| `audioRecordUpstreamFormat` | `NSInteger` | `0` PCM，`1` Opus |
| `startLivingStatus` | `NSInteger` | `0` 未开启，`1` 开启，`2` 更新参数 |
| `forceCreateToken` | `BOOL` | 是否强制刷新 Token（面对面翻译请勿设置） |

### 14.2 转写与总结（7 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-processRecordTransferResult:taskType:progress:success:failure:` | 发起异步任务（`taskType`: `0` 转写 / `1` 总结 / `2` 翻译）。`AUDIO_RECORD_NOT_EXIST` 时内部会自动触发一次同步并重试一次。**`success` 仅代表已提交，最终状态须监听 `uploadStatusResult:`** |
| `-getRecordTransferRecognizeResult:success:failure:` | 按 `fileId` 查询正式转写/翻译结果 |
| `-getRecordTransferSummaryResult:success:failure:` | 按 `fileId` 查询总结结果 |
| `-saveRecordTransferRecognizeResult:text:success:failure:` | 保存本地转写文本（双端编辑推荐使用 `ThingAudioNoteManager`） |
| `-saveRecordTransferSummaryResult:text:success:failure:` | 保存本地总结文本 |
| `-getRecordTransferRealTimeResult:success:failure:` | 查询实时/历史 ASR 分句列表 |
| `-saveRecordTransferRealTimeRecognizeResult:success:failure:` | 按 `asrId` 更新单条实时 ASR 分句 |

> 完整异步状态机与 JSON 解析示例详见 [转写/总结/翻译调用流程指南](../02-guides/transcribe-summary-translate-flow.md)。

### 14.3 文件管理（8 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-getRecordTransferResultList:success:failure:` | 查询已入库录音文件列表（筛选/排序/游标分页） |
| `-getRecordTransferResultDetail:amplitudeMaxCount:success:failure:` | 按 `recordId` 查询单条详情 |
| `-searchRecordTransferResult:success:failure:` | 混合搜索（标题/标签/总结/转写，`content` 关键词） |
| `-updateRecordTransferResult:success:failure:` | 更新文件元数据（`fileId` 必填） |
| `-removeFileList:success:failure:` | 批量删除（`isDeleteAll = YES` 同时删云端） |
| `-getAudioFilesSizeWithSuccess:failure:` | 查询本地音频占用字节数 |
| `-updateRecordTagResult:success:failure:` | 标签操作（`bizType`: `0` 新增、`1` 删除、`2` 排序传完整数组；单条上限 10 个、最长 100 字符） |
| `-operateAudioFileSafePath:params:success:failure:` | 生成/删除可分享安全路径 |

### 14.4 离线文件传输（3 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-getDeviceOfflineFileStatus:success:failure:` | 查询设备离线文件列表及下载会话状态 |
| `-loadOfflineFileWithDeviceId:channel:sessionId:success:failure:` | 通过 BLE/AP 通道启动或继续下载离线录音（`sessionId = 0` 新建会话） |
| `-switchModeLoadOfflineFileWithDeviceId:channel:sessionId:success:failure:` | 在已有会话中切换 BLE/AP 传输通道 |

### 14.5 音频导入与云同步（8 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-startImportWithSuccess:failure:` | 打开系统文件选择器导入本地音频 |
| `-retryImportWithSuccess:failure:` | 重试上次失败导入任务 |
| `-cancelImportWithSuccess:failure:` | 取消当前导入任务 |
| `-cancelRetryWithSuccess:failure:` | 取消重试任务 |
| `-getAudioImportStatusWithSuccess:failure:` | 查询最近导入状态快照与失败文件列表 |
| `-getCloudSyncSwitchStatusWithSuccess:failure:` | 读取云同步开关（需强制刷新或修改请用 `ThingAudioCloudSyncManager`） |
| `-syncNoteRecordWithCompletion:` | 同步待上传 Note 并拉取云端数据 |
| `-syncDownloadNoteAudioWithRecordId:` | 触发指定 Note 音频下载 |

### 14.6 设备、合并、分享、悬浮窗与快捷入口（10 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-getEarPhoneBTConnectedStatus:success:failure:` | 查询耳机系统蓝牙连接状态 |
| `-operateEventLimit:limited:success:` | 兼容小程序桥接的事件节流占位（Native 直通无节流） |
| `-readyToSetupNativeChannelWithSuccess:` | 兼容小程序桥接的通道就绪占位 |
| `-mergeRecordList:success:failure:` | 按输入顺序合并多条录音 |
| `-cancelMergeRecordListWithSuccess:failure:` | 取消合并任务 |
| `-getFileMergeStatusWithSuccess:failure:` | 查询当前合并任务进度快照 |
| `-operateRecordShareLink:success:failure:` | 创建/更新/关闭分享链接（推荐使用 `ThingAudioShareManager` 封装） |
| `-operateRecordingFloat:success:failure:` | 显示或隐藏原生录音悬浮窗 |
| `-getQuickEntryListWithSuccess:failure:` | 查询小组件/快捷方式/控制中心入口状态 |
| `-setQuickEntryEnabled:success:failure:` | 启用或禁用指定快捷入口 |

> **电话录音（`ThingAudioRecordTypeCall`）接入说明**：需确认设备为 `pro_version`（`configMetas[@"tyabiw4jrd"]`）、具备录音能力（`configMetas[@"tyabim4spe"] == 1`）、实时在线（`ThingSmartDevice.deviceModel.isOnline`）且经典蓝牙已连接（`-getEarPhoneBTConnectedStatus:`）；`audioSource` 传 `ThingEarPhonePro16KStereo`（`21`），建议同时传入 `agentId`（通过 `m.wearable.audio.agent.channel` v1.0 获取）。双声道回调中 `channel == 0` 为对方、`channel == 1` 为自己；若录音中收到运行时错误（如 `10061 DeviceError`），应立即暂停当前录音任务。

### 14.7 文本翻译与翻译历史（5 方法）

| 方法签名 | 作用 |
| --- | --- |
| `-startTranslate:success:failure:` | 发起文本翻译（`q` / `from` / `to`） |
| `-getTranslateFileList:success:failure:` | 分页查询翻译历史列表 |
| `-getTranslateFileDetail:success:failure:` | 查询单条翻译记录详情 |
| `-sendToNote:success:failure:` | 将翻译记录转为 AI Note 并触发云端上传 |
| `-batchRemoveTranslationFiles:success:failure:` | 批量删除翻译历史记录 |

### 14.8 事件监听（14 方法，7 对 add/remove）

| 注册 | 移除 | Listener 协议 | 作用域 |
| --- | --- | --- | --- |
| `addRecordListener:deviceId:` | `removeRecordListener:deviceId:` | `ThingAudioRecordManagerDelegate` | 指定设备 |
| `addOfflineFileListener:deviceId:` | `removeOfflineFileListener:deviceId:` | `ThingAudioRecordFileTransferManagerDelegate` | 指定设备 |
| `addSyncListener:` | `removeSyncListener:` | `ThingAudioRecordSyncManagerDelegate` | 全局 |
| `addCloudSyncSwitchListener:` | `removeCloudSyncSwitchListener:` | `ThingAudioCloudSyncSwitchManagerDelegate` | 全局 |
| `addFileImportListener:` | `removeFileImportListener:` | `ThingAudioFileImportManagerDelegate` | 全局 |
| `addDeviceListener:deviceId:` | `removeDeviceListener:deviceId:` | `ThingAudioRecordDeviceManageManagerDelegate` | 指定设备 |
| `addMergeListener:` | `removeMergeListener:` | `ThingAudiorecordAudioMergeManagerDelegate` | 全局 |

> 监听器由调用方强引用持有，销毁前必须用**同一实例**（及同一 `deviceId`）成对移除。

---

## 十五、典型流程速查

### 15.1 面对面翻译（双通道切换）

- 左侧 `f2fChannel = 0`，右侧 `f2fChannel = 1`，各自独立配置 `audioSource`、语言方向、`needTTS` 与 `ttsConfig`（`needTTS = NO` 时保持 `ttsConfig = nil`）。
- 流程：未开始/已暂停 → 点击某一侧调用 `startAudioRecordingWithDeviceId:config:` → 再次点击当前侧调用 `pauseRecordTransferWithDeviceId:` → `pause` 成功后才能切换另一侧重新 `start`。
- **切勿**在左右切换时调用 `resumeRecordTransfer` 或 `stopRecordTransfer`；仅在退出页面时调用 `stopRecordTransfer` 并移除监听。
- 不要设置 `forceCreateToken`，SDK 内部按 `f2fChannel` 维护并复用左右两路 Token。

### 15.2 录音标签核心规则

- 单条录音最多 **10 个**有效标签，手动标签优先占用名额；单个标签最长 **100 字符**。
- `tagSource = 1` 手动添加；`tagSource = 0` AI 生成（AI 生成不会覆盖手动标签）。
- `bizType = 0` 新增、`1` 删除（单次均处理数组首项）；`bizType = 2` 排序（必须传**完整有序数组**，数组下标即 `sortOrder`）。
- 读取历史手动标签请调用 `[ThingAudioNoteManager sharedInstance] getTagHistoryWithSuccess:failure:`。

---

## 十六、枚举参考

### 16.1 录音状态 `ThingAudioRecordState`

| 值 | 含义 |
| --- | --- |
| `0` | 未知 |
| `1` | 录音中（`ThingAudioRecordStateOngoing`） |
| `2` | 已暂停（`ThingAudioRecordStatePaused`） |
| `3` | 已结束（`ThingAudioRecordStateFinish`） |

### 16.2 录音类型 `ThingAudioRecordType`

| 值 | 含义 |
| --- | --- |
| `0` | 电话录音（`Call`） |
| `1` | 会议录音（`Meet`） |
| `2` | 同声传译（`SimultaneousInterpretation`） |
| `3` | 面对面翻译（`FaceToFace`） |
| `5` | 音频导入 |

### 16.3 录音通道 `ThingAudioRecordChannel`

| 值 | 含义 |
| --- | --- |
| `0` | Opus / BLE 通道 |
| `1` | 系统蓝牙通道 |
| `2` | 手机麦克风通道 |

### 16.4 转写类型与业务类型

- `ThingAudioRecordTransferType`：`0` 文件转写（录后转写），`1` 实时转写。
- `ThingAudioBusinessType`：`0` Note，`1` Translate。

---

## 十七、接入检查清单

1. **导入总头文件**：`<TUniAudioDetectManager/ThingAudioNativeSDK.h>`，无需修改底层 `ThingAudioRecordInterface` / `ThingAudioRecordModule`。
2. **启动录音前先查任务并预检**：调用 `recordTransferTaskWithDeviceId:` 防止重复开录，配合 `ThingAudioAuthorizationManager` `checkAvailabilityWithRequest:` 统一检查权限、协议、设备能力与权益。
3. **严格区分 `recordId` 与 `fileId`**：详情、标签、同步状态过滤、云端接口、分享导出、文件夹操作用 `recordId`；离线任务提交、本地结果查询、删除/更新用 `fileId`。
4. **零硬编码小程序 ID**：调用 `ThingAudioCommerceManager` / `getAgentConfigurationWithObjectId:` / `getFeatureConfigurationWithAppChannel:` 时传入宿主自身的绑定参数。
5. **监听成对注册与移除**：`add*` / `remove*` 必须使用同一对象引用（及同一 `deviceId`）。
6. **主线程更新 UI**：`ThingAudioDetectManagerNative` 回调线程不固定；新增 9 个模块化 Manager 已统一主线程回调。
7. **临时播放路径安全清理**：仅删除 `NSTemporaryDirectory()` 内的副本文件，绝不删除 `Documents/voiceRecord/` 下的原始录音。
8. **关联文档**：
   - [涂鸦云端接口文档](./cloud-api-reference.md)
   - [转写 / 总结 / 翻译调用流程](./../02-guides/transcribe-summary-translate-flow.md)
   - [BizBundleDemo 4-Tab 架构与联调指南](./../02-guides/demo-architecture-guide.md)

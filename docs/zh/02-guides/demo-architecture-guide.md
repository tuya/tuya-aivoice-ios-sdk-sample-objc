# BizBundleDemo 4-Tab 架构与高保真 Native 页面指南

本文记录 `BizBundleDemo`（分支 `feature/arch-optimization`）围绕 `TUniAudioDetectManager`（`7.11.15`）重构后的 **4-Tab 纯 Native 架构**、页面模块清单、本地单 Pod 联调方式及审核修复的关键安全边界。

---

## 1. 整体 4-Tab 导航结构

`MainTabBarController` 统一使用 `AINativeTheme`（支持浅/深色动态语义色），共包含 4 个主 Tab，并将设备列表、家庭管理、配网功能并入「我的」Tab 作为独立菜单项：

```mermaid
flowchart LR
    Tab["MainTabBarController"] --> T1["Tab 1：AI Note\nAINoteHomeViewController"]
    Tab --> T2["Tab 2：AI Translate\nAITranslateHomeViewController"]
    Tab --> T3["Tab 3：AI 心声\nEmotionChatViewController"]
    Tab --> T4["Tab 4：我的\nMineViewController"]

    T1 --> N1["录音页：AINoteRecordingVC"]
    T1 --> N2["详情页：AINoteDetailVC"]
    T1 --> N3["工具中心：AINoteToolsVC"]

    T2 --> R1["面对面：AITranslateFaceToFaceVC"]
    T2 --> R2["同声传译：AITranslateSimultaneousVC"]
    T2 --> R3["通话翻译：AITranslateCallVC"]
    T2 --> R4["历史/详情：AITranslateHistory(Detail)VC"]

    T4 --> M1["设备列表 / 家庭管理 / 添加配网"]
    T4 --> M2["权益中心 / 云同步 / 偏好词库 / 自定义模板 / 权限授权"]
```

> Xcode 工程 `tuya-aivoice-ios-sdk-sample-objc.xcodeproj` 采用 `objectVersion = 77` 的 `PBXFileSystemSynchronizedRootGroup`，`tuya-aivoice-ios-sdk-sample-objc/` 下的新增 `.h/.m` 会自动纳入 Target，无需手动编辑 `project.pbxproj`。

---

## 2. 各 Tab 页面与文件清单

### 2.1 共享主题（`Views/Common/`）

- `AINativeTheme.{h,m}`：全局浅/深色动态色板、字号与等宽数字排版、卡片/胶囊/渐变按钮/徽标/底部弹层样式、`applyNavigationBarAppearance:` 与 `applyTabBarAppearance:`、字节与时长格式化工具。

### 2.2 Tab 1：AI Note（`Views/AINote/`）

高保真还原 `AINote` 小程序核心视觉与业务流程（已按精简需求移除顶部 `文件 / 我的` 子切换栏与底部 AI 助手悬浮输入框）：

| 文件 | 职责与亮点 |
| --- | --- |
| `AINoteHomeViewController.{h,m}` | 顶部标题、**耳机在线/主动回连胶囊**与积分入口、`开始录音`/`电话录音`（含 Pro 耳机在线/经典蓝牙校验与立即回连弹窗）/`导入音频` hero 卡片、分类/文件夹/回收站下拉与搜索（`ThingAudioNoteManager`）、活动录音横幅、文件卡片列表（左滑操作 + **长按多选移动/删除**） |
| `AINoteRecordingViewController.{h,m}` | 极简 `#F7F8FA` 画布、超大等宽 `00:00:00` 计时器、**`AINoteScrollingWaveformView` 蓝青渐变实时滚动声波 + 红色游标线与时间尺**、蓝紫粉渐变 `AI 实时转写` 展开/收起胶囊、底部三栏控制栏（音源切换 / 开始暂停继续 / 完成） |
| `AINoteDetailViewController.{h,m}` | 导航栏居中 **圆角胶囊播放器**（下载 / 播放暂停 / 可点击 Seek 波形条）、下划线 **`转写 / 总结 / 思维导图`** 三栏、标题+元信息+`+ 添加`标签行、**可展开「智能章节」卡片**、马卡龙色说话人胶囊；**完整 JSON 解包与 Markdown 渲染（屏蔽原始 JSON）**；**`AINoteAIEmptyView` 空态图 + 生成按钮** |
| `AINoteGenerateSheetViewController.{h,m}` | **3 步生成与模板弹层**：① 生成转写与总结（智能匹配 / 自定义）→ ② 选择模板（横向卡片 + 总结语言 / 区分说话人 / 图文总结开关）→ ③ 更多模板（模板推荐 / 我的模板双列网格） |
| `AINoteMoreSheetViewController.{h,m}` | **分组「更多」弹层**：分享（分享链接 / 导出）、内容管理（移至文件夹 / 编辑 / 查找替换 / 翻译转写 / 重新转写 / 重新总结）、删除（移除本地音频 / 删除） |
| `AINoteToolsViewController.{h,m}` | 3-Tab 工具中心：离线传输（BLE/AP 进度与通道切换）、本地音频导入（进度/重试/取消/失败列表）、多选录音合并 |
| `AINoteCategoryBar.{h,m}`、`AINoteFileCell.{h,m}`、`AINoteRecordingBannerView.{h,m}`、`AINoteTheme.{h,m}` | 分类条、高保真文件卡片、活动录音悬浮横幅与 AI Note 专属配色 |

### 2.3 Tab 2：AI Translate（`Views/AITranslate/`）

高保真还原 `AITranslate` 小程序全部核心翻译场景：

| 文件 | 职责与亮点 |
| --- | --- |
| `AITranslateHomeViewController.{h,m}` | 顶部设备徽标（**实时在线态与点击回连/扫描附近耳机**）与历史入口、内嵌柔蓝 **文本翻译卡片**（1500 字输入、语言切换、复制、TTS 播放/停止）、同声传译/面对面/通话翻译 Hero 卡片、近期历史预览 |
| `AITranslateFaceToFaceViewController.{h,m}` | 支持普通与 **180° 顶部翻转分屏模式**、**耳机品类筛选与 `<deviceName> ⇌` 切换**、左右独立 `f2fChannel` 开关、单句 TTS 重播、TTS 播报模式与输出切换、发送到 AI Note |
| `AITranslateSimultaneousViewController.{h,m}` | 实时双语字幕流、回到底部提示胶囊、录音中切换语言（`updateParamsWithDeviceId:`）、右下角 TTS 播放开关（已移除右上角直播分享二维码）；支持 **`callRecordingMode` 电话录音模式**（`【自己】`/`【对方】` 双声道标签与报错自动暂停任务） |
| `AITranslateCallViewController.{h,m}` | 通话翻译前置能力检查卡（BLE 在线 / 蓝牙音频 / 权限与协议状态）、设备切换、双语字幕与错误码提示（`10061` / `10022`） |
| `AITranslateHistoryViewController.{h,m}`、`AITranslateHistoryDetailViewController.{h,m}` | 分类筛选、分页列表、多选批量删除、左滑发送到 AI Note；详情页采用小程序风格 **顶栏迷你播放器胶囊 + 可展开浮动播放面板**、对话记录保留左右气泡与单句 TTS 回放、底部悬浮 `发送到note总结` 胶囊按钮 |
| `AITranslateService.{h,m}`、`AITranslateStyle.{h,m}`、`AITranslateComponents.{h,m}` | SDK 桥接封装（动态兼容 TTS delegate 与旧通知且防重复分发）、设计令牌与可搜索语言选择器 |

### 2.4 Tab 3：AI 心声（`Views/EmotionChat/`）

直接复用现有 `EmotionChatViewController` 与 `EmotionAIStreamService`，接入流程见 [AI 智能体 iOS 接入指南](./ai-agent-ios-guide.md)。

### 2.5 Tab 4：我的（`Views/Mine/`）

`MineViewController` 继承 `UIViewController` + `UITableViewStyleInsetGrouped`（使用 `UITableViewAutomaticDimension` 动态分组头高与 `viewDidLayoutSubviews` 动态 `tableHeaderView` 高度，避免标题重叠）：

- **顶部资料与权益卡**：头像/昵称编辑、蓝紫渐变权益卡（`ThingAudioBenefitsManager` v4.0 + HeyThing 积分兜底）、4 列用量统计。
- **设备与家庭分组**：`设备列表`（`DeviceManagementViewController` 全宽对称卡片、云端刷新与下拉刷新、离线一键主动回连、点击跳转设备小程序面板 `ThingPanelProtocol`、长按管理重命名/删除）、`蓝牙耳机激活（入门版）`（自动拉取 `m.thing.product.activatable.get` v1.0，默认回退 PID `hztiq4li`）、`家庭管理`（`ThingFamilyProtocol gotoFamilyManagement`）、`添加设备 / 配网`（`ActivatorService` & `CustomBLEPairingViewController`）。
- **AI 与同步设置（5 个子页面）**：
  - `MineBenefitsViewController.{h,m}`：权益卡片明细、消耗历史 V3.0、积分规则
  - `MineCloudSyncViewController.{h,m}`：云同步开关（二次确认关闭）、仅 Wi-Fi 同步、手动同步、缓存大小与安全清理
  - `MinePreferencesViewController.{h,m}`：3 个独立优化开关、个人热词 CRUD、行业偏好选择保存
  - `MineCustomTemplatesViewController.{h,m}`：自定义/推荐模板列表、新建编辑与 AI 提示词润色（含次数徽标）
  - `MinePermissionsViewController.{h,m}`：麦克风/蓝牙/本地网络权限状态与申请、AI 协议同意、设备能力快照与一键可用性预检

---

## 3. 依赖与本地联调配置

`BizBundleDemo/Podfile` 当前采用**公有预编译二进制源 + 单 Pod 本地源码联调**方案：

```ruby
source 'https://github.com/CocoaPods/Specs.git'
source 'https://github.com/tuya/tuya-pod-specs.git'

pod 'ThingSmartAIVoiceBizBundle', '~> 7.11.0' # 解析为 7.11.0.8
pod 'TUniAudioDetectManager', :path => '../../../TuyaSmart/ModulesFlexible/TUNIAudioDetectManager' # 7.11.15
```

关键版本（来自 `Podfile.lock` 实测）：
- `ThingSmartAIVoiceBizBundle`：`7.11.0.8`（二进制包）
- `TUniAudioDetectManager`：`7.11.15`（本地 `:path`）
- `ThingAudioRecordInterface`：`1.14.2`（二进制包，未改动）
- `ThingAudioRecordModule`：`1.15.14`（二进制包，未改动）
- `ThingHealthWatchManager`：`1.3.14`（二进制包，无需私有仓权限，且因 `TUNIWatchManager` 硬依赖不可单独裁剪）
- `ThingSmartStreamChannelKit`：`2.6.4`、`ThingSmartStreamBizKit`：`2.4.0`

---

## 4. 审核沉淀的关键安全与稳定性实践

| 维度 | 实践说明 |
| --- | --- |
| **音频原件防误删** | `ThingAudioShareManager` 与 `AINoteDetailViewController` 均严格校验路径位于 `NSTemporaryDirectory()`（含规范化与符号链接解析）且拒绝 `..` 路径穿越；绝不删除 `Documents/voiceRecord/` 原始录音 |
| **定时器零循环引用** | `AITranslateCallViewController` 与 `AITranslateSimultaneousViewController` 均采用 weak `NSTimer` block 形式，并在 `viewDidDisappear:` 处理 pop/dismiss 时的会话收尾 |
| **TTS 防重复回调** | `AITranslateService` 在已注册原生 delegate 时自动忽略旧版 `NSNotification`，防止同一句译文播报两次 |
| **UITableView 复用卫生** | `MinePreferencesViewController` 等列表复用 cell 时重置 `textAlignment`，避免居中按钮样式串行 |

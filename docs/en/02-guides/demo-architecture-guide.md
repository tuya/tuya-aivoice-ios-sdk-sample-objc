# BizBundleDemo 4-Tab Architecture & High-Fidelity Native UI Guide

Documents the refactored **4-Tab pure Native architecture** of `BizBundleDemo` (branch `feature/arch-optimization`) powered by `TUniAudioDetectManager` (`7.11.15`), including view controller inventory, single-Pod local integration, and key safety practices verified during review.

---

## 1. 4-Tab Navigation Structure

`MainTabBarController` applies `AINativeTheme` (adaptive light/dark palette) across 4 primary tabs, merging Device List, Family Management, and Pairing into the **Mine** tab as standalone menu entries:

```mermaid
flowchart LR
    Tab["MainTabBarController"] --> T1["Tab 1: AI Note\nAINoteHomeViewController"]
    Tab --> T2["Tab 2: AI Translate\nAITranslateHomeViewController"]
    Tab --> T3["Tab 3: AI Voice Chat\nEmotionChatViewController"]
    Tab --> T4["Tab 4: Mine\nMineViewController"]

    T1 --> N1["Recording: AINoteRecordingVC"]
    T1 --> N2["Detail: AINoteDetailVC"]
    T1 --> N3["Tools: AINoteToolsVC"]

    T2 --> R1["Face-to-Face: AITranslateFaceToFaceVC"]
    T2 --> R2["Simultaneous: AITranslateSimultaneousVC"]
    T2 --> R3["Call Translate: AITranslateCallVC"]
    T2 --> R4["History/Detail: AITranslateHistory(Detail)VC"]

    T4 --> M1["Devices / Families / Pairing"]
    T4 --> M2["Benefits / Cloud Sync / Preferences / Templates / Permissions"]
```

> `tuya-aivoice-ios-sdk-sample-objc.xcodeproj` uses `objectVersion = 77` `PBXFileSystemSynchronizedRootGroup`, so new `.h/.m` files under `tuya-aivoice-ios-sdk-sample-objc/` are automatically included without editing `project.pbxproj`.

---

## 2. Module & File Inventory

### 2.1 Shared Theme (`Views/Common/`)

- `AINativeTheme.{h,m}`: adaptive light/dark colors, typography & monospaced numeral styles, cards/pills/gradients/badges/bottom-sheet helpers, nav/tab bar appearance helpers, and duration/size formatters.

### 2.2 Tab 1: AI Note (`Views/AINote/`)

High-fidelity UIKit recreation of the `AINote` mini-app (streamlined by removing the top `Files / Mine` sub-tabs and bottom floating AI assistant bar):

| Files | Responsibilities & Highlights |
| --- | --- |
| `AINoteHomeViewController.{h,m}` | Header + **live earphone status / active reconnect pill** + points pill, `Start Recording` / `Call Recording` (Pro online & classic BT gate with immediate reconnect alert) / `Import Audio` cards, folder/category/recycle-bin dropdown & search (`ThingAudioNoteManager`), active recording banner, swipe actions + **long-press multi-select move/delete** |
| `AINoteRecordingViewController.{h,m}` | Minimal `#F7F8FA` canvas, large monospaced `00:00:00` timer, **`AINoteScrollingWaveformView` scrolling blue-cyan waveform with red playhead & time ruler**, gradient `AI Live Transcribe` expandable pill, 3-button dock |
| `AINoteDetailViewController.{h,m}` | Floating nav-bar **capsule audio player** (download / play / seek waveform), underline **`Transcript / Summary / Mind Map`** tabs, bold title + metadata + `+ Add` tags, expandable **Smart Chapters** card, pastel speaker pills, **defensive JSON decoding & Markdown rendering**, and **`AINoteAIEmptyView` empty state + Generate button** |
| `AINoteGenerateSheetViewController.{h,m}` | **3-step Generate & Template sheet**: ① Smart Match / Custom → ② Template picker (language, speaker, image-text switches) → ③ More Templates (Recommended / My Templates 2-column grid) |
| `AINoteMoreSheetViewController.{h,m}` | **Grouped More sheet**: Share (Share Link / Export), Content Management (Move Folder / Edit / Find & Replace / Translate / Re-transcribe / Re-summarize), Delete (Remove Local Audio / Move to Recycle Bin) |
| `AINoteToolsViewController.{h,m}` | 3-tab hub for Offline Transfer (BLE/AP), Local Audio Import, and multi-select Recording Merge |
| `AINoteCategoryBar.{h,m}`, `AINoteFileCell.{h,m}`, `AINoteRecordingBannerView.{h,m}`, `AINoteTheme.{h,m}` | Category bar, file cell, active banner, and AI Note color tokens |

### 2.3 Tab 2: AI Translate (`Views/AITranslate/`)

| Files | Responsibilities & Highlights |
| --- | --- |
| `AITranslateHomeViewController.{h,m}` | Device badge (**live online state, tap-to-reconnect & scan nearby earbuds**) + History button, embedded soft-blue **Text Translation card** (1500 chars, Copy, TTS Play/Stop), Simultaneous/Face-to-Face/Call hero cards, recent history preview |
| `AITranslateFaceToFaceViewController.{h,m}` | Standard & **180° flipped split-screen mode**, **earphone category filtering & `<deviceName> ⇌` switcher**, dual `f2fChannel` controls, per-bubble TTS replay, TTS mode/output selectors, Send to AI Note |
| `AITranslateSimultaneousViewController.{h,m}` | Bilingual transcript stream, jump-to-bottom pill, live language updates, bottom-right TTS toggle (live room QR share removed); supports **`callRecordingMode`** (`【自己】`/`【对方】` channel tags and auto-pause on runtime errors like `10061`) |
| `AITranslateCallViewController.{h,m}` | Pre-flight capability card (BLE online, BT audio, permissions & agreement), device switcher, bilingual subtitles, error handling (`10061` / `10022`) |
| `AITranslateHistoryViewController.{h,m}`, `AITranslateHistoryDetailViewController.{h,m}` | Category filter, paging, batch delete, swipe Send-to-Note; detail view features mini-app **top-bar mini player pill + expandable floating player**, preserved left/right speaker bubbles with per-sentence TTS replay, and floating `Send to Note` CTA |
| `AITranslateService.{h,m}`, `AITranslateStyle.{h,m}`, `AITranslateComponents.{h,m}` | SDK bridge (prevents duplicate TTS callbacks), design tokens, searchable language picker |

### 2.4 Tab 3: AI Voice Chat (`Views/EmotionChat/`)

Reuses `EmotionChatViewController` and `EmotionAIStreamService`; see the [AI Agent iOS Integration Guide](./ai-agent-ios-guide.md).

### 2.5 Tab 4: Mine (`Views/Mine/`)

`MineViewController` uses `UITableViewStyleInsetGrouped` with `UITableViewAutomaticDimension` section headers and dynamically sized `tableHeaderView` inside `viewDidLayoutSubviews`:

- **Profile & Benefits Hero Card**: avatar/nickname editing, gradient benefits card (`ThingAudioBenefitsManager` v4.0 + HeyThing quota fallback), 4-column usage strip.
- **Devices & Family Section**: Device List (`DeviceManagementViewController` with full-width cards, cloud/pull-to-refresh, inline BLE reconnect, tap-to-open mini-app panel via `ThingPanelProtocol`, long-press manage/rename/remove), Bluetooth Earphone Activation (Entry) (`m.thing.product.activatable.get` v1.0, fallback PID `hztiq4li`), Family Management (`ThingFamilyProtocol gotoFamilyManagement`), Add Device / Pairing (`ActivatorService` & `CustomBLEPairingViewController`).
- **5 Settings Sub-Pages**:
  - `MineBenefitsViewController.{h,m}` — benefit cards, Usage History V3.0, points rules
  - `MineCloudSyncViewController.{h,m}` — sync toggle (confirm on disable), Wi-Fi-only toggle, manual sync, safe cache cleanup
  - `MinePreferencesViewController.{h,m}` — 3 explicit optimization toggles, personal hotword CRUD, industry preferences
  - `MineCustomTemplatesViewController.{h,m}` — custom & recommended templates, create/edit with AI prompt polish & quota badge
  - `MinePermissionsViewController.{h,m}` — Mic/BT/LocalNetwork permissions, AI agreement consent, device capabilities, composite availability check

---

## 3. Dependencies & Local Integration

`BizBundleDemo/Podfile` uses the **public precompiled binary spec source + single local `:path` override**:

```ruby
source 'https://github.com/CocoaPods/Specs.git'
source 'https://github.com/tuya/tuya-pod-specs.git'

pod 'ThingSmartAIVoiceBizBundle', '~> 7.11.0' # resolves to 7.11.0.8
pod 'TUniAudioDetectManager', :path => '../../../TuyaSmart/ModulesFlexible/TUNIAudioDetectManager' # 7.11.15
```

Verified `Podfile.lock` versions:
- `ThingSmartAIVoiceBizBundle`: `7.11.0.8` (binary)
- `TUniAudioDetectManager`: `7.11.15` (local `:path`)
- `ThingAudioRecordInterface`: `1.14.2` (binary, unmodified)
- `ThingAudioRecordModule`: `1.15.14` (binary, unmodified)
- `ThingHealthWatchManager`: `1.3.14` (binary — cannot be stripped due to `TUNIWatchManager` import)
- `ThingSmartStreamChannelKit`: `2.6.4`, `ThingSmartStreamBizKit`: `2.4.0`

---

## 4. Key Safety & Lifecycle Practices

| Area | Safeguard |
| --- | --- |
| **Original Audio Protection** | `ThingAudioShareManager` and `AINoteDetailViewController` validate canonical/symlink-resolved paths under `NSTemporaryDirectory()` and reject `..` traversal so `Documents/voiceRecord/` originals are never deleted |
| **Timer Retain Cycles** | `AITranslateCallViewController` and `AITranslateSimultaneousViewController` use block-based `NSTimer` with `weakSelf` and clean up on pop/dismiss in `viewDidDisappear:` |
| **Duplicate TTS Prevention** | `AITranslateService` suppresses legacy `NSNotification` dispatch when the native delegate bridge is registered |
| **Cell Reuse Hygiene** | `MinePreferencesViewController` resets `textAlignment` on reused cells |

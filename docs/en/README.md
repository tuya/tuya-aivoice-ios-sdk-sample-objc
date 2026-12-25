# Tuya AI Voice iOS Developer Documentation (English)

[Switch to 中文](../zh/README.md) · [HTML Portal](./index.html) · [Bilingual Root Index](../README.en.md)

## 1. iOS Native SDK Reference (`01-sdk-reference/`)

| Document | Summary | Markdown | HTML |
| --- | --- | --- | --- |
| **Tuya AI Voice iOS Native SDK API Reference** | Single-Pod release (`7.11.15`), umbrella header, 9 new domain singletons, `FileLibrary`, and all 62 legacy methods | [ios-native-sdk-api.md](./01-sdk-reference/ios-native-sdk-api.md) | [ios-native-sdk-api.html](./01-sdk-reference/ios-native-sdk-api.html) |
| **Tuya AI Voice Cloud API Reference (ATOP)** | Benefits V4.0, Usage V3.0, Edit V2.0, Export V3.0, sync switch, hotwords, templates, action items, live rooms, VAS, filebox | [cloud-api-reference.md](./01-sdk-reference/cloud-api-reference.md) | [cloud-api-reference.html](./01-sdk-reference/cloud-api-reference.html) |

## 2. Integration & Flow Guides (`02-guides/`)

| Document | Summary | Markdown | HTML |
| --- | --- | --- | --- |
| **Transcribe / Summary / Translate Flow** | Pre-flight check, async delegates, recursive JSON decoding, Markdown/chapters/mind map rendering, dual-write edits | [transcribe-summary-translate-flow.md](./02-guides/transcribe-summary-translate-flow.md) | [transcribe-summary-translate-flow.html](./02-guides/transcribe-summary-translate-flow.html) |
| **BizBundleDemo 4-Tab Architecture Guide** | `AI Note` / `AI Translate` / `AI Voice Chat` / `Mine` inventory, local integration, and safety practices | [demo-architecture-guide.md](./02-guides/demo-architecture-guide.md) | [demo-architecture-guide.html](./02-guides/demo-architecture-guide.html) |
| **AI Agent iOS Integration Guide** | Message chat and real-time voice call using `ThingSmartStreamChannelKit 2.6.4` & `ThingSmartStreamBizKit 2.4.0` | [ai-agent-ios-guide.md](./02-guides/ai-agent-ios-guide.md) | [ai-agent-ios-guide.html](./02-guides/ai-agent-ios-guide.html) |
| **BT Bluetooth Device Activation Guide** | List connected BT devices and activate unauthorized devices with `ThingSmartBTService` | [bt-device-activation-flow.md](./02-guides/bt-device-activation-flow.md) | [bt-device-activation-flow.html](./02-guides/bt-device-activation-flow.html) |

## 3. Platform BizBundle Rules (`03-platform-rules/`)

| Document | Summary | Markdown | HTML |
| --- | --- | --- | --- |
| **Family Management Rules** | `ThingSmartHomeManager` / `ThingSmartHome` (merged into Mine in Demo) | [family-management.md](./03-platform-rules/family-management.md) | [family-management.html](./03-platform-rules/family-management.html) |
| **Device Control & Detail Rules** | Device list, DP schema, Device Detail UI BizBundle, and permissions | [device-control.md](./03-platform-rules/device-control.md) | [device-control.html](./03-platform-rules/device-control.html) |
| **Device Provisioning Rules** | `ThingSmartHomeDataProtocol`, `ThingActivatorProtocol`, and QR scan | [device-provisioning.md](./03-platform-rules/device-provisioning.md) | [device-provisioning.html](./03-platform-rules/device-provisioning.html) |
| **MiniApp SDK Rules** | Hybrid mode: `ThingSmartMiniAppBizBundle` init, AI Note / AI Translate routes, and vConsole | [miniapp-sdk.md](./03-platform-rules/miniapp-sdk.md) | [miniapp-sdk.html](./03-platform-rules/miniapp-sdk.html) |

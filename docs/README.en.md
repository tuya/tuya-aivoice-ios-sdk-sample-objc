# Tuya AI Voice iOS Developer Documentation Center (ZH / EN)

[中文版本](./README.md) · [HTML Portal](./index.html)

All documentation is organized by domain under `zh/` (Chinese) and `en/` (English). **Every document is maintained in both Markdown (`.md`) and interactive HTML (`.html`) formats.**

- **English Documentation**: [en/README.md](./en/README.md) · [en/index.html](./en/index.html)
- **中文文档中心**: [zh/README.md](./zh/README.md) · [zh/index.html](./zh/index.html)
- **Baseline**: Single-Pod release `TUniAudioDetectManager` (`7.11.15`, `v7.11.0/develop`); `ThingAudioRecordInterface` (`1.14.2`) and `ThingAudioRecordModule` (`1.15.14`) remain unmodified; Demo branch `feature/arch-optimization`.

## Directory Layout

```text
docs/
├── index.html                  # Bilingual portal landing (ZH / EN switch)
├── README.md                   # Chinese root index
├── README.en.md                # English root index
├── assets/
│   ├── ai-agent-foundation-flow.png
│   ├── docs.css
│   └── docs.js
├── zh/                         # Chinese docs (10 docs × MD/HTML)
│   ├── index.html
│   ├── README.md
│   ├── 01-sdk-reference/
│   ├── 02-guides/
│   └── 03-platform-rules/
└── en/                         # English docs (10 docs × MD/HTML)
    ├── index.html
    ├── README.md
    ├── 01-sdk-reference/
    ├── 02-guides/
    └── 03-platform-rules/
```

## Legacy Path Migration Map

| Legacy Filename | New Path (mirrored in `zh/` & `en/`, `.md` + `.html`) |
| --- | --- |
| `涂鸦-iOS-SDK接口文档.md` / `.html` | `{zh,en}/01-sdk-reference/ios-native-sdk-api.{md,html}` |
| `涂鸦云端接口文档.md` | `{zh,en}/01-sdk-reference/cloud-api-reference.{md,html}` |
| `涂鸦-iOS-Native-SDK转写总结翻译流程.md` | `{zh,en}/02-guides/transcribe-summary-translate-flow.{md,html}` |
| *(New)* | `{zh,en}/02-guides/demo-architecture-guide.{md,html}` |
| `AI智能体-iOS接入指南.md` | `{zh,en}/02-guides/ai-agent-ios-guide.{md,html}` |
| `蓝牙设备激活流程.md` | `{zh,en}/02-guides/bt-device-activation-flow.{md,html}` |
| `family_rules.md` | `{zh,en}/03-platform-rules/family-management.{md,html}` |
| `device_rules.md` | `{zh,en}/03-platform-rules/device-control.{md,html}` |
| `activator_rules.md` | `{zh,en}/03-platform-rules/device-provisioning.{md,html}` |
| `miniapp_rules.md` | `{zh,en}/03-platform-rules/miniapp-sdk.{md,html}` |

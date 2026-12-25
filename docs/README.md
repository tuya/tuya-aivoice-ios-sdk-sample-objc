# Tuya AI Voice iOS 开发者文档中心（中 / 英双语）

[English Version](./README.en.md) · [HTML 文档门户](./index.html)

所有文档均按职责分类存放于 `zh/`（中文）与 `en/`（English）目录下，**每篇文档同时保留 Markdown（`.md`）与交互式 HTML（`.html`）两种格式**。

- **中文文档中心**：[zh/README.md](./zh/README.md) · [zh/index.html](./zh/index.html)
- **English Documentation**: [en/README.md](./en/README.md) · [en/index.html](./en/index.html)
- **基线版本**：单 Pod 发布 `TUniAudioDetectManager`（`7.11.15`，`v7.11.0/develop`）；`ThingAudioRecordInterface`（`1.14.2`）与 `ThingAudioRecordModule`（`1.15.14`）保持零改动；Demo 分支 `feature/arch-optimization`。

## 目录结构

```text
docs/
├── index.html                  # 双语总门户（支持一键切换 中文 / EN）
├── README.md                   # 中文总入口
├── README.en.md                # English root index
├── assets/
│   ├── ai-agent-foundation-flow.png
│   ├── docs.css
│   └── docs.js
├── zh/                         # 中文文档（10 篇 × MD/HTML）
│   ├── index.html
│   ├── README.md
│   ├── 01-sdk-reference/
│   ├── 02-guides/
│   └── 03-platform-rules/
└── en/                         # English Docs (10 docs × MD/HTML)
    ├── index.html
    ├── README.md
    ├── 01-sdk-reference/
    ├── 02-guides/
    └── 03-platform-rules/
```

## 旧路径迁移对照表

| 原文件名 | 新路径（`zh/` 与 `en/` 镜像结构，含 `.md` / `.html`） |
| --- | --- |
| `涂鸦-iOS-SDK接口文档.md` / `.html` | `{zh,en}/01-sdk-reference/ios-native-sdk-api.{md,html}` |
| `涂鸦云端接口文档.md` | `{zh,en}/01-sdk-reference/cloud-api-reference.{md,html}` |
| `涂鸦-iOS-Native-SDK转写总结翻译流程.md` | `{zh,en}/02-guides/transcribe-summary-translate-flow.{md,html}` |
| *(新增)* | `{zh,en}/02-guides/demo-architecture-guide.{md,html}` |
| `AI智能体-iOS接入指南.md` | `{zh,en}/02-guides/ai-agent-ios-guide.{md,html}` |
| `蓝牙设备激活流程.md` | `{zh,en}/02-guides/bt-device-activation-flow.{md,html}` |
| `family_rules.md` | `{zh,en}/03-platform-rules/family-management.{md,html}` |
| `device_rules.md` | `{zh,en}/03-platform-rules/device-control.{md,html}` |
| `activator_rules.md` | `{zh,en}/03-platform-rules/device-provisioning.{md,html}` |
| `miniapp_rules.md` | `{zh,en}/03-platform-rules/miniapp-sdk.{md,html}` |

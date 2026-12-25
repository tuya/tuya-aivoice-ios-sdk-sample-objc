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

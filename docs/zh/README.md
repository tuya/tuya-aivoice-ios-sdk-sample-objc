# Tuya AI Voice iOS 开发者文档（中文）

[切换至 English](../en/README.md) · [HTML 文档门户](./index.html) · [双语总入口](../README.md)

## 一、iOS Native SDK 接口参考（`01-sdk-reference/`）

| 文档 | 说明 | Markdown | HTML |
| --- | --- | --- | --- |
| **Tuya AI Voice iOS Native SDK 接口文档** | 单 Pod 发布（`7.11.15`）、总头文件、9 个新业务单例、`FileLibrary` 与原 62 方法完整清单 | [ios-native-sdk-api.md](./01-sdk-reference/ios-native-sdk-api.md) | [ios-native-sdk-api.html](./01-sdk-reference/ios-native-sdk-api.html) |
| **涂鸦 AI Voice 云端接口文档（ATOP）** | 权益 V4.0、消耗 V3.0、编辑 V2.0、导出 V3.0、云同步、热词偏好、模板、待办反馈、同传直播间、商城 VAS 与文件库 | [cloud-api-reference.md](./01-sdk-reference/cloud-api-reference.md) | [cloud-api-reference.html](./01-sdk-reference/cloud-api-reference.html) |

## 二、业务接入与调用流程指南（`02-guides/`）

| 文档 | 说明 | Markdown | HTML |
| --- | --- | --- | --- |
| **转写 / 总结 / 翻译调用流程** | 预检、监听、JSON 递归解包与 Markdown/章节/思维导图渲染、双端一致编辑 | [transcribe-summary-translate-flow.md](./02-guides/transcribe-summary-translate-flow.md) | [transcribe-summary-translate-flow.html](./02-guides/transcribe-summary-translate-flow.html) |
| **BizBundleDemo 4-Tab 架构与高保真页面指南** | `AI Note` / `AI Translate` / `AI 心声` / `我的` 页面清单、联调配置与安全边界 | [demo-architecture-guide.md](./02-guides/demo-architecture-guide.md) | [demo-architecture-guide.html](./02-guides/demo-architecture-guide.html) |
| **AI 智能体 iOS 接入指南（AI 心声）** | `ThingSmartStreamChannelKit 2.6.4` 与 `ThingSmartStreamBizKit 2.4.0` 接入说明 | [ai-agent-ios-guide.md](./02-guides/ai-agent-ios-guide.md) | [ai-agent-ios-guide.html](./02-guides/ai-agent-ios-guide.html) |
| **BT 蓝牙设备激活接入指南** | `ThingSmartBTService` 获取与激活已连接 BT 设备 | [bt-device-activation-flow.md](./02-guides/bt-device-activation-flow.md) | [bt-device-activation-flow.html](./02-guides/bt-device-activation-flow.html) |

## 三、基础平台业务包接入规范（`03-platform-rules/`）

| 文档 | 说明 | Markdown | HTML |
| --- | --- | --- | --- |
| **家庭管理接入规范** | `ThingSmartHomeManager` / `ThingSmartHome`（Demo 已并入「我的」） | [family-management.md](./03-platform-rules/family-management.md) | [family-management.html](./03-platform-rules/family-management.html) |
| **设备控制与详情接入规范** | 设备列表、DP Schema、设备详情 UI 业务包与权限声明 | [device-control.md](./03-platform-rules/device-control.md) | [device-control.html](./03-platform-rules/device-control.html) |
| **设备配网接入规范** | `ThingSmartHomeDataProtocol`、`ThingActivatorProtocol` 与扫码入口 | [device-provisioning.md](./03-platform-rules/device-provisioning.md) | [device-provisioning.html](./03-platform-rules/device-provisioning.html) |
| **小程序 SDK 接入规范** | `ThingSmartMiniAppBizBundle` 初始化、AI 笔记 / AI 翻译路由与调试 | [miniapp-sdk.md](./03-platform-rules/miniapp-sdk.md) | [miniapp-sdk.html](./03-platform-rules/miniapp-sdk.html) |

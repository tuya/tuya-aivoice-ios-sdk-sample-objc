# 设备控制与详情接入规范

本章节主要操作对象包含 `ThingSmartDeviceModel` 和 `ThingSmartDevice`。

> 在重构后的 `BizBundleDemo` 中，设备列表已并入 **Tab 4「我的 → 设备列表」**（`DeviceManagementViewController`）。

## 1. 查询设备列表

设备成功配网后，可在对应家庭下读取设备列表（必须先调用「获取家庭详细信息」接口）：

```objc
self.home = [ThingSmartHome homeWithHomeId:yourHomeId];
self.deviceList = [self.home.deviceList copy];
```

## 2. 查看设备信息

设备的功能点（DP）信息存放在 `deviceModel.schemaArray` 中：

```objc
ThingSmartDevice *device = self.device;
NSArray *schemas = device.deviceModel.schemaArray;
```

## 3. 设备详情 UI 业务包

官方文档：[设备详情业务包](https://developer.tuya.com/cn/docs/app-development/devicedetail?id=Ka8qf8llmk83u)

### 3.1 `Info.plist` 隐私权限声明

设备图标上传与蓝牙能力需在 `Info.plist` 中声明以下权限：

```xml
<!-- 相册 -->
<key>NSPhotoLibraryUsageDescription</key>
<string>App 需要您的同意，才能访问相册</string>
<!-- 相机 -->
<key>NSCameraUsageDescription</key>
<string>App 需要您的同意，才能访问相机</string>
<!-- 蓝牙 -->
<key>NSBluetoothAlwaysUsageDescription</key>
<string>这将允许应用程序找到并连接蓝牙配件。这个应用程序也可以使用蓝牙定位蓝牙设备。</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>如果需要添加或使用蓝牙设备，请开启手机蓝牙功能。</string>
```

### 3.2 启用小程序版设备详情

在 `thing_custom_config.json` 中配置 `device_detail_mini_program` 为 `true`：

```json
{
  "config": {
    "device_detail_mini_program": true
  }
}
```

### 3.3 跳转到设备详情

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingDeviceDetailProtocol.h>

id<ThingDeviceDetailProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingDeviceDetailProtocol)];

// 跳转到设备网络检测页
[impl gotoDeviceDetailNetworkViewControllerWithDeviceId:@"设备 ID"];

// 跳转到设备详情页（push 方式）
ThingSmartDevice *device = [ThingSmartDevice deviceWithDeviceId:@"设备 ID"];
[impl gotoDeviceDetailDetailViewControllerWithDevice:device.deviceModel group:nil];

// 群组详情
ThingSmartGroup *group = [ThingSmartGroup groupWithGroupId:@"群组 ID"];
[impl gotoDeviceDetailDetailViewControllerWithDevice:nil group:group.groupModel];
```

# Device Control & Detail Integration Rules

Primary objects: `ThingSmartDeviceModel` and `ThingSmartDevice`.

> In the refactored `BizBundleDemo`, Device List is merged into **Tab 4: Mine → Device List** (`DeviceManagementViewController`).

## 1. Query Device List

Always fetch home details first before reading `deviceList`:

```objc
self.home = [ThingSmartHome homeWithHomeId:yourHomeId];
self.deviceList = [self.home.deviceList copy];
```

## 2. Inspect Device Schema (DPs)

```objc
ThingSmartDevice *device = self.device;
NSArray *schemas = device.deviceModel.schemaArray;
```

## 3. Device Detail UI BizBundle

Official Docs: [Device Detail BizBundle](https://developer.tuya.com/cn/docs/app-development/devicedetail?id=Ka8qf8llmk83u)

### 3.1 Required `Info.plist` Permissions

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Allow photo library access to upload device icons.</string>
<key>NSCameraUsageDescription</key>
<string>Allow camera access to capture device icons.</string>
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Allow Bluetooth access to discover and connect devices.</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>Enable Bluetooth to add or use Bluetooth devices.</string>
```

### 3.2 Enable Mini-Program Device Detail

In `thing_custom_config.json`:

```json
{
  "config": {
    "device_detail_mini_program": true
  }
}
```

### 3.3 Navigate to Device Detail

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingDeviceDetailProtocol.h>

id<ThingDeviceDetailProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingDeviceDetailProtocol)];

// Network diagnostic screen
[impl gotoDeviceDetailNetworkViewControllerWithDeviceId:@"DEVICE_ID"];

// Device detail screen
ThingSmartDevice *device = [ThingSmartDevice deviceWithDeviceId:@"DEVICE_ID"];
[impl gotoDeviceDetailDetailViewControllerWithDevice:device.deviceModel group:nil];

// Group detail screen
ThingSmartGroup *group = [ThingSmartGroup groupWithGroupId:@"GROUP_ID"];
[impl gotoDeviceDetailDetailViewControllerWithDevice:nil group:group.groupModel];
```

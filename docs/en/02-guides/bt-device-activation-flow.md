# BT Bluetooth Device Activation Guide

## 1. Header Imports

```objc
#import <ThingSmartDeviceCoreKit/ThingSmartBTService.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>  // ThingSmartDeviceModel
```

## 2. Step 1: Query Connected BT Devices

Call `getConnectedBluetoothDevices` on `ThingSmartBTService` to list Bluetooth devices currently connected at the OS level:

```objc
NSArray<ThingSmartBTModel *> *list = [[ThingSmartBTService shareInstance] getConnectedBluetoothDevices];
```

Each `ThingSmartBTModel` exposes:

| Property | Type | Description |
| --- | --- | --- |
| `name` | `NSString` | Bluetooth device name |
| `mac` | `NSString` | Bluetooth MAC address |
| `type` | `NSString` | Device type |

## 3. Step 2: Activate an Unauthorized BT Device

### 3.1 Build Activation Parameters

```objc
ThingSmartBTActiveWithoutUUIDParam *params = [[ThingSmartBTActiveWithoutUUIDParam alloc] init];
params.productKey = @"YOUR_PRODUCT_KEY"; // Product key from Tuya IoT Platform
params.btName     = btModel.name;        // From Step 1
params.homeId     = currentHomeId;       // Target home ID
params.mac        = btModel.mac;         // From Step 1
```

| Parameter | Type | Required | Description |
| --- | --- | --- | --- |
| `productKey` | `NSString` | Yes | Product key created on Tuya Developer Platform |
| `btName` | `NSString` | Yes | Bluetooth name (`ThingSmartBTModel.name`) |
| `homeId` | `long long` | Yes | Home ID to bind the device to |
| `mac` | `NSString` | Yes | MAC address (`ThingSmartBTModel.mac`) |

### 3.2 Invoke Activation

```objc
[[ThingSmartBTService shareInstance] activeBTDeviceWithoutUUIDParams:params
    success:^(ThingSmartDeviceModel * _Nonnull deviceModel) {
        NSLog(@"Activated successfully, devId: %@", deviceModel.devId);

        // Optional: update Bluetooth name
        [[ThingSmartBTService shareInstance] updateBTName:btModel.name
                                                    devId:deviceModel.devId
                                                  success:^{
            NSLog(@"BT name updated");
        } failure:^(NSError *error) {
            NSLog(@"BT name update failed: %@", error);
        }];
    }
    failure:^(NSError *error) {
        NSLog(@"Activation failed: %@", error);
    }];
```

| Callback | Parameter | Description |
| --- | --- | --- |
| `success` | `ThingSmartDeviceModel *deviceModel` | Activation succeeded; read `deviceModel.devId` |
| `failure` | `NSError *error` | Activation failed with error code and message |

## 4. Complete Example

```objc
#import <ThingSmartDeviceCoreKit/ThingSmartBTService.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NSArray<ThingSmartBTModel *> *list = [[ThingSmartBTService shareInstance] getConnectedBluetoothDevices];
ThingSmartBTModel *btModel = list.firstObject;
if (!btModel) return;

ThingSmartBTActiveWithoutUUIDParam *params = [[ThingSmartBTActiveWithoutUUIDParam alloc] init];
params.productKey = @"YOUR_PRODUCT_KEY";
params.btName     = btModel.name;
params.homeId     = currentHomeId;
params.mac        = btModel.mac;

[[ThingSmartBTService shareInstance] activeBTDeviceWithoutUUIDParams:params
    success:^(ThingSmartDeviceModel * _Nonnull deviceModel) {
        NSLog(@"Activated successfully, devId: %@", deviceModel.devId);
        [[ThingSmartBTService shareInstance] updateBTName:btModel.name
                                                    devId:deviceModel.devId
                                                  success:^{
            NSLog(@"BT name updated");
        } failure:^(NSError *error) {
            NSLog(@"BT name update failed, but activation succeeded");
        }];
    }
    failure:^(NSError *error) {
        NSLog(@"Activation failed: %@", error);
    }];
```

## 5. Class & Method Quick Reference

| Class | Method | Purpose |
| --- | --- | --- |
| `ThingSmartBTService` | `+shareInstance` | Singleton instance |
| `ThingSmartBTService` | `-getConnectedBluetoothDevices` | List system-connected BT devices |
| `ThingSmartBTService` | `-activeBTDeviceWithoutUUIDParams:success:failure:` | Activate unauthorized BT device |
| `ThingSmartBTService` | `-updateBTName:devId:success:failure:` | Update Bluetooth name (optional) |
| `ThingSmartBTActiveWithoutUUIDParam` | Param model | Activation parameters |
| `ThingSmartBTModel` | Data model | Connected BT device info |

## 6. Auto-Fetching Entry-Version Earphone `productKey`

Before activating an entry-version Bluetooth earphone, you can fetch the activatable `productKey` from the cloud (`BizBundleDemo` falls back to default PID `hztiq4li` when unavailable):

- Cloud API: `m.thing.product.activatable.get` (version `1.0`)
- Demo entry: **Mine → Devices & Family → Bluetooth Earphone Activation (Entry)**

## 7. Active BLE Reconnect & Live Online Status

### 7.1 Reconnect a Specific BLE Device

Use `ThingSmartBLEManager` (`<ThingSmartBLEKit/ThingSmartBLEKit.h>`) to initiate reconnection. Verify `isPoweredOn == YES` and `device.uuid.length > 0` first:

```objc
ThingSmartBLEManager *bleManager = [ThingSmartBLEManager sharedInstance];
if (bleManager.isPoweredOn && device.uuid.length > 0) {
    [bleManager startListening:NO];
    [bleManager connectBLEWithDeviceId:device.devId
                                  uuid:device.uuid
                               success:^{
        NSLog(@"Reconnect succeeded: %@", device.devId);
    } failure:^(NSError *error) {
        NSLog(@"Reconnect failed: %@", error);
    }];
}
```

### 7.2 Scan & Reconnect Nearby Activated Devices

```objc
[[ThingSmartBLEManager sharedInstance] scanActivatedDeviceWithTimeInterval:12.0
                                                               scanHandler:^(NSString *devId) {
    NSLog(@"Found activated device: %@", devId);
} finishHandler:^{
    NSLog(@"Scan finished");
}];
```

### 7.3 Cloud Refresh & Live Online Status

- **Manual refresh must query the cloud**: call `[home getHomeDataWithSuccess:failure:]` instead of only reading the cached `home.deviceList`.
- **Live online state**: read `[ThingSmartDevice deviceWithDeviceId:devId].deviceModel.isOnline` directly rather than stale snapshots captured in `viewDidLoad`.
- **Entry-version classic BT flag**: check `(device.onlineType & ThingSmartDeviceOnlineTypeSysBT) != 0` when needed.

## 8. Device Category Metadata (`configMetas`)

| Meta Key | Format / Example | Meaning |
| --- | --- | --- |
| `tyabiw4jrd` | JSON `{"product_type":"pro_version"}` | Product type: `pro_version` (Pro earbuds), `entry_version` (Entry earbuds), `os_buds` / `os buds` (AI earbuds), `card` (Recorder card), `glasses`, `phone` |
| `tyabim4spe` | `1` | Recording capability flag |
| `tyabiw4r8f` | JSON `{"audio_code_format":"opus_celt"}` | Controls `ttsEncode` (`opus_celt`: `config.ttsEncode = 1`, `ttsConfig.encode = 2`) |

## 9. Opening the Device Mini-App Panel

When a user taps a device row in the device list, resolve `ThingPanelProtocol` via `ThingSmartBizCore`:

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingPanelProtocol.h>

ThingSmartDeviceModel *targetModel = [ThingSmartDevice deviceWithDeviceId:device.devId].deviceModel ?: device;
id<ThingPanelProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingPanelProtocol)];
if (impl) {
    [impl gotoPanelViewControllerWithDevice:targetModel
                                      group:nil
                               initialProps:nil
                               contextProps:nil
                                 completion:^(NSError * _Nullable error) {
        if (error) {
            NSLog(@"Failed to open device panel: %@", error);
        }
    }];
}
```

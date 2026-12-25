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

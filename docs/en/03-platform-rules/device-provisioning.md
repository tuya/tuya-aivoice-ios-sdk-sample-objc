# Device Provisioning Integration Rules

The Activator UI BizBundle supports Wi-Fi, Zigbee, Bluetooth, and QR-code provisioning (such as GPRS / NB-IoT).

> In the refactored `BizBundleDemo`, provisioning is merged into **Tab 4: Mine → Add Device** (supporting the Activator BizBundle, QR scan, and `CustomBLEPairingViewController` single-BLE pairing).

## 1. Prerequisite: Register Current Home Service

Implement `ThingSmartHomeDataProtocol` before invoking provisioning screens:

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingSmartHomeDataProtocol.h>

- (void)initCurrentHome {
    [[ThingSmartBizCore sharedInstance] registerService:@protocol(ThingSmartHomeDataProtocol) withInstance:self];
}

- (ThingSmartHome *)getCurrentHome {
    return [ThingSmartHome homeWithHomeId:self.currentHomeId];
}
```

## 2. Open Provisioning Flow

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingActivatorProtocol.h>

- (void)gotoDeviceConfig {
    id<ThingActivatorProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingActivatorProtocol)];
    [impl gotoCategoryViewController];

    [impl activatorCompletion:ThingActivatorCompletionNodeNormal customJump:NO completionBlock:^(NSArray * _Nullable deviceList) {
        NSLog(@"deviceList: %@", deviceList);
    }];
}
```

## 3. Open QR Code Scanner

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingActivatorProtocol.h>

- (void)gotoQRCodeViewController {
    id<ThingActivatorProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingActivatorProtocol)];
    if ([impl respondsToSelector:@selector(gotoQRCodeViewControllerWithUserInfo:)]) {
        [impl gotoQRCodeViewControllerWithUserInfo:nil];
    }
}
```

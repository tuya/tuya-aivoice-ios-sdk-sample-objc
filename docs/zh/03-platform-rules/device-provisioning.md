# 设备配网接入规范

智能生活设备配网 UI 业务包覆盖常见 Wi-Fi、Zigbee、蓝牙设备及二维码扫码设备（如 GPRS、NB-IoT），实现配网前置操作引导与入网激活。

> 扫码配网二维码须符合涂鸦规则，具体接入方式请联系客户经理。
> 在重构后的 `BizBundleDemo` 中，配网入口已并入 **Tab 4「我的 → 添加设备」**（支持配网业务包、扫码与 `CustomBLEPairingViewController` 自定义 BLE 单点配网）。

## 1. 前置要求：注册当前家庭服务

调用配网业务包前，需先实现并注册 `ThingSmartHomeDataProtocol` 的 `getCurrentHome`：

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

## 2. 进入配网页面

```objc
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingActivatorProtocol.h>

- (void)gotoDeviceConfig {
    id<ThingActivatorProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingActivatorProtocol)];
    [impl gotoCategoryViewController];

    // 监听配网结果
    [impl activatorCompletion:ThingActivatorCompletionNodeNormal customJump:NO completionBlock:^(NSArray * _Nullable deviceList) {
        NSLog(@"deviceList: %@", deviceList);
    }];
}
```

## 3. 扫码配网入口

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

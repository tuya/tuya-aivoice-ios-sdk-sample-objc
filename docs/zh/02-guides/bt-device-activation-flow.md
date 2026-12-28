# BT 蓝牙设备激活接入指南

## 1. 头文件导入

```objc
#import <ThingSmartDeviceCoreKit/ThingSmartBTService.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>  // ThingSmartDeviceModel
```

## 2. 步骤一：获取已连接的 BT 设备

调用 `ThingSmartBTService` 的 `getConnectedBluetoothDevices` 方法，获取当前系统已连接的蓝牙设备列表。

```objc
NSArray<ThingSmartBTModel *> *list = [[ThingSmartBTService shareInstance] getConnectedBluetoothDevices];
```

返回值为 `ThingSmartBTModel` 数组，每个 Model 包含以下属性：

| 属性 | 类型 | 说明 |
| --- | --- | --- |
| `name` | `NSString` | 设备蓝牙名称 |
| `mac` | `NSString` | 设备 MAC 地址 |
| `type` | `NSString` | 设备类型 |

## 3. 步骤二：激活未授权的 BT 设备

### 3.1 构造激活参数

```objc
ThingSmartBTActiveWithoutUUIDParam *params = [[ThingSmartBTActiveWithoutUUIDParam alloc] init];
params.productKey = @"你的productKey";   // 产品 productKey
params.btName     = btModel.name;        // 来自步骤一的设备蓝牙名称
params.homeId     = currentHomeId;       // 当前家庭 ID
params.mac        = btModel.mac;         // 来自步骤一的设备 MAC 地址
```

| 参数 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `productKey` | `NSString` | 是 | 涂鸦 IoT 平台创建产品时获取的 `productKey` |
| `btName` | `NSString` | 是 | 设备蓝牙名称（`ThingSmartBTModel.name`） |
| `homeId` | `long long` | 是 | 要绑定到的家庭 ID |
| `mac` | `NSString` | 是 | 设备 MAC 地址（`ThingSmartBTModel.mac`） |

### 3.2 调用激活方法

```objc
[[ThingSmartBTService shareInstance] activeBTDeviceWithoutUUIDParams:params
    success:^(ThingSmartDeviceModel * _Nonnull deviceModel) {
        NSLog(@"激活成功，devId: %@", deviceModel.devId);

        // （可选）更新设备蓝牙名称
        [[ThingSmartBTService shareInstance] updateBTName:btModel.name
                                                    devId:deviceModel.devId
                                                  success:^{
            NSLog(@"更新名称成功");
        } failure:^(NSError *error) {
            NSLog(@"更新名称失败: %@", error);
        }];
    }
    failure:^(NSError *error) {
        NSLog(@"激活失败: %@", error);
    }];
```

| 回调 | 参数 | 说明 |
| --- | --- | --- |
| `success` | `ThingSmartDeviceModel *deviceModel` | 激活成功，通过 `deviceModel.devId` 获取设备 ID |
| `failure` | `NSError *error` | 激活失败，`error` 包含错误码与描述 |

## 4. 完整示例

```objc
#import <ThingSmartDeviceCoreKit/ThingSmartBTService.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NSArray<ThingSmartBTModel *> *list = [[ThingSmartBTService shareInstance] getConnectedBluetoothDevices];
ThingSmartBTModel *btModel = list.firstObject;
if (!btModel) return;

ThingSmartBTActiveWithoutUUIDParam *params = [[ThingSmartBTActiveWithoutUUIDParam alloc] init];
params.productKey = @"你的productKey";
params.btName     = btModel.name;
params.homeId     = currentHomeId;
params.mac        = btModel.mac;

[[ThingSmartBTService shareInstance] activeBTDeviceWithoutUUIDParams:params
    success:^(ThingSmartDeviceModel * _Nonnull deviceModel) {
        NSLog(@"激活成功，devId: %@", deviceModel.devId);
        [[ThingSmartBTService shareInstance] updateBTName:btModel.name
                                                    devId:deviceModel.devId
                                                  success:^{
            NSLog(@"设备名称更新成功");
        } failure:^(NSError *error) {
            NSLog(@"设备名称更新失败，但激活已成功");
        }];
    }
    failure:^(NSError *error) {
        NSLog(@"激活失败: %@", error);
    }];
```

## 5. 涉及类与方法速查

| 类 | 方法 | 用途 |
| --- | --- | --- |
| `ThingSmartBTService` | `+shareInstance` | 获取单例 |
| `ThingSmartBTService` | `-getConnectedBluetoothDevices` | 获取已连接 BT 设备列表 |
| `ThingSmartBTService` | `-activeBTDeviceWithoutUUIDParams:success:failure:` | 激活未授权 BT 设备 |
| `ThingSmartBTService` | `-updateBTName:devId:success:failure:` | 更新设备蓝牙名称（可选） |
| `ThingSmartBTActiveWithoutUUIDParam` | 参数对象 | 激活参数 |
| `ThingSmartBTModel` | 数据模型 | BT 设备信息 |

## 6. 入门版耳机 `productKey` 自动拉取

激活入门版耳机时，可先通过云端接口自动获取可激活产品的 `productKey`（`BizBundleDemo` 在获取失败时默认回退到输入框预填 PID `hztiq4li`）：

- 接口：`m.thing.product.activatable.get`（version `1.0`）
- 入口：Demo 中位于「我的 → 设备与家庭 → 蓝牙耳机激活（入门版）」

## 7. 蓝牙设备主动回连与在线态刷新

### 7.1 主动回连指定 BLE 设备

使用 `ThingSmartBLEManager`（`<ThingSmartBLEKit/ThingSmartBLEKit.h>`）发起主动回连，调用前需确认 `isPoweredOn == YES` 且 `device.uuid.length > 0`：

```objc
ThingSmartBLEManager *bleManager = [ThingSmartBLEManager sharedInstance];
if (bleManager.isPoweredOn && device.uuid.length > 0) {
    [bleManager startListening:NO];
    [bleManager connectBLEWithDeviceId:device.devId
                                  uuid:device.uuid
                               success:^{
        NSLog(@"回连成功: %@", device.devId);
    } failure:^(NSError *error) {
        NSLog(@"回连失败: %@", error);
    }];
}
```

### 7.2 扫描并回连附近已激活设备

```objc
[[ThingSmartBLEManager sharedInstance] scanActivatedDeviceWithTimeInterval:12.0
                                                               scanHandler:^(NSString *devId) {
    NSLog(@"发现已绑定设备: %@", devId);
} finishHandler:^{
    NSLog(@"扫描完成");
}];
```

### 7.3 刷新家庭设备与实时在线状态

- **手动刷新必须调用云端拉取**：`[home getHomeDataWithSuccess:failure:]`，不要仅读取内存缓存 `home.deviceList`。
- **判断实时在线态**：优先读取 `[ThingSmartDevice deviceWithDeviceId:devId].deviceModel.isOnline`，避免使用页面进入时缓存的旧模型快照。
- **入门版经典蓝牙在线判断**：可结合 `(device.onlineType & ThingSmartDeviceOnlineTypeSysBT) != 0` 判断系统蓝牙连接状态。

## 8. 设备品类识别元数据（`configMetas`）

| Meta Key | 格式 / 示例 | 含义 |
| --- | --- | --- |
| `tyabiw4jrd` | JSON `{"product_type":"pro_version"}` | 产品类型：`pro_version`（Pro 耳机）、`entry_version`（入门耳机）、`os_buds` / `os buds`（AI 耳机）、`card`（录音卡）、`glasses`（眼镜）、`phone` |
| `tyabim4spe` | `1` | 支持录音能力标识 |
| `tyabiw4r8f` | JSON `{"audio_code_format":"opus_celt"}` | 决定 `ttsEncode`（`opus_celt` 时 `config.ttsEncode = 1`、`ttsConfig.encode = 2`） |

## 9. 跳转设备小程序面板页

点击设备列表项时，通过 `ThingSmartBizCore` 获取 `ThingPanelProtocol` 跳转对应设备的小程序面板：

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
            NSLog(@"打开设备面板失败: %@", error);
        }
    }];
}
```

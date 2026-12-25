# 家庭管理接入规范

家庭是抽象于全屋智能场景的概念，指用户在以家或场所为单位的范围内所有设备、账号、权限等信息的集合。

> 在重构后的 `BizBundleDemo` 中，家庭管理入口已并入 **Tab 4「我的 → 家庭管理」**（通过 `ThingFamilyProtocol` 调用 `gotoFamilyManagement`），并在 `MainTabBarController` 启动时自动拉取或创建默认家庭，作为 `ownerId` 供权益与智能体链路使用。

## 1. 核心能力

- 查询家庭列表
- 获取家庭下所有设备、群组
- 添加、修改和移除单个家庭
- 管理家庭名称、地理位置、房间列表与成员信息
- 监听家庭下设备添加、信息修改、移除及状态变化

## 2. 家庭信息管理

用户登录成功后需通过 `ThingSmartHomeManager` 查询家庭列表，再初始化 `ThingSmartHome` 并调用 `getHomeDataWithSuccess:failure:` 获取家庭详情，之后才可操作家庭内设备。

| 类名 / 协议名 | 说明 |
| --- | --- |
| `ThingSmartHomeManager` | 家庭列表与缓存管理类 |
| `ThingSmartHome` | 单个家庭管理类 |
| `ThingSmartHomeDelegate` | 家庭下信息变更回调 |

> 获取家庭下所有设备、群组前需先调用 `getHomeDataWithSuccess:failure:`，否则 `homeModel`、`roomList`、`deviceList`、`groupList`、`sharedDeviceList`、`sharedGroupList` 均无数据。

## 3. 查询家庭列表

```objc
// 查询家庭列表（仅含基础信息）
- (void)getHomeListWithSuccess:(void(^)(NSArray<ThingSmartHomeModel *> *homes))success
                       failure:(ThingFailureError)failure;
```

## 4. 查询家庭详细信息

```objc
- (void)getHomeDataWithSuccess:(void (^)(ThingSmartHomeModel *homeModel))success
                       failure:(ThingFailureError)failure;
```

## 5. 家庭缓存数据

每次接口请求更新家庭数据后都会本地缓存；App 下次启动时自动加载缓存，可通过 `waitLoadCacheComplete:` 等待缓存就绪：

```objc
- (void)waitLoadCacheComplete:(void (^)(BOOL complete))block;

- (void)getCacheHome {
    [self.homeManager waitLoadCacheComplete:^(BOOL complete) {
        NSLog(@"load home cache complete");
    }];
}
```

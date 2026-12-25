# Family Management Integration Rules

A Family (Home) represents a logical grouping of devices, members, permissions, and rooms belonging to a user.

> In the refactored `BizBundleDemo`, Family Management is merged into **Tab 4: Mine → Family Management** (calling `gotoFamilyManagement` via `ThingFamilyProtocol`). `MainTabBarController` automatically loads or creates a default home on startup to supply `ownerId` for benefits and AI Agent flows.

## 1. Capabilities

- Query home list and home details (devices, groups, rooms, members)
- Create, rename, and remove homes
- Observe device additions, edits, removals, and status updates

## 2. Core Classes

| Class / Protocol | Purpose |
| --- | --- |
| `ThingSmartHomeManager` | Manages home list and local cache |
| `ThingSmartHome` | Manages a single home |
| `ThingSmartHomeDelegate` | Callbacks for changes inside a home |

> Always call `getHomeDataWithSuccess:failure:` before reading `homeModel`, `roomList`, `deviceList`, `groupList`, `sharedDeviceList`, or `sharedGroupList`.

## 3. Query Home List

```objc
- (void)getHomeListWithSuccess:(void(^)(NSArray<ThingSmartHomeModel *> *homes))success
                       failure:(ThingFailureError)failure;
```

## 4. Query Home Details

```objc
- (void)getHomeDataWithSuccess:(void (^)(ThingSmartHomeModel *homeModel))success
                       failure:(ThingFailureError)failure;
```

## 5. Wait for Home Cache

```objc
- (void)waitLoadCacheComplete:(void (^)(BOOL complete))block;

- (void)getCacheHome {
    [self.homeManager waitLoadCacheComplete:^(BOOL complete) {
        NSLog(@"load home cache complete");
    }];
}
```

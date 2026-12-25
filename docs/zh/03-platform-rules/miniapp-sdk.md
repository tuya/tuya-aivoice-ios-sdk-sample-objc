# 小程序 SDK 接入规范

> 说明：如选择 **纯 Native 接入**（完全自研 UI，不运行小程序），可直接使用 [Tuya AI Voice iOS Native SDK 接口文档](../01-sdk-reference/ios-native-sdk-api.md)。本页仅在需要混合运行涂鸦小程序（AI 笔记 / AI 翻译等）时参考。

MiniApp SDK 提供小程序开发、部署、体验分析与上线全流程能力，采用逻辑层（QuickJS / JavaScriptCore / V8）与视图层（WebView）双线程架构。

## 1. 头文件依赖

```objc
#import <ThingSmartMiniAppBizBundle/ThingSmartMiniAppBizBundle.h>
```

## 2. SDK 初始化

在 App 启动时调用初始化 API，确保小程序框架正常运行：

```objc
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [[ThingMiniAppClient initialClient] initialize];
    return [[ThingModuleManager sharedInstance] application:application didFinishLaunchingWithOptions:launchOptions];
}
```

## 3. 打开小程序

支持三种方式打开小程序：

```objc
// 方式一：通过 AppID 打开线上小程序
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h"];
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h" params:@{@"key": @"value"}];
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h" appVersion:@"1.0.0" params:@{}];

// 方式二：通过 URL 打开指定页面（仅支持线上版本）
[[ThingMiniAppClient coreClient] openMiniAppByUrl:@"godzilla://tydhopggfziofo1h9h/pages/home/index" params:@{}];

// 方式三：通过二维码打开（支持正式版 / 开发版 / 体验版 / IDE 调试版）
[[ThingMiniAppClient coreClient] openMiniAppByQrcode:@"qrcodeString" params:@{}];
```

### 3.1 AI 笔记与 AI 翻译常用路由

**AI 笔记**（AppID: `tyylldwlb8411tg8u2`）：
- 主页：`thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex`
- 录音：`thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DliveRecording`
- 同声传译：`thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DsimultaneousInterpretation`
- 实时转写：`thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DrealTimeRecording`

**AI 翻译**（AppID: `ty0u9m1s5ea1k71m2h`）：
- 主页：`thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2Fhome%2Findex`
- 同声传译：`thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2Fsimultaneous%2Findex`
- 对话翻译：`thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2FFaceToFace%2Findex`

## 4. 缓存管理、预下载与调试

```objc
// 清理全部小程序缓存
[[ThingMiniAppClient coreClient] clearCache];

// 预下载正式版小程序（加快启动速度）
[[ThingMiniAppClient coreClient] preloadMiniApp:@"tydhopggfziofo1h9h"];

// 开启 vConsole 调试（仅限开发阶段使用，线上请关闭）
[[ThingMiniAppClient debugClient] vConsoleDebugEnable:YES];
```

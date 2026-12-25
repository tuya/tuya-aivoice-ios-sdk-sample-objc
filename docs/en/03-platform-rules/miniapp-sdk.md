# MiniApp SDK Integration Rules

> Note: For **pure Native integration** (fully custom UI without the mini-program runtime), refer directly to the [Tuya AI Voice iOS Native SDK API Reference](../01-sdk-reference/ios-native-sdk-api.md). Use this document only when running Tuya mini-programs in hybrid mode.

The MiniApp SDK delivers a dual-thread runtime (QuickJS / JavaScriptCore / V8 logic layer + WebView view layer) covering development, deployment, analytics, and release workflows.

## 1. Header Dependency

```objc
#import <ThingSmartMiniAppBizBundle/ThingSmartMiniAppBizBundle.h>
```

## 2. Initialization

```objc
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [[ThingMiniAppClient initialClient] initialize];
    return [[ThingModuleManager sharedInstance] application:application didFinishLaunchingWithOptions:launchOptions];
}
```

## 3. Launching Mini-Programs

```objc
// By AppID (production release)
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h"];
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h" params:@{@"key": @"value"}];
[[ThingMiniAppClient coreClient] openMiniAppByAppId:@"tydhopggfziofo1h9h" appVersion:@"1.0.0" params:@{}];

// By URL (specific page, production release only)
[[ThingMiniAppClient coreClient] openMiniAppByUrl:@"godzilla://tydhopggfziofo1h9h/pages/home/index" params:@{}];

// By QR code (production / dev / trial / IDE debug)
[[ThingMiniAppClient coreClient] openMiniAppByQrcode:@"qrcodeString" params:@{}];
```

### 3.1 Common Routes for AI Note & AI Translate

**AI Note** (`tyylldwlb8411tg8u2`):
- Home: `thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex`
- Recording: `thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DliveRecording`
- Simultaneous: `thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DsimultaneousInterpretation`
- Real-Time Transcription: `thingSmart://miniApp?url=godzilla%3A%2F%2Ftyylldwlb8411tg8u2%2Fpages%2Fhome%2Findex%3FmodeKey%3DrealTimeRecording`

**AI Translate** (`ty0u9m1s5ea1k71m2h`):
- Home: `thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2Fhome%2Findex`
- Simultaneous: `thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2Fsimultaneous%2Findex`
- Face-to-Face: `thingSmart://miniApp?url=godzilla%3A%2F%2Fty0u9m1s5ea1k71m2h%2Fpages%2FFaceToFace%2Findex`

## 4. Cache, Preload & Debugging

```objc
[[ThingMiniAppClient coreClient] clearCache];
[[ThingMiniAppClient coreClient] preloadMiniApp:@"tydhopggfziofo1h9h"];

// Enable vConsole during development only
[[ThingMiniAppClient debugClient] vConsoleDebugEnable:YES];
```

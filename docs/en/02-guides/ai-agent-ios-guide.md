# AI Agent iOS Integration Guide (AI Voice Chat)

Based on this Demo's Objective-C implementation (Tab 3 **`AI Voice Chat`** — `EmotionChatViewController` + `EmotionAIStreamService`), this guide explains how to integrate Tuya AI Stream agents for two independent modes: **Message Chat** (text + short voice) and **Real-Time Call** (continuous audio stream + multi-turn speech).

## 1. Prerequisites

1. Create an app on Tuya Developer Platform, configure App Key/Secret, initialize the SDK (`AppDelegate.m`), and sign in (`AuthService`).
2. Confirm AI Agent and AI Stream capabilities are enabled and obtain your `solutionCode` and matching configuration.
3. Prepare an accessible `deviceId` (if using device proxy identity) or a valid `homeId` as `ownerId`.
4. Add `NSMicrophoneUsageDescription` to `Info.plist` and request microphone permission before recording.
5. Add the AI Stream SDK matching your project. This Demo declares `ThingSmartBusinessExtensionKitAIStreamExtra ~> 7.11.0`, resolving to **`ThingSmartStreamChannelKit 2.6.4`** and **`ThingSmartStreamBizKit 2.4.0`**.

```objc
#import <ThingSmartStreamChannelKit/ThingSmartStreamChannelKit.h>
#import <ThingSmartStreamBizKit/ThingSmartStreamBizKit.h>
```

The Demo `Podfile` and app target use **`iOS 15.0`**.

## 2. Configuration Parameters

| Parameter | Usage | Requirement |
| --- | --- | --- |
| `solutionCode` | Agent identifier used to fetch tokens (labeled Agent ID in Demo) | Required |
| `ownerId` | Token query scope (positive integer or current `homeId`) | Required per service contract |
| `miniProgramId` | Sent inside token request `extParams` | Confirm whether required for your solution |
| `useDeviceIdentity` | `NO` for App identity; `YES` for device proxy identity | Required |
| `deviceId` | Device ID when `useDeviceIdentity = YES` | Conditional |
| `ttsEnabled` | Passed as `needTts` at session creation and gates local TTS playback | Default `YES` |

Demo writes test values inside `#if DEBUG` in `MainTabBarController.m` only; Release builds must supply production parameters.

## 3. Foundation Architecture & Flow

![Tuya AI Foundation and Agent Integration Flow](../../assets/ai-agent-foundation-flow.png)

| Layer | Responsibility |
| --- | --- |
| Host App | Entry points, input mode switch, permissions, captions/messages, call controls |
| Tuya SDK Foundation | `ThingSmartStreamClient` (connection, token/session, events, data I/O); `ThingStreamRecorder` / `ThingStreamPlayer` |
| Tuya Cloud Foundation | Auth, session/event scheduling, routing, and optional ASR/VAD/TTS services |
| Associated Agent | Generates AI responses without requiring the client to call models directly |

`connection`, `sessionId`, and `eventId` are distinct and non-interchangeable. Always dispatch UI updates onto the main thread.

### Mode Comparison

| Aspect | Message Chat: Text | Message Chat: Short Voice | Real-Time Call |
| --- | --- | --- | --- |
| Uplink | Text packets | Opus audio chunks while pressed | Continuous PCM (16 kHz / Mono / 16-bit) |
| Event Lifecycle | One event per message | One event per voice utterance | Long-lived conversation event ended on hang-up |
| Responses | NLG (+ optional TTS) | ASR + NLG (+ optional TTS) | Multi-turn ASR + NLG (+ optional TTS) |

## 4. Connecting & Creating a Session

```objc
self.client = useDeviceIdentity
    ? [ThingSmartStreamClient clientForAgentDevice:deviceId]
    : [ThingSmartStreamClient clientForApp];
[self.client addDelegate:self];

void (^createSession)(void) = ^{
    ThingStreamQueryAgentTokenParams *params = [ThingStreamQueryAgentTokenParams new];
    params.solutionCode = solutionCode;
    params.ownerId = ownerId;
    params.api = @"m.life.ai.token.get";
    params.apiVerion = @"1.0"; // exact property spelling in current SDK
    NSMutableDictionary *ext = [@{
        @"miniProgramId": miniProgramId ?: @"",
        @"needTts": @(needTTS)
    } mutableCopy];
    if (isLiveCall) ext[@"needAsr"] = @YES;
    if (useDeviceIdentity) ext[@"deviceId"] = deviceId;
    params.extParams = ext;
    [self.client createSessionWithQueryParams:params
                             reuseDataChannel:NO
                                cacheBasePath:cacheDirectory
                                     userData:@""
                                   completion:^(ThingStreamSessionInfo *info, NSError *error) {
        if (error || !info.sessionID.length) { return; }
        self.sessionId = info.sessionID;
    }];
};
if (self.client.isConnected) createSession();
else [self.client connect:^(__unused NSString *connectionId) { createSession(); }];
```

## 5. Message Chat (Text & Short Voice)

### 5.1 Text Input

Each text request executes `sendEventStart` → `sendTextData` → `sendEventEnd`, then receives replies asynchronously via delegate:

```objc
[self.client sendEventStart:self.sessionId userData:nil success:^(NSString *eventId) {
    ThingStreamTextPacketModel *packet =
        [ThingStreamTextPacketModel packetWithText:text sessionID:self.sessionId dataChannel:nil];
    [self.client sendTextData:packet completion:^(BOOL success, NSError *error) {
        if (!success) { return; }
        [self.client sendEventEnd:eventId sessionId:self.sessionId userData:nil
                       completion:^(BOOL ended, NSError *endError) {}];
    }];
} failure:^(NSError *error) {}];
```

### 5.2 Short Voice Input

Uses `ThingStreamRecorderExtendConfig defaultOpusConfig`: create an Event, send `firstAudioPacket`, stream encoded packets inside `recorderDidRecVoicePacket:`, finish with `StreamEnd` + `sendEventEnd` (or `sendEventChatBreak` on cancel).

### 5.3 Replies: ASR, NLG & TTS

- `streamClientDidReceiveText:`: read `packet.text` (fallback UTF-8 `packet.payload`). For `ASR`, read `data.text`; for `NLG`, read `data.content` and `data.appendMode`. Track multi-turn rounds using `bizId` / event ID.
- `streamClientDidReceiveAudio:`: configure `ThingStreamPlayer` (`supportPlayWhileRecord = YES`) on `StreamStart` / `OnlyOne`, feed chunks via `feedData:isLast:`, and mark completion on `StreamEnd`.

## 6. Real-Time Call

```objc
NSString *userData = @"{\"chatAttributes\":{\"asr.enableVad\":true,\"processing.interrupt\":true}}";
[self.client sendEventStart:self.sessionId userData:userData success:^(NSString *eventId) {
    self.eventId = eventId;
    ThingStreamAudioPacketModel *first =
        [ThingStreamAudioPacketModel packetWithPayload:nil sessionID:self.sessionId
                                           dataChannel:nil streamFlag:ThingStreamPacketStreamFlagStreamStart
                                             codecType:ThingStreamAttributeAudioCodecPCM
                                              channels:ThingStreamAttributeAudioChannelsMono
                                            sampleRate:16000 bitDepth:16];
    [self.client sendAudioData:first completion:^(BOOL success, NSError *error) {
        if (!success) { return; }
        self.recorder = [[ThingStreamRecorder alloc] initWithDelegate:self];
        ThingStreamRecorderExtendConfig *config = [ThingStreamRecorderExtendConfig defaultConfig];
        config.vadModelPath = nil; // disables local VAD only; cloud VAD remains controlled by chatAttributes
        [self.recorder updateRecorderExtendConfig:config];
        [self.recorder initVoiceDetector];
        [self.recorder startRecorder:YES];
    }];
} failure:^(NSError *error) {}];
```

Hang-up order: stop recorder → send `StreamEnd` → `sendEventEnd` → `closeSession:withCode:completion:` → remove delegate → `destroy` (device identity) or `disconnect` (App identity). Note that after a `ServerVAD` event, validate multi-turn event re-creation rules against your backend contract.

## 7. Troubleshooting & Reference Code

| Symptom | Check |
| --- | --- |
| Token / Session failure | Login state, agent/home/device binding, `miniProgramId`, service enablement |
| Mic denied / start failure | Request permission, clean up created event |
| Disconnect / expired token | Stop uplink, reconnect, refresh token & session |
| Missing ASR / NLG / TTS | `needAsr` / `needTts`, audio format, player setup, audio route |

Reference files:
- `tuya-aivoice-ios-sdk-sample-objc/Services/EmotionAIStreamService.{h,m}`
- `tuya-aivoice-ios-sdk-sample-objc/Views/EmotionChat/EmotionChatViewController.{h,m}`
- `tuya-aivoice-ios-sdk-sample-objc/Views/Main/MainTabBarController.m`

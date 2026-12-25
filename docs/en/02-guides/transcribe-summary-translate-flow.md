# Tuya iOS Native SDK Transcribe / Summary / Translate Flow

This guide walks through the complete Native pipeline using `TUniAudioDetectManager` (`7.11.15`): **Pre-flight check → Submit job → Listen for async status → Parse JSON & render → Dual-write editing**, with zero mini-program bridge dependencies.

## 1. Call Boundaries & Pre-Flight Checks

1. **Availability pre-flight (recommended)**: Call `[ThingAudioAuthorizationManager sharedInstance] checkAvailabilityWithRequest:completion:` to verify login, microphone permission, AI agreement, device capabilities, and benefit quota (app sources automatically map to `source="app"`, `devId=""`).
2. **Task & listener order**:
   - Gather `fileId` (local primary key) and `recordId` (business unique ID) from the same recording.
   - Register `addSyncListener:` **before** calling `processRecordTransferResult:taskType:progress:success:failure:`.
   - The `success` block confirms **request submission only** — never treat it as AI completion. Use `uploadStatusResult:` as the source of truth.

## 2. End-to-End Flow Diagram

```mermaid
flowchart TB
    P["checkAvailabilityWithRequest (Permissions / Agreement / Quota)"] --> A["Prepare fileId + recordId"]
    A --> B["addSyncListener:listener"]
    B --> C["Build params + taskType"]
    C --> D["processRecordTransferResult"]
    D --> E{"Submission result"}
    E -->|"failure"| F["Handle NSError / Retry"]
    E -->|"success"| G["Wait for uploadStatusResult:"]
    G --> H["Filter items by recordId"]
    H --> I{"Task status"}
    I -->|"In progress"| G
    I -->|"Succeeded"| J["Query final result by fileId"]
    I -->|"Failed"| F
    J --> M["Recursively parse JSON -> Segments / Markdown / Smart Chapters / Mind Map"]
    M --> K["Render content (or AI Empty State + Generate button)"]
    K --> N["User edit -> ThingAudioNoteManager dual save"]
    K --> L["removeSyncListener:listener"]
    F --> L
```

> `taskType`: `0` transcription, `1` summary, `2` translation. Always wait for `transferStatus == 2` before starting summary or translation jobs.

### 2.1 Listener Ordering Rules

- Always call `addSyncListener:` before submitting a job so fast status events are never missed.
- Pass the exact same listener instance to `removeSyncListener:`.
- `uploadStatusResult:` can deliver updates for multiple recordings at once — filter strictly by **`item.recordId`**, never `fileId`.
- Dispatch UI updates to the main thread.
- Remove the listener when leaving the screen or tearing down the controller.

## 3. Submit Job API

```objc
- (nullable NSString *)processRecordTransferResult:(ThingAudioRecordUploadFileParams *)params
                                          taskType:(NSInteger)taskType
                                          progress:(nullable void (^)(double progress, int status))progress
                                           success:(nullable ThingAudioDetectNativeSuccess)success
                                           failure:(nullable ThingAudioDetectNativeFailure)failure;
```

| `taskType` | Job Type | Required / Recommended Parameters |
| --- | --- | --- |
| `0` | Transcription | `fileId`, `recordId`, `language` (ASR hint), `enableSpeaker` |
| `1` | Summary | `fileId`, `recordId`, `summaryLang`; optional `templateCode` (nil = default), `enableSpeaker` |
| `2` | Translation | `fileId`, `recordId`, `transLang` (required target language); optional `language` |

> Fetch languages and summary templates dynamically via `ThingAudioConfigurationManager` (`getSupportedLanguagesForScene:`, `getTranslationLanguagesForScene:`, `getRecommendedSummaryTemplatesWithSuccess:`).

### 3.1 Callback Semantics

- `progress(progress, status)`: upload phase only (`0` start, `1` update, `2` finished, `3` cancelled).
- `success`: request accepted; final status arrives on `uploadStatusResult:`.
- `failure(error)`: request-phase failure. On `AUDIO_RECORD_NOT_EXIST`, the SDK performs one automatic record sync and retries once.

## 4. Delegate Status & Result Queries

| Field | Values | Query After Success |
| --- | --- | --- |
| `transferStatus` | `0` idle, `1` processing, `2` succeeded, `3` failed | `2` → `getRecordTransferRecognizeResult:fileId:` |
| `summaryStatus` | `0` legacy, `1` idle, `2` processing, `3` succeeded, `4` failed | `3` → `getRecordTransferSummaryResult:fileId:` |
| `translateStatus` | `0` idle, `1` processing, `2` succeeded, `3` failed | `2` → re-query `getRecordTransferRecognizeResult:fileId:` for translations |

## 5. JSON Parsing & Rendering Guidelines (Never Render Raw JSON)

Both `getRecordTransferRecognizeResult:` and `getRecordTransferSummaryResult:` often return **JSON or nested serialized JSON strings**. Parse defensively before rendering (aligned with `AINote` and `BizBundleDemo`'s `AINoteDetailViewController`):

### 5.1 Transcription / Translation JSON

Possible shapes:
- Array: `[{"transcript":"...","translation":"...","timeOffset":"1.69s","speaker":"..."}]`
- Wrapped object: `{"text":"[...]"}` or `{"list":[...]}`

Field mapping: `timeOffset` (seconds if ending in `"s"`, otherwise milliseconds / 1000), `transcript`, `translation`, `speaker` / `channel`.

### 5.2 Summary JSON

```json
{
  "title": "AI-generated title",
  "summary": "## Overview\n\n- Bullet 1\n- Bullet 2",
  "outline": "[{\"title\":\"Intro\",\"time\":\"00:00\"}]",
  "question": "[...]",
  "imageUrl": "https://..."
}
```

- Recursively decode serialized JSON so raw `{...}` payloads never leak into the UI.
- Render `summary` as **Markdown** (headings `#`/`##`/`###`, bold `**...**`, bullets).
- Parse `outline` JSON separately to drive **Smart Chapters** (seekable timestamps) and the **Mind Map** tab.
- When a tab is empty, display an **AI empty state illustration + primary "Generate" button** (opening the 3-step Smart Match / Custom → Template → More Templates sheet).

## 6. Dual-Write Local & Cloud Editing

Use `ThingAudioNoteManager` so edits persist locally and sync across devices:

```objc
ThingAudioTranscriptionEditItem *item = [ThingAudioTranscriptionEditItem new];
item.index = segmentIndex; // required by content.edit v2.0
item.transcript = editedText;

ThingAudioTranscriptionEditRequest *req = [ThingAudioTranscriptionEditRequest new];
req.recordId = self.recordId;
req.fileId = self.fileId;
req.deviceId = self.deviceId;
req.items = @[item];
req.fullLocalText = serializedSegmentsJSON;
req.scope = ThingAudioSaveScopeLocalAndCloud;

[[ThingAudioNoteManager sharedInstance] updateTranscriptionWithRequest:req
                                                            completion:^(ThingAudioSaveResult *result) {
    if (result.localSaved && result.cloudSaved) {
        // Saved locally and synced to cloud
    } else if (result.localSaved && result.pendingSync) {
        // Saved locally; inform user that cloud sync is pending
    }
}];
```

For summaries, call `updateSummaryWithRequest:` (`m.wearable.audio.summary.edit` v1.0 + local `updateSummary:`).

## 7. Minimal Native Example

```objc
#import <TUniAudioDetectManager/ThingAudioNativeSDK.h>

@interface AudioProcessClient : NSObject <ThingAudioRecordSyncManagerDelegate>
@property (nonatomic, assign) long long fileId;
@property (nonatomic, copy) NSString *recordId;
@end

@implementation AudioProcessClient

- (void)startListening {
    [[ThingAudioDetectManagerNative sharedInstance] addSyncListener:self];
}

- (void)stopListening {
    [[ThingAudioDetectManagerNative sharedInstance] removeSyncListener:self];
}

- (void)startTranscription {
    ThingAudioRecordUploadFileParams *params = [ThingAudioRecordUploadFileParams new];
    params.fileId = self.fileId;
    params.recordId = self.recordId;
    params.language = @"zh";
    params.enableSpeaker = YES;

    [[ThingAudioDetectManagerNative sharedInstance] processRecordTransferResult:params
                                                                       taskType:0
                                                                       progress:^(double progress, int status) {
        NSLog(@"Upload progress %.1f, status %d", progress, status);
    }
                                                                        success:^{
        NSLog(@"Submitted; waiting for uploadStatusResult:");
    }
                                                                        failure:^(NSError *error) {
        NSLog(@"Submit failed: %@", error.localizedDescription);
    }];
}

- (void)uploadStatusResult:(ThingFileUpdateStatusResult *)result {
    for (ThingFileUpdateStatusItem *item in result.items) {
        if (![item.recordId isEqualToString:self.recordId]) continue;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (item.transferStatus == 2 || item.translateStatus == 2) {
                [self fetchTranscription];
            }
            if (item.summaryStatus == 3) {
                [self fetchSummary];
            }
        });
    }
}

- (void)fetchTranscription {
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferRecognizeResult:self.fileId
                                                                            success:^(NSString *text) {
        // Parse JSON segments before rendering
    } failure:^(NSError *error) {
        NSLog(@"Query failed: %@", error.localizedDescription);
    }];
}

- (void)fetchSummary {
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferSummaryResult:self.fileId
                                                                          success:^(NSString *text) {
        // Recursively decode {title, summary, outline, question, imageUrl}
    } failure:^(NSError *error) {
        NSLog(@"Query failed: %@", error.localizedDescription);
    }];
}

@end
```

## 8. Integration Checklist

- `fileId` and `recordId` match the same recording; register listener before submitting and remove on exit.
- Filter `uploadStatusResult:` by `recordId`; success values are `transferStatus == 2`, `summaryStatus == 3`, `translateStatus == 2`.
- Decode JSON and render Markdown cleanly; show empty-state CTA when no content exists yet.
- Prefer `ThingAudioNoteManager` (`ThingAudioSaveScopeLocalAndCloud`) for edits and surface `pendingSync` explicitly.

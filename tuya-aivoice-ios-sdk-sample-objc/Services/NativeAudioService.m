//
//  NativeAudioService.m
//  AIVoiceDemo
//

#import "NativeAudioService.h"
#import <AVFAudio/AVFAudio.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>

@interface NativeAudioService ()
@property (nonatomic, strong) id<ThingAudioDetectManagerNativeProtocol> manager;
@end

@implementation NativeAudioService

+ (instancetype)sharedInstance {
    static NativeAudioService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[NativeAudioService alloc] initWithManager:[ThingAudioDetectManagerNative sharedInstance]];
    });
    return instance;
}

- (instancetype)init {
    return [self initWithManager:[ThingAudioDetectManagerNative sharedInstance]];
}

- (instancetype)initWithManager:(id<ThingAudioDetectManagerNativeProtocol>)manager {
    self = [super init];
    if (self) {
        _manager = manager;
    }
    return self;
}

#pragma mark - Shared domain helpers

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)supportedLanguages {
    static NSArray *languages = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        languages = @[
            @{@"code": @"zh", @"name": @"中文"},
            @{@"code": @"en", @"name": @"英语"},
            @{@"code": @"ja", @"name": @"日语"},
            @{@"code": @"ko", @"name": @"韩语"},
            @{@"code": @"fr", @"name": @"法语"},
            @{@"code": @"de", @"name": @"德语"},
            @{@"code": @"es", @"name": @"西班牙语"},
            @{@"code": @"ru", @"name": @"俄语"},
            @{@"code": @"it", @"name": @"意大利语"},
            @{@"code": @"pt", @"name": @"葡萄牙语"},
            @{@"code": @"th", @"name": @"泰语"},
            @{@"code": @"vi", @"name": @"越南语"},
            @{@"code": @"ar", @"name": @"阿拉伯语"},
            @{@"code": @"hi", @"name": @"印地语"},
        ];
    });
    return languages;
}

+ (NSString *)languageDisplayNameForCode:(NSString *)code {
    for (NSDictionary<NSString *, NSString *> *item in [self supportedLanguages]) {
        if ([item[@"code"] isEqualToString:code]) {
            return [NSString stringWithFormat:@"%@ (%@)", item[@"name"], code];
        }
    }
    return code ?: @"";
}

+ (NSString *)ttsPlaybackModeTitle:(ThingAudioTtsPlaybackMode)mode {
    switch (mode) {
        case ThingAudioTtsPlaybackModeDeferred:
            return @"仅缓存";
        case ThingAudioTtsPlaybackModePlayAndCache:
            return @"播放并缓存";
        case ThingAudioTtsPlaybackModeImmediate:
        default:
            return @"实时播放";
    }
}

+ (void)requestMicrophonePermissionWithCompletion:(void (^)(BOOL granted))completion {
    AVAudioSessionRecordPermission permission = [AVAudioSession sharedInstance].recordPermission;
    if (permission == AVAudioSessionRecordPermissionGranted) {
        native_main(^{ if (completion) completion(YES); });
        return;
    }
    if (permission == AVAudioSessionRecordPermissionDenied) {
        native_main(^{ if (completion) completion(NO); });
        return;
    }
    [[AVAudioSession sharedInstance] requestRecordPermission:^(BOOL granted) {
        native_main(^{ if (completion) completion(granted); });
    }];
}

#pragma mark - Main-thread helper

/// 将 block 派发到主线程执行。
static void native_main(void(^block)(void)) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

#pragma mark - Recording control

- (nullable ThingAudioRecordObject *)activeTaskWithDeviceId:(NSString *)deviceId {
    return [self.manager recordTransferTaskWithDeviceId:deviceId];
}

- (void)startRecordingWithDeviceId:(NSString *)deviceId
                            config:(ThingAudioRecordConfig *)config
                           success:(nullable void(^)(ThingAudioRecordObject *task))success
                           failure:(nullable NativeAudioFailure)failure {
    [self.manager startAudioRecordingWithDeviceId:deviceId config:config success:^(ThingAudioRecordObject *task) {
        native_main(^{ if (success) success(task); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)pauseRecordingWithDeviceId:(NSString *)deviceId
                           success:(nullable void(^)(void))success
                           failure:(nullable NativeAudioFailure)failure {
    [self.manager pauseRecordTransferWithDeviceId:deviceId success:^{
        native_main(^{ if (success) success(); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)resumeRecordingWithDeviceId:(NSString *)deviceId
                            success:(nullable void(^)(void))success
                            failure:(nullable NativeAudioFailure)failure {
    [self.manager resumeRecordTransferWithDeviceId:deviceId success:^{
        native_main(^{ if (success) success(); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)stopRecordingWithDeviceId:(NSString *)deviceId
                          success:(nullable void(^)(void))success
                          failure:(nullable NativeAudioFailure)failure {
    [self.manager stopRecordTransferWithDeviceId:deviceId success:^{
        native_main(^{ if (success) success(); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

#pragma mark - Listener forwarding

- (void)addRecordListener:(id<ThingAudioRecordManagerDelegate>)listener deviceId:(NSString *)deviceId {
    [self.manager addRecordListener:listener deviceId:deviceId];
}

- (void)removeRecordListener:(id<ThingAudioRecordManagerDelegate>)listener deviceId:(NSString *)deviceId {
    [self.manager removeRecordListener:listener deviceId:deviceId];
}

- (void)addSyncListener:(id<ThingAudioRecordSyncManagerDelegate>)listener {
    [self.manager addSyncListener:listener];
}

- (void)removeSyncListener:(id<ThingAudioRecordSyncManagerDelegate>)listener {
    [self.manager removeSyncListener:listener];
}

#pragma mark - File list & search

- (void)fetchAllRecordsWithSuccess:(nullable void(^)(NSArray<ThingAudioRecordFile *> *list))success
                           failure:(nullable NativeAudioFailure)failure {
    ThingAudioRecordFilesParams *params = [[ThingAudioRecordFilesParams alloc] init];
    // 按 recordTime 降序，展示最新录音在前。
    params.orderBy = @(1);
    params.asc = @(0);
    [self.manager getRecordTransferResultList:params success:^(NSArray<ThingAudioRecordFile *> *list) {
        native_main(^{ if (success) success(list ?: @[]); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)searchRecordsWithKeyword:(NSString *)keyword
                         success:(nullable void(^)(NSArray<ThingAudioRecordSearchMixResultItem *> *list))success
                         failure:(nullable NativeAudioFailure)failure {
    ThingAudioRecordSearchMixParams *params = [[ThingAudioRecordSearchMixParams alloc] init];
    params.content = keyword;
    [self.manager searchRecordTransferResult:params success:^(NSArray<ThingAudioRecordSearchMixResultItem *> *list) {
        native_main(^{ if (success) success(list ?: @[]); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

#pragma mark - File detail

- (void)fetchRecordDetailWithRecordId:(NSString *)recordId
                    amplitudeMaxCount:(NSInteger)amplitudeMaxCount
                              success:(nullable void(^)(ThingAudioRecordFile *file))success
                              failure:(nullable NativeAudioFailure)failure {
    [self.manager getRecordTransferResultDetail:recordId amplitudeMaxCount:amplitudeMaxCount success:^(ThingAudioRecordFile *file) {
        native_main(^{ if (success) success(file); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

#pragma mark - Transcription & Summary content

- (void)fetchTranscriptionWithFileId:(long long)fileId
                             success:(nullable void(^)(NSString *text))success
                             failure:(nullable NativeAudioFailure)failure {
    [self.manager getRecordTransferRecognizeResult:fileId success:^(NSString *text) {
        native_main(^{ if (success) success(text ?: @""); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)fetchSummaryWithFileId:(long long)fileId
                       success:(nullable void(^)(NSString *text))success
                       failure:(nullable NativeAudioFailure)failure {
    [self.manager getRecordTransferSummaryResult:fileId success:^(NSString *text) {
        native_main(^{ if (success) success(text ?: @""); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)fetchTranscriptionSentencesWithFileId:(long long)fileId
                                      success:(nullable void(^)(NSArray<ThingAudioRecordAsrResult *> *list))success
                                      failure:(nullable NativeAudioFailure)failure {
    ThingAudioRecordAsrsParams *params = [[ThingAudioRecordAsrsParams alloc] init];
    params.fileId = @(fileId);
    [self.manager getRecordTransferRealTimeResult:params success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
        native_main(^{ if (success) success(list ?: @[]); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

- (void)fetchTTSSentencesWithRecordId:(nullable NSString *)recordId
                             success:(nullable void(^)(NSArray<ThingAudioRecordAsrResult *> *list))success
                             failure:(nullable NativeAudioFailure)failure {
    ThingAudioRecordAsrsParams *params = [[ThingAudioRecordAsrsParams alloc] init];
    // 不传 fileId，覆盖尚未关联正式文件的对话分句。
    params.recordId = recordId;
    [self.manager getRecordTransferRealTimeResult:params success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
        NSMutableArray<ThingAudioRecordAsrResult *> *sentences = [NSMutableArray array];
        for (ThingAudioRecordAsrResult *sentence in list) {
            if (sentence.ttsPath.length > 0) {
                [sentences addObject:sentence];
            }
        }
        native_main(^{ if (success) success([sentences copy]); });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
}

#pragma mark - Offline processing

- (void)processRecordWithParams:(ThingAudioRecordUploadFileParams *)params
                       taskType:(NSInteger)taskType
                        success:(nullable void(^)(NSString * _Nullable taskId))success
                       progress:(nullable NativeAudioProcessProgress)progress
                        failure:(nullable NativeAudioFailure)failure {
    if (params == nil || params.fileId <= 0 || params.recordId.length == 0 ||
        taskType < 0 || taskType > 2) {
        NSError *error = [NSError errorWithDomain:@"NativeAudioService"
                                             code:1000
                                         userInfo:@{NSLocalizedDescriptionKey: @"转写/总结/翻译参数无效"}];
        native_main(^{ if (failure) failure(error); });
        return;
    }

    // 转写任务同步返回 taskId；总结和翻译没有任务 ID。
    // 使用容器延迟到下一次主线程 turn 回调，避免同步回调时 taskId 尚未赋值的竞态。
    NSMutableArray<NSString *> *taskIdBox = [NSMutableArray arrayWithCapacity:1];
    NSString *returnedTaskId = [self.manager processRecordTransferResult:params
                                                                taskType:taskType
                                                                progress:^(double value, int status) {
        native_main(^{ if (progress) progress(value, status); });
    } success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) success(taskIdBox.firstObject);
        });
    } failure:^(NSError *error) {
        native_main(^{ if (failure) failure(error); });
    }];
    if (returnedTaskId) {
        [taskIdBox addObject:returnedTaskId];
    }
}

@end

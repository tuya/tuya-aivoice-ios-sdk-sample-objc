//
//  AITranslateService.m
//  AIVoiceDemo
//

#import "AITranslateService.h"
#import "DeviceService.h"
#import "NativeAudioService.h"
#import <AVFAudio/AVFAudio.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>
#import <objc/message.h>

NSUInteger const AITranslateRecordTypeText = 4;
NSString * const AITranslatePhoneDeviceId = @"PHONE";

static NSString * const kTTSCompleteNotificationName = @"ThingAudioDetectManager_textTranslateTtsCompleteNotification";

static void ait_main(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

@implementation AITranslateTTSReadyEvent
@end

@implementation AITranslateLanguageOption
+ (instancetype)optionWithCode:(NSString *)code name:(NSString *)name englishName:(nullable NSString *)englishName {
    AITranslateLanguageOption *opt = [[AITranslateLanguageOption alloc] init];
    opt.code = code ?: @"";
    opt.name = name ?: code ?: @"";
    opt.englishName = englishName;
    return opt;
}
@end

@implementation AITranslateLiveRoomInfo
@end

@implementation AITranslateCapabilityCheckResult
@end

@interface AITranslateService ()
@property (nonatomic, strong) NSHashTable<id<AITranslateTTSReadyListener>> *ttsListeners;
@property (nonatomic, strong, nullable) id<NSObject> ttsObserver;
@property (nonatomic, copy, nullable) NSArray<AITranslateLanguageOption *> *cachedLanguages;
@property (nonatomic, assign) BOOL registeredNativeTTSDelegate;
@end

@implementation AITranslateService

+ (instancetype)sharedInstance {
    static AITranslateService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AITranslateService alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _ttsListeners = [NSHashTable weakObjectsHashTable];
        [self registerTTSCallbacks];
    }
    return self;
}

- (void)dealloc {
    if (_ttsObserver) {
        [[NSNotificationCenter defaultCenter] removeObserver:_ttsObserver];
    }
}

#pragma mark - Persisted Language Preferences

- (NSString *)stringForKey:(NSString *)key fallback:(NSString *)fallback {
    NSString *val = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    return val.length > 0 ? val : fallback;
}

- (void)setString:(NSString *)value forKey:(NSString *)key {
    if (value.length > 0) {
        [[NSUserDefaults standardUserDefaults] setObject:value forKey:key];
    }
}

- (NSString *)textSourceLang { return [self stringForKey:@"ait_text_src" fallback:@"zh"]; }
- (void)setTextSourceLang:(NSString *)textSourceLang { [self setString:textSourceLang forKey:@"ait_text_src"]; }

- (NSString *)textTargetLang { return [self stringForKey:@"ait_text_dst" fallback:@"en"]; }
- (void)setTextTargetLang:(NSString *)textTargetLang { [self setString:textTargetLang forKey:@"ait_text_dst"]; }

- (NSString *)f2fLeftLang { return [self stringForKey:@"ait_f2f_left" fallback:@"en"]; }
- (void)setF2fLeftLang:(NSString *)f2fLeftLang { [self setString:f2fLeftLang forKey:@"ait_f2f_left"]; }

- (NSString *)f2fRightLang { return [self stringForKey:@"ait_f2f_right" fallback:@"zh"]; }
- (void)setF2fRightLang:(NSString *)f2fRightLang { [self setString:f2fRightLang forKey:@"ait_f2f_right"]; }

- (NSString *)simSourceLang { return [self stringForKey:@"ait_sim_src" fallback:@"en"]; }
- (void)setSimSourceLang:(NSString *)simSourceLang { [self setString:simSourceLang forKey:@"ait_sim_src"]; }

- (NSString *)simTargetLang { return [self stringForKey:@"ait_sim_dst" fallback:@"zh"]; }
- (void)setSimTargetLang:(NSString *)simTargetLang { [self setString:simTargetLang forKey:@"ait_sim_dst"]; }

- (NSString *)callFriendLang { return [self stringForKey:@"ait_call_friend" fallback:@"en"]; }
- (void)setCallFriendLang:(NSString *)callFriendLang { [self setString:callFriendLang forKey:@"ait_call_friend"]; }

- (NSString *)callMyLang { return [self stringForKey:@"ait_call_my" fallback:@"zh"]; }
- (void)setCallMyLang:(NSString *)callMyLang { [self setString:callMyLang forKey:@"ait_call_my"]; }

#pragma mark - Languages

- (NSArray<AITranslateLanguageOption *> *)fallbackLanguages {
    static NSArray<AITranslateLanguageOption *> *list = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        list = @[
            [AITranslateLanguageOption optionWithCode:@"zh" name:@"中文" englishName:@"Chinese"],
            [AITranslateLanguageOption optionWithCode:@"en" name:@"英语" englishName:@"English"],
            [AITranslateLanguageOption optionWithCode:@"ja" name:@"日语" englishName:@"Japanese"],
            [AITranslateLanguageOption optionWithCode:@"ko" name:@"韩语" englishName:@"Korean"],
            [AITranslateLanguageOption optionWithCode:@"fr" name:@"法语" englishName:@"French"],
            [AITranslateLanguageOption optionWithCode:@"de" name:@"德语" englishName:@"German"],
            [AITranslateLanguageOption optionWithCode:@"es" name:@"西班牙语" englishName:@"Spanish"],
            [AITranslateLanguageOption optionWithCode:@"ru" name:@"俄语" englishName:@"Russian"],
            [AITranslateLanguageOption optionWithCode:@"it" name:@"意大利语" englishName:@"Italian"],
            [AITranslateLanguageOption optionWithCode:@"pt" name:@"葡萄牙语" englishName:@"Portuguese"],
            [AITranslateLanguageOption optionWithCode:@"th" name:@"泰语" englishName:@"Thai"],
            [AITranslateLanguageOption optionWithCode:@"vi" name:@"越南语" englishName:@"Vietnamese"],
            [AITranslateLanguageOption optionWithCode:@"ar" name:@"阿拉伯语" englishName:@"Arabic"],
            [AITranslateLanguageOption optionWithCode:@"hi" name:@"印地语" englishName:@"Hindi"],
        ];
    });
    return list;
}

- (NSString *)languageNameForCode:(nullable NSString *)code {
    if (code.length == 0) {
        return @"自动检测";
    }
    NSArray<AITranslateLanguageOption *> *pool = self.cachedLanguages.count > 0 ? self.cachedLanguages : [self fallbackLanguages];
    for (AITranslateLanguageOption *opt in pool) {
        if ([opt.code isEqualToString:code]) {
            return opt.name;
        }
    }
    for (AITranslateLanguageOption *opt in [self fallbackLanguages]) {
        if ([opt.code isEqualToString:code]) {
            return opt.name;
        }
    }
    return code;
}

- (void)fetchTranslationLanguagesWithCompletion:(void (^)(NSArray<AITranslateLanguageOption *> *languages))completion {
    if (self.cachedLanguages.count > 0) {
        ait_main(^{
            if (completion) completion(self.cachedLanguages);
        });
        return;
    }

    // Dynamically invoke ThingAudioConfigurationManager getTranslationLanguagesForScene:success:failure:
    // so this demo layer compiles seamlessly alongside the modular SDK branch.
    Class configMgrClass = NSClassFromString(@"ThingAudioConfigurationManager");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    SEL fetchSel = NSSelectorFromString(@"getTranslationLanguagesForScene:success:failure:");
    if (configMgrClass && [configMgrClass respondsToSelector:sharedSel]) {
        id manager = ((id (*)(id, SEL))objc_msgSend)(configMgrClass, sharedSel);
        if (manager && [manager respondsToSelector:fetchSel]) {
            __weak typeof(self) weakSelf = self;
            void (^successBlock)(id) = ^(id result) {
                NSMutableArray<AITranslateLanguageOption *> *parsed = [NSMutableArray array];
                NSArray *items = [result isKindOfClass:[NSArray class]] ? result : nil;
                for (id item in items) {
                    NSString *code = nil;
                    NSString *name = nil;
                    NSString *enName = nil;
                    if ([item respondsToSelector:@selector(valueForKey:)]) {
                        @try {
                            code = [item valueForKey:@"code"];
                            name = [item valueForKey:@"name"] ?: [item valueForKey:@"selfDescribing"];
                            enName = [item valueForKey:@"selfDescribing"];
                        } @catch (NSException *exception) {
                            (void)exception;
                        }
                    }
                    if ([code isKindOfClass:[NSString class]] && code.length > 0) {
                        NSString *finalName = ([name isKindOfClass:[NSString class]] && name.length > 0) ? name : [weakSelf languageNameForCode:code];
                        [parsed addObject:[AITranslateLanguageOption optionWithCode:code name:finalName englishName:[enName isKindOfClass:[NSString class]] ? enName : nil]];
                    }
                }
                if (parsed.count > 0) {
                    weakSelf.cachedLanguages = [parsed copy];
                }
                NSArray<AITranslateLanguageOption *> *output = parsed.count > 0 ? [parsed copy] : [weakSelf fallbackLanguages];
                ait_main(^{
                    if (completion) completion(output);
                });
            };
            void (^failureBlock)(NSError *) = ^(NSError *error) {
                (void)error;
                NSArray<AITranslateLanguageOption *> *fallback = [weakSelf fallbackLanguages];
                ait_main(^{
                    if (completion) completion(fallback);
                });
            };
            ((void (*)(id, SEL, NSInteger, id, id))objc_msgSend)(manager, fetchSel, 3 /* ThingAudioSceneSimultaneous */, successBlock, failureBlock);
            return;
        }
    }

    NSArray<AITranslateLanguageOption *> *fallback = [self fallbackLanguages];
    ait_main(^{
        if (completion) completion(fallback);
    });
}

#pragma mark - Text Translation & TTS

- (void)startTextTranslate:(NSString *)text
                      from:(NSString *)sourceLang
                        to:(NSString *)targetLang
                   success:(void (^)(ThingTextTranslateResultParams *result))success
                   failure:(void (^)(NSError *error))failure {
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        NSError *err = [NSError errorWithDomain:@"AITranslateService" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"请输入待翻译文本"}];
        ait_main(^{ if (failure) failure(err); });
        return;
    }

    ThingTextTranslateRequestParams *params = [[ThingTextTranslateRequestParams alloc] init];
    params.q = trimmed;
    params.from = sourceLang.length > 0 ? sourceLang : @"auto";
    params.to = targetLang.length > 0 ? targetLang : @"en";

    [[ThingAudioDetectManagerNative sharedInstance] startTranslate:params success:^(ThingTextTranslateResultParams *result) {
        ait_main(^{
            if (success) success(result);
        });
    } failure:^(NSError *error) {
        ait_main(^{
            if (failure) failure(error);
        });
    }];
}

- (void)registerTTSCallbacks {
    // 1) Bridge existing notification emitted by ThingAudioRecordTranslateManager.
    __weak typeof(self) weakSelf = self;
    self.ttsObserver = [[NSNotificationCenter defaultCenter] addObserverForName:kTTSCompleteNotificationName
                                                                         object:nil
                                                                          queue:[NSOperationQueue mainQueue]
                                                                     usingBlock:^(NSNotification * _Nonnull note) {
        if (!weakSelf || weakSelf.registeredNativeTTSDelegate) {
            return;
        }
        NSDictionary *info = note.userInfo ?: @{};
        AITranslateTTSReadyEvent *event = [[AITranslateTTSReadyEvent alloc] init];
        id taskIdVal = info[@"taskId"];
        id fileIdVal = info[@"fileId"];
        id ttsPathVal = info[@"ttsPath"];
        id errorVal = info[@"error"];
        event.taskId = [taskIdVal isKindOfClass:[NSString class]] ? taskIdVal : ([taskIdVal respondsToSelector:@selector(stringValue)] ? [taskIdVal stringValue] : nil);
        event.fileId = [fileIdVal isKindOfClass:[NSString class]] ? fileIdVal : ([fileIdVal respondsToSelector:@selector(stringValue)] ? [fileIdVal stringValue] : nil);
        event.ttsPath = [ttsPathVal isKindOfClass:[NSString class]] ? ttsPathVal : nil;
        event.error = [errorVal isKindOfClass:[NSError class]] ? errorVal : nil;
        [weakSelf dispatchTTSEvent:event];
    }];

    // 2) Also attach to ThingAudioTranslationManager TTS delegate when available.
    Class transMgrClass = NSClassFromString(@"ThingAudioTranslationManager");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    SEL addListenerSel = NSSelectorFromString(@"addTTSListener:");
    if (transMgrClass && [transMgrClass respondsToSelector:sharedSel]) {
        id manager = ((id (*)(id, SEL))objc_msgSend)(transMgrClass, sharedSel);
        if (manager && [manager respondsToSelector:addListenerSel]) {
            ((void (*)(id, SEL, id))objc_msgSend)(manager, addListenerSel, self);
            self.registeredNativeTTSDelegate = YES;
        }
    }
}

// Handles ThingAudioTranslationTTSDelegate callback dynamically when wired by SDK.
- (void)audioTranslationTTSDidComplete:(id)info {
    if (!info) {
        return;
    }
    AITranslateTTSReadyEvent *event = [[AITranslateTTSReadyEvent alloc] init];
    @try {
        id taskIdVal = [info valueForKey:@"taskId"];
        id fileIdVal = [info valueForKey:@"fileId"];
        id ttsPathVal = [info valueForKey:@"ttsPath"];
        id errorVal = [info valueForKey:@"error"];
        event.taskId = [taskIdVal isKindOfClass:[NSString class]] ? taskIdVal : nil;
        event.fileId = [fileIdVal isKindOfClass:[NSString class]] ? fileIdVal : ([fileIdVal respondsToSelector:@selector(stringValue)] ? [fileIdVal stringValue] : nil);
        event.ttsPath = [ttsPathVal isKindOfClass:[NSString class]] ? ttsPathVal : nil;
        event.error = [errorVal isKindOfClass:[NSError class]] ? errorVal : nil;
    } @catch (NSException *exception) {
        (void)exception;
    }
    [self dispatchTTSEvent:event];
}

- (void)dispatchTTSEvent:(AITranslateTTSReadyEvent *)event {
    ait_main(^{
        NSArray<id<AITranslateTTSReadyListener>> *snapshot = self.ttsListeners.allObjects;
        for (id<AITranslateTTSReadyListener> listener in snapshot) {
            [listener translateTTSDidComplete:event];
        }
    });
}

- (void)addTTSListener:(id<AITranslateTTSReadyListener>)listener {
    if (!listener) return;
    [self.ttsListeners addObject:listener];
}

- (void)removeTTSListener:(id<AITranslateTTSReadyListener>)listener {
    if (!listener) return;
    [self.ttsListeners removeObject:listener];
}

#pragma mark - Translation History

- (void)fetchHistoryWithRecordType:(int)recordType
                        lastFileId:(long long)lastFileId
                          pageSize:(int)pageSize
                           success:(void (^)(NSArray<ThingAudioRecordTranslateFile *> *list))success
                           failure:(void (^)(NSError *error))failure {
    ThingAudioRecordTranslateFilesParams *params = [[ThingAudioRecordTranslateFilesParams alloc] init];
    params.recordType = recordType;
    params.orderBy = 1; // recordTime
    params.asc = 0;     // descending
    params.lastFileId = lastFileId;
    params.pageSize = pageSize;
    [[ThingAudioDetectManagerNative sharedInstance] getTranslateFileList:params success:^(NSArray<ThingAudioRecordTranslateFile *> *list) {
        ait_main(^{
            if (success) success(list ?: @[]);
        });
    } failure:^(NSError *error) {
        ait_main(^{
            if (failure) failure(error);
        });
    }];
}

- (void)fetchHistoryDetailWithFileId:(long long)fileId
                   amplitudeMaxCount:(int)amplitudeMaxCount
                             success:(void (^)(ThingAudioRecordTranslateFile *file))success
                             failure:(void (^)(NSError *error))failure {
    ThingAudioRecordTranslateDetailFileParams *params = [[ThingAudioRecordTranslateDetailFileParams alloc] init];
    params.fileId = fileId;
    params.amplitudeMaxCount = amplitudeMaxCount;
    [[ThingAudioDetectManagerNative sharedInstance] getTranslateFileDetail:params success:^(ThingAudioRecordTranslateFile *file) {
        ait_main(^{
            if (success) success(file);
        });
    } failure:^(NSError *error) {
        ait_main(^{
            if (failure) failure(error);
        });
    }];
}

- (void)fetchRealTimeSentencesWithRecordId:(NSString *)recordId
                                   success:(void (^)(NSArray<ThingAudioRecordAsrResult *> *list))success
                                   failure:(void (^)(NSError *error))failure {
    ThingAudioRecordAsrsParams *params = [[ThingAudioRecordAsrsParams alloc] init];
    params.recordId = recordId;
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferRealTimeResult:params success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
        ait_main(^{
            if (success) success(list ?: @[]);
        });
    } failure:^(NSError *error) {
        ait_main(^{
            if (failure) failure(error);
        });
    }];
}

- (void)batchDeleteHistoryWithFileIds:(NSArray<NSNumber *> *)fileIds
                              success:(void (^)(void))success
                              failure:(void (^)(NSError *error))failure {
    if (fileIds.count == 0) {
        ait_main(^{ if (success) success(); });
        return;
    }
    ThingAudioRecordTranslateFilesRemoveParams *params = [[ThingAudioRecordTranslateFilesRemoveParams alloc] init];
    params.fileIds = fileIds;
    [[ThingAudioDetectManagerNative sharedInstance] batchRemoveTranslationFiles:params success:^{
        ait_main(^{ if (success) success(); });
    } failure:^(NSError *error) {
        ait_main(^{ if (failure) failure(error); });
    }];
}

- (void)sendTranslationToNoteWithFileId:(long long)translateFileId
                                success:(void (^)(ThingAudioRecordTranslateFileMoveToNoteResult *result))success
                                failure:(void (^)(NSError *error))failure {
    ThingAudioRecordTranslateFileMoveToNoteParams *params = [[ThingAudioRecordTranslateFileMoveToNoteParams alloc] init];
    params.translateFileId = translateFileId;
    params.amplitudeMaxCount = @(100);
    [[ThingAudioDetectManagerNative sharedInstance] sendToNote:params success:^(ThingAudioRecordTranslateFileMoveToNoteResult *result) {
        ait_main(^{ if (success) success(result); });
    } failure:^(NSError *error) {
        ait_main(^{ if (failure) failure(error); });
    }];
}

#pragma mark - Live Share Room

- (void)createLiveRoomWithRecordId:(NSString *)recordId
                        maxViewers:(NSInteger)maxViewers
                       expireHours:(NSInteger)expireHours
                           success:(void (^)(AITranslateLiveRoomInfo *room))success
                           failure:(void (^)(NSError *error))failure {
    Class transMgrClass = NSClassFromString(@"ThingAudioTranslationManager");
    Class reqClass = NSClassFromString(@"ThingAudioLiveRoomCreateRequest");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    SEL createSel = NSSelectorFromString(@"createLiveRoomWithRequest:success:failure:");

    if (transMgrClass && [transMgrClass respondsToSelector:sharedSel]) {
        id manager = ((id (*)(id, SEL))objc_msgSend)(transMgrClass, sharedSel);
        if (manager && [manager respondsToSelector:createSel]) {
            id request = reqClass ? [[reqClass alloc] init] : nil;
            if (request) {
                @try {
                    [request setValue:recordId ?: @"" forKey:@"recordId"];
                    [request setValue:@{@"maxViewers": @(maxViewers), @"expireHours": @(expireHours)} forKey:@"extraParams"];
                } @catch (NSException *exception) {
                    (void)exception;
                }
            }
            void (^successBlock)(id) = ^(id result) {
                AITranslateLiveRoomInfo *room = [[AITranslateLiveRoomInfo alloc] init];
                room.maxViewers = maxViewers;
                room.viewerCount = 0;
                room.expireTime = (long long)([[NSDate date] timeIntervalSince1970] + expireHours * 3600);
                @try {
                    id roomIdVal = [result valueForKey:@"roomId"];
                    id shareUrlVal = [result valueForKey:@"shareUrl"];
                    id viewerCountVal = [result valueForKey:@"viewerCount"];
                    id expireTimeVal = [result valueForKey:@"expireTime"];
                    if ([roomIdVal isKindOfClass:[NSString class]]) room.roomId = roomIdVal;
                    if ([shareUrlVal isKindOfClass:[NSString class]]) room.shareUrl = shareUrlVal;
                    if ([viewerCountVal respondsToSelector:@selector(integerValue)]) room.viewerCount = [viewerCountVal integerValue];
                    if ([expireTimeVal respondsToSelector:@selector(longLongValue)] && [expireTimeVal longLongValue] > 0) room.expireTime = [expireTimeVal longLongValue];
                } @catch (NSException *exception) {
                    (void)exception;
                }
                ait_main(^{
                    if (room.shareUrl.length > 0 && room.roomId.length > 0) {
                        if (success) success(room);
                    } else {
                        NSError *err = [NSError errorWithDomain:@"AITranslateService" code:1009 userInfo:@{NSLocalizedDescriptionKey: @"创建直播间返回数据无效"}];
                        if (failure) failure(err);
                    }
                });
            };
            void (^failureBlock)(NSError *) = ^(NSError *error) {
                ait_main(^{
                    if (failure) failure(error);
                });
            };
            ((void (*)(id, SEL, id, id, id))objc_msgSend)(manager, createSel, request ?: @{}, successBlock, failureBlock);
            return;
        }
    }

    NSError *err = [NSError errorWithDomain:@"AITranslateService"
                                       code:1012
                                   userInfo:@{NSLocalizedDescriptionKey: @"当前环境未加载直播分享服务（ThingAudioTranslationManager）"}];
    ait_main(^{
        if (failure) failure(err);
    });
}

- (void)closeLiveRoomWithRoomId:(NSString *)roomId
                        success:(nullable void (^)(void))success
                        failure:(nullable void (^)(NSError *error))failure {
    if (roomId.length == 0) {
        ait_main(^{ if (success) success(); });
        return;
    }
    Class transMgrClass = NSClassFromString(@"ThingAudioTranslationManager");
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    SEL closeSel = NSSelectorFromString(@"closeLiveRoomWithRoomId:success:failure:");
    if (transMgrClass && [transMgrClass respondsToSelector:sharedSel]) {
        id manager = ((id (*)(id, SEL))objc_msgSend)(transMgrClass, sharedSel);
        if (manager && [manager respondsToSelector:closeSel]) {
            void (^successBlock)(BOOL) = ^(BOOL closed) {
                (void)closed;
                ait_main(^{ if (success) success(); });
            };
            void (^failureBlock)(NSError *) = ^(NSError *error) {
                ait_main(^{ if (failure) failure(error); });
            };
            ((void (*)(id, SEL, id, id, id))objc_msgSend)(manager, closeSel, roomId, successBlock, failureBlock);
            return;
        }
    }
    ait_main(^{ if (success) success(); });
}

#pragma mark - Devices & Capabilities

- (void)fetchDevicesWithCompletion:(void (^)(NSArray<ThingSmartDeviceModel *> *devices))completion {
    [[DeviceService sharedInstance] getDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
        ait_main(^{
            if (completion) completion(deviceList ?: @[]);
        });
    } failure:^(NSError *error) {
        (void)error;
        ait_main(^{
            if (completion) completion(@[]);
        });
    }];
}

- (void)requestMicrophonePermissionWithCompletion:(void (^)(BOOL granted))completion {
    [NativeAudioService requestMicrophonePermissionWithCompletion:^(BOOL granted) {
        ait_main(^{
            if (completion) completion(granted);
        });
    }];
}

- (void)checkCallTranslationCapabilityForDevice:(nullable ThingSmartDeviceModel *)device
                                     completion:(void (^)(AITranslateCapabilityCheckResult *result))completion {
    AITranslateCapabilityCheckResult *res = [[AITranslateCapabilityCheckResult alloc] init];
    AVAudioSessionRecordPermission micPerm = [AVAudioSession sharedInstance].recordPermission;
    res.micGranted = (micPerm == AVAudioSessionRecordPermissionGranted);
    res.btPermissionGranted = YES;
    if (@available(iOS 13.1, *)) {
        CBManagerAuthorization btAuth = [CBCentralManager authorization];
        res.btPermissionGranted = (btAuth == CBManagerAuthorizationAllowedAlways);
    }
    res.aiAgreementAccepted = YES;
    res.deviceOnline = device ? device.isOnline : NO;

    dispatch_group_t group = dispatch_group_create();

    // Check earphone BT connected status via ThingAudioDetectManagerNative.
    if (device.devId.length > 0) {
        dispatch_group_enter(group);
        [[ThingAudioDetectManagerNative sharedInstance] getEarPhoneBTConnectedStatus:device.devId success:^(BOOL connected) {
            res.earphoneBTConnected = connected;
            dispatch_group_leave(group);
        } failure:^(NSError *error) {
            (void)error;
            res.earphoneBTConnected = NO;
            dispatch_group_leave(group);
        }];
    }

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        NSMutableArray<NSString *> *issues = [NSMutableArray array];
        if (!res.micGranted) [issues addObject:@"未授权麦克风"];
        if (!res.btPermissionGranted) [issues addObject:@"未授权蓝牙"];
        if (!device) {
            [issues addObject:@"未选择耳机设备"];
        } else {
            if (!res.deviceOnline) [issues addObject:@"设备离线"];
            if (!res.earphoneBTConnected) [issues addObject:@"耳机经典蓝牙未连接"];
        }
        if (!res.aiAgreementAccepted) [issues addObject:@"未同意 AI 数据协议"];
        res.summaryMessage = issues.count == 0 ? @"设备与权限就绪，可开始通话翻译" : [issues componentsJoinedByString:@" · "];
        if (completion) completion(res);
    });
}

@end

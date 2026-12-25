//
//  AITranslateService.h
//  AIVoiceDemo
//
//  Unified service bridge for AI Translate views. Wraps ThingAudioDetectManagerNative
//  and dynamically connects to modular Native SDK managers (Configuration, Translation,
//  Authorization) with safe fallbacks so all flows work reliably.
//

#import <Foundation/Foundation.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Text translation TTS readiness event payload.
@interface AITranslateTTSReadyEvent : NSObject
@property (nonatomic, copy, nullable) NSString *taskId;
@property (nonatomic, copy, nullable) NSString *fileId;
@property (nonatomic, copy, nullable) NSString *ttsPath;
@property (nonatomic, strong, nullable) NSError *error;
@end

@protocol AITranslateTTSReadyListener <NSObject>
- (void)translateTTSDidComplete:(AITranslateTTSReadyEvent *)event;
@end

/// Language option item for pickers.
@interface AITranslateLanguageOption : NSObject
@property (nonatomic, copy) NSString *code;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy, nullable) NSString *englishName;
+ (instancetype)optionWithCode:(NSString *)code name:(NSString *)name englishName:(nullable NSString *)englishName;
@end

/// Live share room info model for Simultaneous Interpretation.
@interface AITranslateLiveRoomInfo : NSObject
@property (nonatomic, copy) NSString *roomId;
@property (nonatomic, copy) NSString *shareUrl;
@property (nonatomic, assign) NSInteger maxViewers;
@property (nonatomic, assign) NSInteger viewerCount;
@property (nonatomic, assign) long long expireTime;
@end

/// Pre-flight capability / permission status for Call Translation and Recording.
@interface AITranslateCapabilityCheckResult : NSObject
@property (nonatomic, assign) BOOL micGranted;
@property (nonatomic, assign) BOOL btPermissionGranted;
@property (nonatomic, assign) BOOL aiAgreementAccepted;
@property (nonatomic, assign) BOOL deviceOnline;
@property (nonatomic, assign) BOOL earphoneBTConnected;
@property (nonatomic, copy, nullable) NSString *summaryMessage;
@end

/// RecordType enum value used by AITranslate mini-app for text translation history items.
FOUNDATION_EXPORT NSUInteger const AITranslateRecordTypeText;
/// Pseudo device ID used when recording directly from phone microphone.
FOUNDATION_EXPORT NSString * const AITranslatePhoneDeviceId;

@interface AITranslateService : NSObject

+ (instancetype)sharedInstance;

#pragma mark - Languages
- (NSArray<AITranslateLanguageOption *> *)fallbackLanguages;
- (NSString *)languageNameForCode:(nullable NSString *)code;
- (void)fetchTranslationLanguagesWithCompletion:(void (^)(NSArray<AITranslateLanguageOption *> *languages))completion;

#pragma mark - Persisted Preferences
@property (nonatomic, copy) NSString *textSourceLang;
@property (nonatomic, copy) NSString *textTargetLang;
@property (nonatomic, copy) NSString *f2fLeftLang;
@property (nonatomic, copy) NSString *f2fRightLang;
@property (nonatomic, copy) NSString *simSourceLang;
@property (nonatomic, copy) NSString *simTargetLang;
@property (nonatomic, copy) NSString *callFriendLang;
@property (nonatomic, copy) NSString *callMyLang;

#pragma mark - Text Translation & TTS Listener
- (void)startTextTranslate:(NSString *)text
                      from:(NSString *)sourceLang
                        to:(NSString *)targetLang
                   success:(void (^)(ThingTextTranslateResultParams *result))success
                   failure:(void (^)(NSError *error))failure;
- (void)addTTSListener:(id<AITranslateTTSReadyListener>)listener;
- (void)removeTTSListener:(id<AITranslateTTSReadyListener>)listener;

#pragma mark - Translation History
- (void)fetchHistoryWithRecordType:(int)recordType
                        lastFileId:(long long)lastFileId
                          pageSize:(int)pageSize
                           success:(void (^)(NSArray<ThingAudioRecordTranslateFile *> *list))success
                           failure:(void (^)(NSError *error))failure;
- (void)fetchHistoryDetailWithFileId:(long long)fileId
                   amplitudeMaxCount:(int)amplitudeMaxCount
                             success:(void (^)(ThingAudioRecordTranslateFile *file))success
                             failure:(void (^)(NSError *error))failure;
- (void)fetchRealTimeSentencesWithRecordId:(NSString *)recordId
                                   success:(void (^)(NSArray<ThingAudioRecordAsrResult *> *list))success
                                   failure:(void (^)(NSError *error))failure;
- (void)batchDeleteHistoryWithFileIds:(NSArray<NSNumber *> *)fileIds
                              success:(void (^)(void))success
                              failure:(void (^)(NSError *error))failure;
- (void)sendTranslationToNoteWithFileId:(long long)translateFileId
                                success:(void (^)(ThingAudioRecordTranslateFileMoveToNoteResult *result))success
                                failure:(void (^)(NSError *error))failure;

#pragma mark - Live Share Room (Simultaneous)
- (void)createLiveRoomWithRecordId:(NSString *)recordId
                        maxViewers:(NSInteger)maxViewers
                       expireHours:(NSInteger)expireHours
                           success:(void (^)(AITranslateLiveRoomInfo *room))success
                           failure:(void (^)(NSError *error))failure;
- (void)closeLiveRoomWithRoomId:(NSString *)roomId
                        success:(nullable void (^)(void))success
                        failure:(nullable void (^)(NSError *error))failure;

#pragma mark - Capabilities & Devices
- (void)fetchDevicesWithCompletion:(void (^)(NSArray<ThingSmartDeviceModel *> *devices))completion;
- (void)checkCallTranslationCapabilityForDevice:(nullable ThingSmartDeviceModel *)device
                                     completion:(void (^)(AITranslateCapabilityCheckResult *result))completion;
- (void)requestMicrophonePermissionWithCompletion:(void (^)(BOOL granted))completion;

@end

NS_ASSUME_NONNULL_END

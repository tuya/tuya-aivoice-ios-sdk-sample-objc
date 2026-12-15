#import "EmotionAIStreamService.h"
#import <ThingSmartStreamBizKit/ThingSmartStreamBizKit.h>
#import <math.h>

static NSString * const EmotionAIStreamErrorDomain = @"EmotionAIStreamService";

static float EmotionComputePCMLevel(NSData *voiceData) {
    if (voiceData.length < sizeof(int16_t)) return 0.0f;
    const int16_t *samples = voiceData.bytes;
    NSUInteger count = voiceData.length / sizeof(int16_t);
    double sum = 0.0;
    for (NSUInteger index = 0; index < count; index++) {
        double sample = samples[index] / 32768.0;
        sum += sample * sample;
    }
    return (float)MIN(1.0, sqrt(sum / (double)count) * 4.0);
}

@interface EmotionAIStreamService () <ThingStreamRecorderDelegate, ThingStreamPlayerDelegate>
@property (nonatomic, copy) NSString *solutionCode;
@property (nonatomic, copy, nullable) NSString *miniProgramId;
@property (nonatomic, assign) long long homeId;
@property (nonatomic, copy) NSString *deviceId;
@property (nonatomic, assign) BOOL useDeviceIdentity;
@property (atomic, strong, nullable) ThingSmartStreamClient *client;
@property (atomic, copy, nullable) NSString *sessionId;
@property (atomic, copy, nullable) NSString *activeEventId;
@property (atomic, assign, getter=isReady) BOOL ready;
@property (atomic, assign) BOOL asrConfigured;
@property (atomic, assign) BOOL starting;
@property (atomic, assign) BOOL sending;
@property (atomic, strong, nullable) ThingStreamRecorder *recorder;
@property (atomic, copy, nullable) NSString *audioEventId;
@property (atomic, assign, getter=isRecording) BOOL recording;
@property (atomic, assign) BOOL stoppingAudio;
@property (atomic, assign) NSTimeInterval recordingStartedAt;
@property (atomic, assign) NSTimeInterval recordingDuration;
@property (atomic, assign) float recordingLevel;
@property (nonatomic, strong) NSMutableData *recordingPCM;
@property (nonatomic, strong, nullable) ThingStreamPlayer *ttsPlayer;
@property (nonatomic, strong) NSMutableArray<void (^)(NSError * _Nullable)> *pendingStartCompletions;
@property (atomic, assign) BOOL liveCall;
@property (atomic, assign) BOOL liveCallStarting;
@property (atomic, assign) BOOL liveCallStopping;
@property (atomic, assign) BOOL liveCallStopRequested;
@property (atomic, copy, nullable) NSString *liveEventId;
@property (nonatomic, strong) NSMutableArray<void (^)(NSError * _Nullable)> *pendingLiveCallCompletions;
@end

@implementation EmotionAIStreamService

- (instancetype)initWithSolutionCode:(NSString *)solutionCode
                        miniProgramId:(nullable NSString *)miniProgramId
                              homeId:(long long)homeId
                           deviceId:(nullable NSString *)deviceId
                   useDeviceIdentity:(BOOL)useDeviceIdentity {
    self = [super init];
    if (self) {
        _solutionCode = [solutionCode copy];
        _miniProgramId = [miniProgramId copy];
        _homeId = homeId;
        _deviceId = [deviceId copy];
        _useDeviceIdentity = useDeviceIdentity;
        _ttsEnabled = YES;
        _recordingPCM = [NSMutableData data];
        _pendingStartCompletions = [NSMutableArray array];
        _pendingLiveCallCompletions = [NSMutableArray array];
    }
    return self;
}

- (void)finishStartCompletionsWithError:(nullable NSError *)error {
    NSArray<void (^)(NSError * _Nullable)> *callbacks = nil;
    @synchronized (self.pendingStartCompletions) {
        callbacks = [self.pendingStartCompletions copy];
        [self.pendingStartCompletions removeAllObjects];
    }
    for (void (^cb)(NSError * _Nullable) in callbacks) {
        cb(error);
    }
}

- (void)finishLiveCallCompletionsWithError:(nullable NSError *)error {
    NSArray<void (^)(NSError * _Nullable)> *callbacks = nil;
    @synchronized (self.pendingLiveCallCompletions) {
        callbacks = [self.pendingLiveCallCompletions copy];
        [self.pendingLiveCallCompletions removeAllObjects];
    }
    for (void (^cb)(NSError * _Nullable) in callbacks) {
        cb(error);
    }
}

- (void)notifyState:(NSString *)state error:(nullable NSError *)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.stateHandler) self.stateHandler(state, error);
    });
}

- (NSError *)errorWithCode:(NSInteger)code message:(NSString *)message {
    return [NSError errorWithDomain:EmotionAIStreamErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

- (void)startWithNeedASR:(BOOL)needASR completion:(void (^)(NSError * _Nullable))completion {
    if (self.ready && (!needASR || self.asrConfigured)) {
        if (completion) completion(nil);
        return;
    }
    if (self.ready && needASR && !self.asrConfigured) {
        self.ready = NO;
    }
    if (completion) {
        @synchronized (self.pendingStartCompletions) {
            [self.pendingStartCompletions addObject:[completion copy]];
        }
    }
    if (self.starting) {
        return;
    }
    if (self.solutionCode.length == 0) {
        NSError *error = [self errorWithCode:1 message:@"未配置 Agent ID"];
        [self finishStartCompletionsWithError:error];
        [self notifyState:@"配置缺失" error:error];
        return;
    }
    if (self.useDeviceIdentity && self.deviceId.length == 0) {
        NSError *error = [self errorWithCode:2 message:@"设备身份模式缺少 devId"];
        [self finishStartCompletionsWithError:error];
        [self notifyState:@"设备身份不可用" error:error];
        return;
    }
    if (!self.client) {
        if (self.useDeviceIdentity) {
            self.client = [ThingSmartStreamClient clientForAgentDevice:self.deviceId];
        } else {
            self.client = [ThingSmartStreamClient clientForApp];
        }
    }
    if (!self.client) {
        NSError *error = [self errorWithCode:3 message:@"无法创建 AI Stream 通道"];
        [self finishStartCompletionsWithError:error];
        return;
    }
    [self.client addDelegate:self];
    self.starting = YES;
    [self notifyState:@"连接中" error:nil];
    __weak typeof(self) weakSelf = self;
    void (^createSession)(void) = ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        ThingStreamQueryAgentTokenParams *params = [ThingStreamQueryAgentTokenParams new];
        params.solutionCode = self.solutionCode;
        params.ownerId = [NSString stringWithFormat:@"%lld", self.homeId];
        params.api = @"m.life.ai.token.get";
        params.apiVerion = @"1.0";
        NSMutableDictionary *extParams = [@{
            @"miniProgramId": self.miniProgramId ?: @"",
            @"needTts": @(self.ttsEnabled),
        } mutableCopy];
        if (needASR) {
            extParams[@"needAsr"] = @YES;
        }
        if (self.useDeviceIdentity && self.deviceId.length > 0) {
            extParams[@"deviceId"] = self.deviceId;
        }
        params.extParams = extParams;
        [self notifyState:@"获取 Agent Token" error:nil];
        [self.client createSessionWithQueryParams:params
                                reuseDataChannel:NO
                                   cacheBasePath:[NSHomeDirectory() stringByAppendingString:@"/Documents/"]
                                         userData:@""
                                       completion:^(ThingStreamSessionInfo *result, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) self = weakSelf;
                if (!self) return;
                self.starting = NO;
                if (!result || error) {
                    NSError *finalError = error ?: [self errorWithCode:4 message:@"AI Stream Session 创建失败"];
                    [self finishStartCompletionsWithError:finalError];
                    [self notifyState:@"Session 创建失败" error:finalError];
                    return;
                }
                self.sessionId = result.sessionID;
                self.asrConfigured = needASR;
                self.ready = YES;
                [self finishStartCompletionsWithError:nil];
                [self notifyState:@"已连接" error:nil];
            });
        }];
    };
    if (self.client.isConnected) {
        createSession();
    } else {
        [self.client connect:^(__unused NSString *connectionId) {
            createSession();
        }];
    }
}

- (void)startWithCompletion:(void (^)(NSError * _Nullable))completion {
    [self startWithNeedASR:NO completion:completion];
}

- (void)startLiveCallWithCompletion:(void (^)(NSError * _Nullable))completion {
    if (self.liveCall) {
        if (completion) completion(nil);
        return;
    }
    if (completion) {
        @synchronized (self.pendingLiveCallCompletions) {
            [self.pendingLiveCallCompletions addObject:[completion copy]];
        }
    }
    if (self.liveCallStarting) {
        return;
    }
    self.liveCallStarting = YES;
    __weak typeof(self) weakSelf = self;
    [self startWithNeedASR:YES completion:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (self.liveCallStopRequested) {
            [self cancelLiveCall];
            return;
        }
        if (error) {
            self.liveCallStarting = NO;
            [self finishLiveCallCompletionsWithError:error];
            return;
        }
        NSString *userData = @"{\"chatAttributes\":{\"asr.enableVad\":true,\"processing.interrupt\":true}}";
        [self.client sendEventStart:self.sessionId
                           userData:userData
                            success:^(NSString *eventId) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            self.liveEventId = eventId;
            if (self.liveCallStopRequested) {
                [self.client sendEventEnd:eventId
                                 sessionId:self.sessionId
                                  userData:nil
                                completion:nil];
                self.liveEventId = nil;
                self.liveCallStarting = NO;
                self.liveCallStopRequested = NO;
                return;
            }
            ThingStreamAudioPacketModel *packet = [ThingStreamAudioPacketModel packetWithPayload:nil
                                                                                          sessionID:self.sessionId
                                                                                         dataChannel:nil
                                                                                          streamFlag:ThingStreamPacketStreamFlagStreamStart
                                                                                           codecType:ThingStreamAttributeAudioCodecPCM
                                                                                            channels:ThingStreamAttributeAudioChannelsMono
                                                                                          sampleRate:16000
                                                                                           bitDepth:16];
            [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
                __strong typeof(weakSelf) self = weakSelf;
                if (!self) return;
                if (!success) {
                    NSError *err = error ?: [self errorWithCode:21 message:@"实时通话音频流启动失败"];
                    [self cancelLiveCall];
                    [self finishLiveCallCompletionsWithError:err];
                    return;
                }
                ThingStreamRecorder *recorder = [[ThingStreamRecorder alloc] initWithDelegate:self];
                self.recorder = recorder;
                ThingStreamRecorderExtendConfig *config = [ThingStreamRecorderExtendConfig defaultConfig];
                config.vadModelPath = nil;
                [recorder updateRecorderExtendConfig:config];
                if (!recorder.initVoiceDetector || ![recorder startRecorder:YES]) {
                    NSError *err = [self errorWithCode:22 message:@"实时通话麦克风启动失败"];
                    [self cancelLiveCall];
                    [self finishLiveCallCompletionsWithError:err];
                    return;
                }
                self.recording = YES;
                self.recordingStartedAt = NSDate.date.timeIntervalSince1970;
                self.recordingDuration = 0;
                self.recordingLevel = 0;
                self.liveCall = YES;
                self.liveCallStarting = NO;
                self.liveCallStopRequested = NO;
                [self notifyState:@"实时通话已连接" error:nil];
                [self finishLiveCallCompletionsWithError:nil];
            }];
        } failure:^(NSError *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            self.liveCallStarting = NO;
            [self finishLiveCallCompletionsWithError:error ?: [self errorWithCode:23 message:@"实时通话事件创建失败"]];
        }];
    }];
}

- (void)stopLiveCallWithCompletion:(void (^)(NSError * _Nullable))completion {
    if (!self.liveCall && !self.liveCallStarting && self.liveEventId.length == 0) {
        if (completion) completion(nil);
        return;
    }
    if (self.liveCallStarting && !self.liveCall) {
        self.liveCallStopRequested = YES;
    }
    self.liveCallStopping = YES;
    if (self.recorder) {
        [self.recorder stopRecorder];
        self.recorder = nil;
    }
    self.recording = NO;
    self.recordingDuration = MAX(0, NSDate.date.timeIntervalSince1970 - self.recordingStartedAt);
    NSString *eventId = [self.liveEventId copy];
    NSString *sessionId = [self.sessionId copy];
    self.liveCall = NO;
    self.liveCallStarting = NO;
    self.liveEventId = nil;
    if (eventId.length == 0 || sessionId.length == 0) {
        self.liveCallStopping = NO;
        if (completion) completion(nil);
        return;
    }

    ThingStreamAudioPacketModel *packet = [ThingStreamAudioPacketModel packetWithPayload:nil
                                                                                  sessionID:sessionId
                                                                                 dataChannel:nil
                                                                                  streamFlag:ThingStreamPacketStreamFlagStreamEnd];
    __weak typeof(self) weakSelf = self;
    [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (!success) {
            self.liveCallStopping = NO;
            if (completion) completion(error ?: [self errorWithCode:24 message:@"实时通话音频流结束失败"]);
            return;
        }
        [self.client sendEventEnd:eventId
                         sessionId:sessionId
                          userData:nil
                        completion:^(BOOL endSuccess, NSError *endError) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            self.liveCallStopping = NO;
            if (completion) completion(endSuccess ? nil : (endError ?: [self errorWithCode:25 message:@"实时通话事件结束失败"]));
        }];
    }];
}

- (void)cancelLiveCall {
    if (self.recorder && (self.liveCall || self.liveCallStarting)) {
        [self.recorder stopRecorder];
        self.recorder = nil;
    }
    self.recording = NO;
    self.recordingDuration = 0;
    self.recordingLevel = 0;
    if (self.liveEventId.length > 0 && self.sessionId.length > 0) {
        [self.client sendEventChatBreak:self.liveEventId sessionId:self.sessionId completion:nil];
    }
    self.liveEventId = nil;
    self.liveCall = NO;
    self.liveCallStarting = NO;
    self.liveCallStopping = NO;
    self.liveCallStopRequested = NO;
    [self finishLiveCallCompletionsWithError:[self errorWithCode:24 message:@"实时通话已取消"]];
}

- (void)sendText:(NSString *)text completion:(void (^)(NSError * _Nullable))completion {
    NSString *trimmed = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (trimmed.length == 0) {
        if (completion) completion([self errorWithCode:5 message:@"文本内容为空"]);
        return;
    }
    if (!self.ready || self.sessionId.length == 0) {
        if (completion) completion([self errorWithCode:6 message:@"AI Stream Session 尚未就绪"]);
        return;
    }
    if (self.recording) {
        if (completion) completion([self errorWithCode:7 message:@"当前语音仍在发送"]);
        return;
    }
    if (self.sending) {
        if (completion) completion([self errorWithCode:8 message:@"上一条消息仍在处理"]);
        return;
    }
    self.sending = YES;
    __weak typeof(self) weakSelf = self;
    [self.client sendEventStart:self.sessionId
                        userData:nil
                         success:^(NSString *eventId) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.activeEventId = eventId;
        ThingStreamTextPacketModel *packet = [ThingStreamTextPacketModel packetWithText:trimmed
                                                                                 sessionID:self.sessionId
                                                                               dataChannel:nil];
        [self.client sendTextData:packet completion:^(BOOL success, NSError *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            if (!success) {
                self.sending = NO;
                if (completion) completion(error ?: [self errorWithCode:9 message:@"文本发送失败"]);
                return;
            }
            [self.client sendEventEnd:self.activeEventId
                            sessionId:self.sessionId
                             userData:nil
                           completion:^(BOOL endSuccess, NSError *endError) {
                __strong typeof(weakSelf) self = weakSelf;
                if (!self) return;
                self.sending = NO;
                if (completion) completion(endSuccess ? nil : (endError ?: [self errorWithCode:10 message:@"对话事件结束失败"]));
            }];
        }];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.sending = NO;
        if (completion) completion(error ?: [self errorWithCode:11 message:@"对话事件开始失败"]);
    }];
}

- (void)startAudioRecordingWithCompletion:(void (^)(NSError * _Nullable))completion {
    if (self.recording) {
        if (completion) completion([self errorWithCode:12 message:@"已有一段语音正在发送"]);
        return;
    }
    __weak typeof(self) weakSelf = self;
    [self startWithCompletion:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || error) {
            if (completion) completion(error ?: [self errorWithCode:13 message:@"AI Stream Session 尚未就绪"]);
            return;
        }
        self.recorder = [[ThingStreamRecorder alloc] initWithDelegate:self];
        ThingStreamRecorderExtendConfig *config = [ThingStreamRecorderExtendConfig defaultOpusConfig];
        config.vadModelPath = nil;
        [self.recorder updateRecorderExtendConfig:config];
        NSString *audioDirectory = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/EmotionAudio"];
        [NSFileManager.defaultManager createDirectoryAtPath:audioDirectory
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
        self.recorder.baseSavePath = [audioDirectory stringByAppendingString:@"/"];
        if (![self.recorder initVoiceDetector] || ![self.recorder startRecorder:YES]) {
            self.recorder = nil;
            if (completion) completion([self errorWithCode:14 message:@"AI Stream 录音器启动失败"]);
            return;
        }
        self.recordingPCM = [NSMutableData data];
        self.recording = YES;
        self.recordingStartedAt = NSDate.date.timeIntervalSince1970;
        self.recordingDuration = 0;
        self.recordingLevel = 0;
        [self.client sendEventStart:self.sessionId
                           userData:nil
                            success:^(NSString *eventId) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            self.audioEventId = eventId;
            ThingStreamAudioPacketModel *packet = [self.recorder firstAudioPacket];
            packet.sessionID = self.sessionId;
            packet.dataChannel = nil;
            [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) return;
                if (!success) {
                    [strongSelf cancelAudioRecording];
                    if (completion) completion(error ?: [strongSelf errorWithCode:15 message:@"首个音频包发送失败"]);
                    return;
                }
                if (completion) completion(nil);
            }];
        } failure:^(NSError *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            [self cancelAudioRecording];
            if (completion) completion(error ?: [self errorWithCode:16 message:@"语音事件开始失败"]);
        }];
    }];
}

- (void)stopAudioRecordingWithCompletion:(EmotionAIStreamAudioCompletion)completion {
    if (!self.recording || !self.recorder || self.sessionId.length == 0 || self.audioEventId.length == 0) {
        if (completion) completion(nil, 0, [self errorWithCode:17 message:@"当前没有可结束的语音会话"]);
        return;
    }
    NSTimeInterval duration = MAX(0, NSDate.date.timeIntervalSince1970 - self.recordingStartedAt);
    self.recordingDuration = duration;
    self.stoppingAudio = YES;
    NSString *recordingPath = [self.recorder stopRecorder];
    self.recording = NO;
    self.stoppingAudio = NO;
    self.recorder = nil;

    NSData *pcmSnapshot = nil;
    @synchronized (self.recordingPCM) {
        pcmSnapshot = [self.recordingPCM copy];
        [self.recordingPCM setLength:0];
    }

    NSString *sessionId = self.sessionId;
    NSString *audioEventId = self.audioEventId;
    self.audioEventId = nil;

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *audioURL = [EmotionAIStreamService writeWAVFromPCM:pcmSnapshot];
        if (!audioURL && recordingPath.length > 0) {
            audioURL = [NSURL fileURLWithPath:recordingPath];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self || !self.client) {
                if (completion) completion(audioURL, duration, nil);
                return;
            }
            ThingStreamAudioPacketModel *packet = [ThingStreamAudioPacketModel packetWithPayload:nil
                                                                                         sessionID:sessionId
                                                                                       dataChannel:nil
                                                                                        streamFlag:ThingStreamPacketStreamFlagStreamEnd];
            [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) return;
                if (!success) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (completion) completion(audioURL, duration,
                                                   error ?: [strongSelf errorWithCode:18 message:@"音频结束包发送失败"]);
                    });
                    return;
                }
                [strongSelf.client sendEventEnd:audioEventId
                                      sessionId:sessionId
                                       userData:nil
                                     completion:^(BOOL endSuccess, NSError *endError) {
                    __strong typeof(weakSelf) innerSelf = weakSelf;
                    NSError *finalError = endSuccess ? nil : (endError ?: [innerSelf errorWithCode:19 message:@"语音事件结束失败"]);
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (completion) completion(audioURL, duration, finalError);
                    });
                }];
            }];
        });
    });
}

- (void)cancelAudioRecording {
    if (self.recorder) {
        self.stoppingAudio = YES;
        [self.recorder stopRecorder];
        self.recorder = nil;
    }
    self.recording = NO;
    self.stoppingAudio = NO;
    self.recordingDuration = 0;
    self.recordingLevel = 0;
    self.recordingPCM = [NSMutableData data];
    if (self.audioEventId.length > 0 && self.sessionId.length > 0) {
        [self.client sendEventChatBreak:self.audioEventId sessionId:self.sessionId completion:nil];
    }
    self.audioEventId = nil;
}

- (void)stop {
    [self cancelLiveCall];
    [self cancelAudioRecording];
    [self.ttsPlayer stop];
    [self.ttsPlayer destroy];
    self.ttsPlayer = nil;
    if (self.sessionId.length > 0) {
        [self.client closeSession:self.sessionId
                         withCode:ThingStreamAttributeConnectionSessionCodeCloseByClient
                       completion:nil];
    }
    [self.client removeDelegate:self];
    if (self.useDeviceIdentity) [self.client destroy];
    else [self.client disconnect];
    self.client = nil;
    self.sessionId = nil;
    self.activeEventId = nil;
    self.ready = NO;
    self.asrConfigured = NO;
    self.starting = NO;
    self.sending = NO;
    NSError *stoppedError = [self errorWithCode:21 message:@"AI Stream 会话已停止"];
    [self finishStartCompletionsWithError:stoppedError];
    [self finishLiveCallCompletionsWithError:stoppedError];
}

- (void)streamClient:(ThingSmartStreamClient *)client connectState:(ThingSmartStreamConnectState)connectState error:(NSError *)error {
    NSLog(@"[EmotionAIStream] connect state=%lu connectionId=%@ error=%@",
          (unsigned long)connectState,
          client.connectionID ?: @"<empty>",
          error ?: @"<none>");
    if (connectState == ThingSmartStreamConnectStateClosedByServer || connectState == ThingSmartStreamConnectStateClosed) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.starting) {
                self.starting = NO;
                [self finishStartCompletionsWithError:error ?: [self errorWithCode:11 message:@"AI Stream 通道连接失败"]];
            }
            [self notifyState:@"通道已断开" error:error];
        });
    }
}

- (void)streamClientSessionId:(NSString *)sessionID changedSessionState:(ThingSmartStreamSessionState)sessionState error:(NSError *)error {
    NSLog(@"[EmotionAIStream] session state=%lu sessionId=%@ error=%@",
          (unsigned long)sessionState,
          sessionID ?: @"<empty>",
          error ?: @"<none>");
    if (sessionState == ThingSmartStreamSessionStateAgentTokenExpired) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.stateHandler) self.stateHandler(@"Agent Token 已过期", error);
        });
    }
}

- (void)streamClientDidReceiveText:(ThingStreamTextPacketModel *)packet {
    NSString *text = packet.text;
    if (text.length == 0 && packet.payload.length > 0) {
        text = [[NSString alloc] initWithData:packet.payload encoding:NSUTF8StringEncoding];
    }
    if (!self.textHandler || text.length == 0) return;
    NSLog(@"[EmotionAIStream] text streamFlag=%lu payloadLength=%lu text=%@",
          (unsigned long)packet.streamFlag,
          (unsigned long)packet.payload.length,
          text);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.textHandler) self.textHandler(text, packet.streamFlag);
    });
}

- (void)streamClientDidReceiveAudio:(ThingStreamAudioPacketModel *)packet {
    if (!self.ttsEnabled || !packet) {
        return;
    }
    if (packet.streamFlag == ThingStreamPacketStreamFlagStreamStart ||
        packet.streamFlag == ThingStreamPacketStreamFlagOnlyOne) {
        self.ttsPlayer = self.ttsPlayer ?: [[ThingStreamPlayer alloc] init];
        [self.ttsPlayer stop];
        self.ttsPlayer.delegate = self;
        self.ttsPlayer.supportPlayWhileRecord = YES;
        ThingStreamPlayerSupportAudioCodec codec = (ThingStreamPlayerSupportAudioCodec)packet.codecType;
        if (![self.ttsPlayer configSampleRate:packet.sampleRate
                                    channels:packet.channels
                                    bitDepth:packet.bitDepth
                                    codecType:codec]) {
            [self notifyState:@"TTS 播放初始化失败" error:[self errorWithCode:20 message:@"不支持当前 TTS 音频格式"]];
            return;
        }
        [self.ttsPlayer play];
    }
    if (self.ttsPlayer.isPlaying) {
        [self.ttsPlayer feedData:packet.payload ?: [NSData data]
                           isLast:packet.streamFlag == ThingStreamPacketStreamFlagStreamEnd];
    }
}

- (void)audioPlayer:(ThingStreamPlayer *)player didEncounterError:(NSError *)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.stateHandler) self.stateHandler(@"TTS 播放失败", error);
    });
}

- (void)recorderDidRecVoice:(NSData *)voiceData {
    if (self.liveCall) {
        if (!self.recording || self.liveCallStopping || voiceData.length == 0) return;
        self.recordingDuration = MAX(0, NSDate.date.timeIntervalSince1970 - self.recordingStartedAt);
        self.recordingLevel = EmotionComputePCMLevel(voiceData);
        NSString *sessionId = self.sessionId;
        if (self.muted || sessionId.length == 0) return;
        ThingStreamAudioPacketModel *packet = [ThingStreamAudioPacketModel packetWithPayload:voiceData
                                                                                      sessionID:sessionId
                                                                                     dataChannel:nil
                                                                                      streamFlag:ThingStreamPacketStreamFlagStreaming
                                                                                       codecType:ThingStreamAttributeAudioCodecPCM
                                                                                        channels:ThingStreamAttributeAudioChannelsMono
                                                                                      sampleRate:16000
                                                                                       bitDepth:16];
        [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
            if (!success) NSLog(@"[EmotionAIStream] live call audio packet failed error=%@", error);
        }];
        return;
    }
    if (!self.recording && !self.stoppingAudio) return;
    @synchronized (self.recordingPCM) {
        [self.recordingPCM appendData:voiceData];
    }
    self.recordingDuration = MAX(0, NSDate.date.timeIntervalSince1970 - self.recordingStartedAt);
    self.recordingLevel = EmotionComputePCMLevel(voiceData);
}

+ (nullable NSURL *)writeWAVFromPCM:(NSData *)pcm {
    if (pcm.length == 0) return nil;

    NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/EmotionAudio"];
    if (![[NSFileManager defaultManager] createDirectoryAtPath:directory
                                      withIntermediateDirectories:YES
                                                       attributes:nil
                                                            error:nil]) {
        return nil;
    }
    NSString *path = [directory stringByAppendingPathComponent:
                      [NSString stringWithFormat:@"%@.wav", NSUUID.UUID.UUIDString]];
    NSMutableData *wav = [NSMutableData dataWithCapacity:44 + pcm.length];
    uint32_t fileSize = (uint32_t)(36 + pcm.length);
    uint32_t dataSize = (uint32_t)pcm.length;
    uint16_t audioFormat = 1;
    uint16_t channels = 1;
    uint32_t sampleRate = 16000;
    uint16_t bitsPerSample = 16;
    uint32_t byteRate = sampleRate * channels * bitsPerSample / 8;
    uint16_t blockAlign = channels * bitsPerSample / 8;
    [wav appendBytes:"RIFF" length:4];
    [wav appendBytes:&fileSize length:4];
    [wav appendBytes:"WAVEfmt " length:8];
    uint32_t fmtSize = 16;
    [wav appendBytes:&fmtSize length:4];
    [wav appendBytes:&audioFormat length:2];
    [wav appendBytes:&channels length:2];
    [wav appendBytes:&sampleRate length:4];
    [wav appendBytes:&byteRate length:4];
    [wav appendBytes:&blockAlign length:2];
    [wav appendBytes:&bitsPerSample length:2];
    [wav appendBytes:"data" length:4];
    [wav appendBytes:&dataSize length:4];
    [wav appendData:pcm];
    return [wav writeToFile:path atomically:YES] ? [NSURL fileURLWithPath:path] : nil;
}

- (void)recorderDidRecVoicePacket:(ThingStreamAudioPacketModel *)packet {
    if (self.liveCall) return;
    NSString *sessionId = self.sessionId;
    if (!self.recording || self.stoppingAudio || self.audioEventId.length == 0 || sessionId.length == 0) return;
    packet.sessionID = sessionId;
    packet.dataChannel = nil;
    [self.client sendAudioData:packet completion:^(BOOL success, NSError *error) {
        if (!success) {
            NSLog(@"[EmotionAIStream] audio packet failed error=%@", error);
        }
    }];
}

- (void)recorderDidHappendedError:(NSError *)error {
    NSLog(@"[EmotionAIStream] recorder error=%@", error);
    if (self.liveCall || self.liveCallStarting) {
        [self cancelLiveCall];
        [self notifyState:@"通话录音异常" error:error];
        return;
    }
    [self cancelAudioRecording];
    [self notifyState:@"语音录制异常" error:error];
}

- (void)streamClientDidReceiveEvent:(ThingStreamEventPacketModel *)packet {
    NSLog(@"[EmotionAIStream] event type=%lu eventId=%@ sessionId=%@",
          (unsigned long)packet.eventType,
          packet.eventId ?: @"<empty>",
          packet.sessionID ?: @"<empty>");
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.eventHandler) self.eventHandler(packet.eventType);
    });
}

@end

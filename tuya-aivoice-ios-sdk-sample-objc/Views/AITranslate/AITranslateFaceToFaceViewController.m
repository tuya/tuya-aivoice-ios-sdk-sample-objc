//
//  AITranslateFaceToFaceViewController.m
//  AIVoiceDemo
//
//  High-fidelity 3-mode Conversation Translation matching the mini-app:
//  1) Setup view with 3-mode segmented switcher (手机模式 / 耳机共享 / 耳机-手机模式),
//     two clean language cards, and mic CTA (or "添加" button when required
//     earphone hardware is not detected).
//  2) Active conversation view with mini gradient equalizer + 00:00:00 timer,
//     180° split-screen toggle, live bubbles with per-bubble TTS replay, and
//     bottom dual-language pill bar + sparkle auto-detect toggle + dual circular mic buttons.
//

#import "AITranslateFaceToFaceViewController.h"
#import "AINativeSelectionPopup.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "AITranslateComponents.h"
#import "NativeAudioService.h"
#import <AVFAudio/AVFAudio.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

typedef NS_ENUM(NSInteger, AITF2FMode) {
    AITF2FModePhone = 0,            // 手机模式
    AITF2FModeEarphoneShare = 1,    // 耳机共享
    AITF2FModeEarphoneAndPhone = 2, // 耳机-手机模式
};

@interface AITF2FBubbleModel : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, assign) NSInteger speaker; // 0 = partner/friend/phone, 1 = self/earphone
@property (nonatomic, copy) NSString *originText;
@property (nonatomic, copy) NSString *translatedText;
@property (nonatomic, copy, nullable) NSString *recordId;
@property (nonatomic, copy, nullable) NSString *requestId;
@property (nonatomic, assign) long long asrId;
@property (nonatomic, assign) int channel;
@end

@implementation AITF2FBubbleModel
@end

#pragma mark - Mini Gradient Equalizer Icon

@interface AITF2FMiniEqualizerView : UIView
@property (nonatomic, strong) NSArray<UIView *> *bars;
@property (nonatomic, strong, nullable) NSTimer *animTimer;
@property (nonatomic, assign) BOOL animating;
- (void)setAnimating:(BOOL)animating;
@end

@implementation AITF2FMiniEqualizerView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        NSArray<NSNumber *> *heights = @[@7, @14, @9, @18, @12, @15, @8];
        NSArray<UIColor *> *colors = @[
            [UIColor colorWithRed:0x2B/255.0 green:0x9B/255.0 blue:0xF7/255.0 alpha:1.0],
            [UIColor colorWithRed:0x3C/255.0 green:0x82/255.0 blue:0xF6/255.0 alpha:1.0],
            [UIColor colorWithRed:0x5B/255.0 green:0x7B/255.0 blue:0xF8/255.0 alpha:1.0],
            [UIColor colorWithRed:0x7B/255.0 green:0x6B/255.0 blue:0xF8/255.0 alpha:1.0],
            [UIColor colorWithRed:0x9B/255.0 green:0x64/255.0 blue:0xF2/255.0 alpha:1.0],
            [UIColor colorWithRed:0xC2/255.0 green:0x62/255.0 blue:0xE3/255.0 alpha:1.0],
            [UIColor colorWithRed:0xE8/255.0 green:0x6A/255.0 blue:0xC4/255.0 alpha:1.0],
        ];
        UIStackView *stack = [[UIStackView alloc] init];
        stack.axis = UILayoutConstraintAxisHorizontal;
        stack.alignment = UIStackViewAlignmentCenter;
        stack.spacing = 2.2;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:stack];
        [NSLayoutConstraint activateConstraints:@[
            [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [stack.topAnchor constraintEqualToAnchor:self.topAnchor],
            [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        ]];
        NSMutableArray<UIView *> *arr = [NSMutableArray array];
        for (NSUInteger i = 0; i < heights.count; i++) {
            UIView *bar = [[UIView alloc] init];
            bar.backgroundColor = colors[i];
            bar.layer.cornerRadius = 1.25;
            bar.translatesAutoresizingMaskIntoConstraints = NO;
            [NSLayoutConstraint activateConstraints:@[
                [bar.widthAnchor constraintEqualToConstant:2.5],
                [bar.heightAnchor constraintEqualToConstant:heights[i].doubleValue],
            ]];
            [stack addArrangedSubview:bar];
            [arr addObject:bar];
        }
        _bars = [arr copy];
    }
    return self;
}

- (void)dealloc {
    [_animTimer invalidate];
    _animTimer = nil;
}

- (void)setAnimating:(BOOL)animating {
    _animating = animating;
    if (animating) {
        self.alpha = 1.0;
        if (!self.animTimer) {
            __weak typeof(self) weakSelf = self;
            self.animTimer = [NSTimer scheduledTimerWithTimeInterval:0.20 repeats:YES block:^(NSTimer * _Nonnull timer) {
                (void)timer;
                if (!weakSelf || !weakSelf.animating) { return; }
                [UIView animateWithDuration:0.18 animations:^{
                    for (UIView *bar in weakSelf.bars) {
                        CGFloat scale = 0.45 + (arc4random_uniform(65) / 100.0);
                        bar.transform = CGAffineTransformMakeScale(1.0, scale);
                    }
                }];
            }];
        }
    } else {
        [self.animTimer invalidate];
        self.animTimer = nil;
        self.alpha = 0.85;
        for (UIView *bar in self.bars) {
            bar.transform = CGAffineTransformIdentity;
        }
    }
}

@end

#pragma mark - AITranslateFaceToFaceViewController

@interface AITranslateFaceToFaceViewController () <ThingAudioRecordManagerDelegate, AVAudioPlayerDelegate>

@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *languages;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;
@property (nonatomic, strong, nullable) ThingSmartDeviceModel *selectedDevice;

@property (nonatomic, assign) AITF2FMode selectedMode;
@property (nonatomic, assign) BOOL inConversation;
@property (nonatomic, assign) BOOL autoRecognize;
@property (nonatomic, copy) NSString *leftLanguage;  // partner / phone
@property (nonatomic, copy) NSString *rightLanguage; // self / earphone
@property (nonatomic, assign) BOOL splitScreenFlipped;
@property (nonatomic, assign) BOOL ttsEnabled;
@property (nonatomic, assign) ThingAudioTtsPlaybackMode ttsPlaybackMode;

@property (nonatomic, assign) ThingAudioRecordState recordState;
@property (nonatomic, assign) NSInteger activeSpeaker;
@property (nonatomic, assign) NSInteger turnSequence;
@property (nonatomic, copy, nullable) NSString *currentTurnKey;
@property (nonatomic, copy, nullable) NSString *activeDeviceId;
@property (nonatomic, copy, nullable) NSString *lastRecordId;
@property (nonatomic, assign) BOOL operationPending;
@property (nonatomic, assign) BOOL endingSession;
@property (nonatomic, strong, nullable) NSTimer *durationTimer;
@property (nonatomic, assign) long elapsedMs;
@property (nonatomic, strong) NSMutableSet<NSString *> *boundDeviceIds;

@property (nonatomic, strong) NSMutableArray<AITF2FBubbleModel *> *bubbles;
@property (nonatomic, strong) NSMutableDictionary<NSString *, AITF2FBubbleModel *> *bubbleByKey;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *bubbleKeyByResultKey;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSString *> *activeBubbleKeyBySpeaker;

// Setup View UI
@property (nonatomic, strong) UIView *setupContainer;
@property (nonatomic, strong) UIView *modePillHighlight;
@property (nonatomic, strong) NSLayoutConstraint *modePillLeadingConstraint;
@property (nonatomic, strong) NSArray<UIButton *> *modeButtons;
@property (nonatomic, strong) UILabel *modeTitleLabel;
@property (nonatomic, strong) UILabel *modeDescLabel;
@property (nonatomic, strong) UIImageView *setupTopIcon;
@property (nonatomic, strong) UILabel *setupTopTitle;
@property (nonatomic, strong) UILabel *setupTopLangLabel;
@property (nonatomic, strong) UIImageView *setupBottomIcon;
@property (nonatomic, strong) UILabel *setupBottomTitle;
@property (nonatomic, strong) UILabel *setupBottomLangLabel;
@property (nonatomic, strong) UIButton *deviceSwitchButton;
@property (nonatomic, strong) UIButton *setupMicButton;
@property (nonatomic, strong) UILabel *noDeviceHintLabel;
@property (nonatomic, strong) UIButton *addDeviceButton;

// Active Conversation View UI
@property (nonatomic, strong) UIView *conversationContainer;
@property (nonatomic, strong) AITF2FMiniEqualizerView *miniEqualizerView;
@property (nonatomic, strong) UILabel *convTimerLabel;
@property (nonatomic, strong) UIButton *splitToggleButton;
@property (nonatomic, strong) UIView *unifiedContainer;
@property (nonatomic, strong) UIScrollView *unifiedScrollView;
@property (nonatomic, strong) UIStackView *unifiedStack;
@property (nonatomic, strong) UIView *splitContainer;
@property (nonatomic, strong) UIScrollView *topSplitScrollView;
@property (nonatomic, strong) UIStackView *topSplitStack;
@property (nonatomic, strong) UIScrollView *bottomSplitScrollView;
@property (nonatomic, strong) UIStackView *bottomSplitStack;
@property (nonatomic, strong) UIButton *convLeftLangBtn;
@property (nonatomic, strong) UIButton *convAutoBtn;
@property (nonatomic, strong) UIButton *convRightLangBtn;
@property (nonatomic, strong) UIButton *convLeftMicBtn;
@property (nonatomic, strong) UIButton *convRightMicBtn;
@property (nonatomic, strong) UIView *proActionRow;
@property (nonatomic, strong) UIButton *proToggleButton;
@property (nonatomic, strong) UIView *proRecordDotView;
@property (nonatomic, strong) UIButton *proFinishButton;

@property (nonatomic, strong, nullable) AVAudioPlayer *ttsPlayer;
@property (nonatomic, copy, nullable) NSString *playingBubbleKey;

@end

@implementation AITranslateFaceToFaceViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];

    AITranslateService *svc = [AITranslateService sharedInstance];
    self.leftLanguage = svc.f2fLeftLang.length > 0 ? svc.f2fLeftLang : @"en";
    self.rightLanguage = svc.f2fRightLang.length > 0 ? svc.f2fRightLang : @"zh";
    self.languages = [svc fallbackLanguages];
    self.selectedDevice = self.preferredDevice;
    self.selectedMode = AITF2FModePhone;
    self.inConversation = NO;
    self.ttsEnabled = YES;
    self.ttsPlaybackMode = ThingAudioTtsPlaybackModePlayAndCache;
    self.recordState = ThingAudioRecordStateUnknown;
    self.activeSpeaker = -1;
    self.boundDeviceIds = [NSMutableSet set];
    self.bubbles = [NSMutableArray array];
    self.bubbleByKey = [NSMutableDictionary dictionary];
    self.bubbleKeyByResultKey = [NSMutableDictionary dictionary];
    self.activeBubbleKeyBySpeaker = [NSMutableDictionary dictionary];

    [self setupUI];
    [self updateSetupUI];
    [self updateConversationUI];
    [self loadInitialData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self stopTTSPlayback];
    [self.miniEqualizerView setAnimating:NO];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    BOOL popped = self.navigationController && ![self.navigationController.viewControllers containsObject:self];
    BOOL dismissed = self.isBeingDismissed || self.navigationController.isBeingDismissed;
    if ((popped || dismissed) && !self.endingSession) {
        [self stopAllSessions];
    }
}

- (void)dealloc {
    [self stopTimer];
    [self.miniEqualizerView setAnimating:NO];
    [self unbindAllListeners];
}

#pragma mark - Helpers

- (nullable NSDictionary *)jsonDictFromConfigMetaValue:(nullable id)rawValue {
    if ([rawValue isKindOfClass:[NSDictionary class]]) {
        return (NSDictionary *)rawValue;
    }
    NSData *data = nil;
    if ([rawValue isKindOfClass:[NSString class]]) {
        data = [(NSString *)rawValue dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([rawValue isKindOfClass:[NSData class]]) {
        data = (NSData *)rawValue;
    }
    if (data.length == 0) {
        return nil;
    }
    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    return (!err && [obj isKindOfClass:[NSDictionary class]]) ? (NSDictionary *)obj : nil;
}

- (NSString *)productTypeForDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return @"unKnown"; }
    NSDictionary *dict = [self jsonDictFromConfigMetaValue:device.configMetas[@"tyabiw4jrd"]];
    id rawType = dict[@"product_type"];
    if (![rawType isKindOfClass:[NSString class]] || [(NSString *)rawType length] == 0) {
        return @"unKnown";
    }
    NSString *type = (NSString *)rawType;
    if ([type isEqualToString:@"os buds"] || [type isEqualToString:@"os_buds"]) {
        return @"os_buds";
    }
    return type;
}

- (NSString *)productTypeDisplayNameForType:(NSString *)productType {
    if ([productType isEqualToString:@"pro_version"]) { return @"专业版耳机"; }
    if ([productType isEqualToString:@"entry_version"]) { return @"入门版耳机"; }
    if ([productType isEqualToString:@"os_buds"]) { return @"OS 耳机"; }
    return @"AI 耳机";
}

- (BOOL)isEarphoneCategoryDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSString *type = [self productTypeForDevice:device];
    // Align with AITranslate mini-app FaceToFace: only entry_version / pro_version / os_buds (exclude card / glasses / phone).
    BOOL isEarphoneType = ([type isEqualToString:@"entry_version"] ||
                           [type isEqualToString:@"pro_version"] ||
                           [type isEqualToString:@"os_buds"]);
    if (!isEarphoneType) {
        return NO;
    }
    id supportVal = device.configMetas[@"tyabim4spe"];
    return [supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1;
}

- (BOOL)isOpusCeltForDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSDictionary *dict = [self jsonDictFromConfigMetaValue:device.configMetas[@"tyabiw4r8f"]];
    id format = dict[@"audio_code_format"];
    return [format isKindOfClass:[NSString class]] && [(NSString *)format isEqualToString:@"opus_celt"];
}

- (BOOL)isEarphoneDeviceOnline:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSString *type = [self productTypeForDevice:device];
    // Align with AITranslate getOnlineStatus: entry_version checks SysBT bit (1 << 6).
    if ([type isEqualToString:@"entry_version"]) {
        return (device.onlineType & ThingSmartDeviceOnlineTypeSysBT) != 0;
    }
    return device.isOnline;
}

- (NSArray<ThingSmartDeviceModel *> *)compatibleEarphoneDevices {
    NSMutableArray<ThingSmartDeviceModel *> *list = [NSMutableArray array];
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([self isEarphoneCategoryDevice:d]) {
            [list addObject:d];
        }
    }
    // Sort online devices first (aligned with FaceToFace/index.tsx).
    [list sortUsingComparator:^NSComparisonResult(ThingSmartDeviceModel *a, ThingSmartDeviceModel *b) {
        BOOL aOnline = [self isEarphoneDeviceOnline:a];
        BOOL bOnline = [self isEarphoneDeviceOnline:b];
        if (aOnline != bOnline) {
            return aOnline ? NSOrderedAscending : NSOrderedDescending;
        }
        return NSOrderedSame;
    }];
    return [list copy];
}

- (nullable ThingSmartDeviceModel *)findDeviceById:(nullable NSString *)devId inList:(NSArray<ThingSmartDeviceModel *> *)list {
    if (devId.length == 0) { return nil; }
    for (ThingSmartDeviceModel *d in list) {
        if ([d.devId isEqualToString:devId]) {
            return d;
        }
    }
    return nil;
}

- (nullable ThingSmartDeviceModel *)resolvedEarphoneDevice {
    NSArray<ThingSmartDeviceModel *> *earphones = [self compatibleEarphoneDevices];
    if (earphones.count == 0) { return nil; }

    ThingSmartDeviceModel *selected = [self findDeviceById:self.selectedDevice.devId inList:earphones];
    if (selected) { return selected; }

    NSString *cachedId = [[NSUserDefaults standardUserDefaults] stringForKey:@"ait_ftf_cached_dev_id"];
    ThingSmartDeviceModel *cached = [self findDeviceById:cachedId inList:earphones];
    if (cached) { return cached; }

    ThingSmartDeviceModel *preferred = [self findDeviceById:self.preferredDevice.devId inList:earphones];
    if (preferred) { return preferred; }

    for (ThingSmartDeviceModel *d in earphones) {
        if ([self isEarphoneDeviceOnline:d] && [[self productTypeForDevice:d] isEqualToString:@"pro_version"]) {
            return d;
        }
    }
    for (ThingSmartDeviceModel *d in earphones) {
        if ([[self productTypeForDevice:d] isEqualToString:@"pro_version"]) {
            return d;
        }
    }
    return earphones.firstObject;
}

- (BOOL)isCurrentEarphonePro {
    if (self.selectedMode == AITF2FModePhone) { return NO; }
    ThingSmartDeviceModel *ear = [self resolvedEarphoneDevice];
    return [[self productTypeForDevice:ear] isEqualToString:@"pro_version"];
}

- (BOOL)isEntryPhoneEarMode {
    if (self.selectedMode != AITF2FModeEarphoneAndPhone) { return NO; }
    ThingSmartDeviceModel *ear = [self resolvedEarphoneDevice];
    NSString *type = [self productTypeForDevice:ear];
    return [type isEqualToString:@"entry_version"] || [type isEqualToString:@"os_buds"];
}

- (BOOL)hasCompatibleEarphone {
    return [self compatibleEarphoneDevices].count > 0;
}

- (nullable ThingSmartDeviceModel *)compatibleEarphoneDevice {
    return [self resolvedEarphoneDevice];
}

- (NSString *)displayNameForLanguageCode:(NSString *)code {
    NSString *name = [[AITranslateService sharedInstance] languageNameForCode:code];
    if ([name isEqualToString:@"中文"]) { return @"中文（简体）"; }
    return name.length > 0 ? name : code;
}

- (NSString *)currentInputDeviceId {
    if (self.selectedMode == AITF2FModePhone) {
        return AITranslatePhoneDeviceId;
    }
    ThingSmartDeviceModel *ear = [self resolvedEarphoneDevice];
    return ear.devId.length > 0 ? ear.devId : AITranslatePhoneDeviceId;
}

- (NSString *)formatFullTimerMs:(long)durationMs {
    if (durationMs < 0) { durationMs = 0; }
    long totalSeconds = durationMs / 1000;
    long hours = totalSeconds / 3600;
    long minutes = (totalSeconds % 3600) / 60;
    long seconds = totalSeconds % 60;
    return [NSString stringWithFormat:@"%02ld:%02ld:%02ld", hours, minutes, seconds];
}

#pragma mark - UI Setup

- (void)setupUI {
    UIColor *ink = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];

    // Custom Nav Bar: "<" | "对话翻译"
    UIView *navBar = [[UIView alloc] init];
    navBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:navBar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = ink;
    [backBtn addTarget:self action:@selector(handleBackTapped) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *navTitle = [[UILabel alloc] init];
    navTitle.text = @"对话翻译";
    navTitle.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    navTitle.textColor = ink;
    navTitle.translatesAutoresizingMaskIntoConstraints = NO;

    [navBar addSubview:backBtn];
    [navBar addSubview:navTitle];

    [NSLayoutConstraint activateConstraints:@[
        [navBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [navBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [navBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [navBar.heightAnchor constraintEqualToConstant:48],

        [backBtn.leadingAnchor constraintEqualToAnchor:navBar.leadingAnchor constant:12],
        [backBtn.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:44],
        [backBtn.heightAnchor constraintEqualToConstant:44],

        [navTitle.centerXAnchor constraintEqualToAnchor:navBar.centerXAnchor],
        [navTitle.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],
    ]];

    [self buildSetupContainerBelow:navBar];
    [self buildConversationContainerBelow:navBar];
}

- (void)buildSetupContainerBelow:(UIView *)navBar {
    UIColor *ink = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *greenAccent = [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];

    self.setupContainer = [[UIView alloc] init];
    self.setupContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.setupContainer];

    // Top 3-mode segmented switcher pill track
    UIView *modeTrack = [[UIView alloc] init];
    modeTrack.backgroundColor = [UIColor colorWithRed:0xEC/255.0 green:0xEE/255.0 blue:0xF2/255.0 alpha:1.0];
    modeTrack.layer.cornerRadius = 20;
    modeTrack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.setupContainer addSubview:modeTrack];

    self.modePillHighlight = [[UIView alloc] init];
    self.modePillHighlight.backgroundColor = UIColor.whiteColor;
    self.modePillHighlight.layer.cornerRadius = 17;
    self.modePillHighlight.layer.shadowColor = UIColor.blackColor.CGColor;
    self.modePillHighlight.layer.shadowOpacity = 0.08;
    self.modePillHighlight.layer.shadowOffset = CGSizeMake(0, 2);
    self.modePillHighlight.layer.shadowRadius = 6;
    self.modePillHighlight.translatesAutoresizingMaskIntoConstraints = NO;
    [modeTrack addSubview:self.modePillHighlight];

    UIImageSymbolConfiguration *segCfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium];
    NSArray<NSString *> *symbols = @[@"iphone", @"airpodspro", @"airpodspro.chargingcase.wireless"];
    NSMutableArray<UIButton *> *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = i;
        UIImage *img = [UIImage systemImageNamed:symbols[i] withConfiguration:segCfg];
        if (!img && i == 2) {
            img = [UIImage systemImageNamed:@"headphones" withConfiguration:segCfg];
        }
        [b setImage:img forState:UIControlStateNormal];
        [b addTarget:self action:@selector(modeButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        b.translatesAutoresizingMaskIntoConstraints = NO;
        [modeTrack addSubview:b];
        [btns addObject:b];
    }
    self.modeButtons = btns;

    // Mode title + description
    self.modeTitleLabel = [[UILabel alloc] init];
    self.modeTitleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
    self.modeTitleLabel.textColor = ink;
    self.modeTitleLabel.textAlignment = NSTextAlignmentCenter;
    self.modeTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.modeDescLabel = [[UILabel alloc] init];
    self.modeDescLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    self.modeDescLabel.textColor = [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
    self.modeDescLabel.textAlignment = NSTextAlignmentCenter;
    self.modeDescLabel.numberOfLines = 2;
    self.modeDescLabel.translatesAutoresizingMaskIntoConstraints = NO;

    [self.setupContainer addSubview:self.modeTitleLabel];
    [self.setupContainer addSubview:self.modeDescLabel];

    // Two clean white language cards
    UIControl *topCard = [self buildSetupLanguageCardIsTop:YES accent:greenAccent action:@selector(pickLeftLanguage)];
    UIControl *bottomCard = [self buildSetupLanguageCardIsTop:NO accent:brandBlue action:@selector(pickRightLanguage)];
    topCard.translatesAutoresizingMaskIntoConstraints = NO;
    bottomCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.setupContainer addSubview:topCard];
    [self.setupContainer addSubview:bottomCard];

    // Selected earphone switcher button above mic button (shown in Earphone Share / Earphone-Phone modes)
    self.deviceSwitchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.deviceSwitchButton.tintColor = ink;
    [self.deviceSwitchButton setTitleColor:ink forState:UIControlStateNormal];
    self.deviceSwitchButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    self.deviceSwitchButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.deviceSwitchButton.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    UIImageSymbolConfiguration *swapDevCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightRegular];
    [self.deviceSwitchButton setImage:[UIImage systemImageNamed:@"arrow.left.arrow.right.circle" withConfiguration:swapDevCfg] forState:UIControlStateNormal];
    self.deviceSwitchButton.imageEdgeInsets = UIEdgeInsetsMake(0, 4, 0, -4);
    self.deviceSwitchButton.contentEdgeInsets = UIEdgeInsetsMake(6, 12, 6, 12);
    self.deviceSwitchButton.hidden = YES;
    [self.deviceSwitchButton addTarget:self action:@selector(showEarphonePicker) forControlEvents:UIControlEventTouchUpInside];
    self.deviceSwitchButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.setupContainer addSubview:self.deviceSwitchButton];

    // Bottom ready mic button
    self.setupMicButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.setupMicButton.backgroundColor = [UIColor colorWithRed:0xEB/255.0 green:0xF0/255.0 blue:0xF7/255.0 alpha:1.0];
    self.setupMicButton.layer.cornerRadius = 32;
    UIImageSymbolConfiguration *micCfg = [UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightMedium];
    [self.setupMicButton setImage:[UIImage systemImageNamed:@"mic" withConfiguration:micCfg] forState:UIControlStateNormal];
    self.setupMicButton.tintColor = brandBlue;
    [self.setupMicButton addTarget:self action:@selector(enterConversationTapped) forControlEvents:UIControlEventTouchUpInside];
    self.setupMicButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.setupContainer addSubview:self.setupMicButton];

    // Bottom "no earphone" hint + "添加" button
    self.noDeviceHintLabel = [[UILabel alloc] init];
    self.noDeviceHintLabel.text = @"此功能需要特定的耳机支持。系统未检测到符合要求的耳机。";
    self.noDeviceHintLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    self.noDeviceHintLabel.textColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    self.noDeviceHintLabel.textAlignment = NSTextAlignmentCenter;
    self.noDeviceHintLabel.numberOfLines = 2;
    self.noDeviceHintLabel.hidden = YES;
    self.noDeviceHintLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.addDeviceButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.addDeviceButton setTitle:@"添加" forState:UIControlStateNormal];
    [self.addDeviceButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.addDeviceButton.titleLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
    self.addDeviceButton.backgroundColor = brandBlue;
    self.addDeviceButton.layer.cornerRadius = 26;
    self.addDeviceButton.hidden = YES;
    [self.addDeviceButton addTarget:self action:@selector(addDeviceTapped) forControlEvents:UIControlEventTouchUpInside];
    self.addDeviceButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.setupContainer addSubview:self.noDeviceHintLabel];
    [self.setupContainer addSubview:self.addDeviceButton];

    self.modePillLeadingConstraint = [self.modePillHighlight.leadingAnchor constraintEqualToAnchor:modeTrack.leadingAnchor constant:3];

    [NSLayoutConstraint activateConstraints:@[
        [self.setupContainer.topAnchor constraintEqualToAnchor:navBar.bottomAnchor],
        [self.setupContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.setupContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.setupContainer.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],

        [modeTrack.topAnchor constraintEqualToAnchor:self.setupContainer.topAnchor constant:20],
        [modeTrack.centerXAnchor constraintEqualToAnchor:self.setupContainer.centerXAnchor],
        [modeTrack.widthAnchor constraintEqualToConstant:192],
        [modeTrack.heightAnchor constraintEqualToConstant:40],

        self.modePillLeadingConstraint,
        [self.modePillHighlight.topAnchor constraintEqualToAnchor:modeTrack.topAnchor constant:3],
        [self.modePillHighlight.bottomAnchor constraintEqualToAnchor:modeTrack.bottomAnchor constant:-3],
        [self.modePillHighlight.widthAnchor constraintEqualToConstant:62],

        [btns[0].leadingAnchor constraintEqualToAnchor:modeTrack.leadingAnchor],
        [btns[0].topAnchor constraintEqualToAnchor:modeTrack.topAnchor],
        [btns[0].bottomAnchor constraintEqualToAnchor:modeTrack.bottomAnchor],
        [btns[0].widthAnchor constraintEqualToConstant:64],

        [btns[1].leadingAnchor constraintEqualToAnchor:btns[0].trailingAnchor],
        [btns[1].topAnchor constraintEqualToAnchor:modeTrack.topAnchor],
        [btns[1].bottomAnchor constraintEqualToAnchor:modeTrack.bottomAnchor],
        [btns[1].widthAnchor constraintEqualToConstant:64],

        [btns[2].leadingAnchor constraintEqualToAnchor:btns[1].trailingAnchor],
        [btns[2].topAnchor constraintEqualToAnchor:modeTrack.topAnchor],
        [btns[2].bottomAnchor constraintEqualToAnchor:modeTrack.bottomAnchor],
        [btns[2].widthAnchor constraintEqualToConstant:64],

        [self.modeTitleLabel.topAnchor constraintEqualToAnchor:modeTrack.bottomAnchor constant:28],
        [self.modeTitleLabel.centerXAnchor constraintEqualToAnchor:self.setupContainer.centerXAnchor],

        [self.modeDescLabel.topAnchor constraintEqualToAnchor:self.modeTitleLabel.bottomAnchor constant:12],
        [self.modeDescLabel.leadingAnchor constraintEqualToAnchor:self.setupContainer.leadingAnchor constant:28],
        [self.modeDescLabel.trailingAnchor constraintEqualToAnchor:self.setupContainer.trailingAnchor constant:-28],

        [topCard.topAnchor constraintEqualToAnchor:self.modeDescLabel.bottomAnchor constant:34],
        [topCard.leadingAnchor constraintEqualToAnchor:self.setupContainer.leadingAnchor constant:20],
        [topCard.trailingAnchor constraintEqualToAnchor:self.setupContainer.trailingAnchor constant:-20],
        [topCard.heightAnchor constraintEqualToConstant:72],

        [bottomCard.topAnchor constraintEqualToAnchor:topCard.bottomAnchor constant:14],
        [bottomCard.leadingAnchor constraintEqualToAnchor:self.setupContainer.leadingAnchor constant:20],
        [bottomCard.trailingAnchor constraintEqualToAnchor:self.setupContainer.trailingAnchor constant:-20],
        [bottomCard.heightAnchor constraintEqualToConstant:72],

        [self.deviceSwitchButton.centerXAnchor constraintEqualToAnchor:self.setupContainer.centerXAnchor],
        [self.deviceSwitchButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.setupContainer.leadingAnchor constant:24],
        [self.deviceSwitchButton.trailingAnchor constraintLessThanOrEqualToAnchor:self.setupContainer.trailingAnchor constant:-24],
        [self.deviceSwitchButton.bottomAnchor constraintEqualToAnchor:self.setupMicButton.topAnchor constant:-12],

        [self.setupMicButton.centerXAnchor constraintEqualToAnchor:self.setupContainer.centerXAnchor],
        [self.setupMicButton.bottomAnchor constraintEqualToAnchor:self.setupContainer.bottomAnchor constant:-28],
        [self.setupMicButton.widthAnchor constraintEqualToConstant:64],
        [self.setupMicButton.heightAnchor constraintEqualToConstant:64],

        [self.addDeviceButton.leadingAnchor constraintEqualToAnchor:self.setupContainer.leadingAnchor constant:44],
        [self.addDeviceButton.trailingAnchor constraintEqualToAnchor:self.setupContainer.trailingAnchor constant:-44],
        [self.addDeviceButton.bottomAnchor constraintEqualToAnchor:self.setupContainer.bottomAnchor constant:-22],
        [self.addDeviceButton.heightAnchor constraintEqualToConstant:52],

        [self.noDeviceHintLabel.bottomAnchor constraintEqualToAnchor:self.addDeviceButton.topAnchor constant:-14],
        [self.noDeviceHintLabel.leadingAnchor constraintEqualToAnchor:self.setupContainer.leadingAnchor constant:24],
        [self.noDeviceHintLabel.trailingAnchor constraintEqualToAnchor:self.setupContainer.trailingAnchor constant:-24],
    ]];
}

- (UIControl *)buildSetupLanguageCardIsTop:(BOOL)isTop accent:(UIColor *)accent action:(SEL)action {
    UIControl *card = [[UIControl alloc] init];
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 18;
    card.layer.shadowColor = UIColor.blackColor.CGColor;
    card.layer.shadowOpacity = 0.025;
    card.layer.shadowOffset = CGSizeMake(0, 3);
    card.layer.shadowRadius = 10;
    [card addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(isTop ? @"iphone" : @"airpodspro") withConfiguration:icfg]];
    icon.tintColor = accent;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.hidden = YES;
    icon.userInteractionEnabled = NO;

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    titleLbl.textColor = accent;
    titleLbl.userInteractionEnabled = NO;

    UIStackView *leftStack = [[UIStackView alloc] initWithArrangedSubviews:@[icon, titleLbl]];
    leftStack.axis = UILayoutConstraintAxisHorizontal;
    leftStack.alignment = UIStackViewAlignmentCenter;
    leftStack.spacing = 8;
    leftStack.userInteractionEnabled = NO;
    leftStack.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *langLbl = [[UILabel alloc] init];
    langLbl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    langLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    langLbl.userInteractionEnabled = NO;
    langLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *triCfg = [UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightBold];
    UIImageView *tri = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrowtriangle.down.fill" withConfiguration:triCfg]];
    tri.tintColor = [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
    tri.userInteractionEnabled = NO;
    tri.translatesAutoresizingMaskIntoConstraints = NO;

    [card addSubview:leftStack];
    [card addSubview:langLbl];
    [card addSubview:tri];

    [NSLayoutConstraint activateConstraints:@[
        [icon.widthAnchor constraintEqualToConstant:20],
        [icon.heightAnchor constraintEqualToConstant:20],
        [leftStack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20],
        [leftStack.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [tri.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20],
        [tri.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [langLbl.trailingAnchor constraintEqualToAnchor:tri.leadingAnchor constant:-6],
        [langLbl.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
    ]];

    if (isTop) {
        self.setupTopIcon = icon;
        self.setupTopTitle = titleLbl;
        self.setupTopLangLabel = langLbl;
    } else {
        self.setupBottomIcon = icon;
        self.setupBottomTitle = titleLbl;
        self.setupBottomLangLabel = langLbl;
    }
    return card;
}

- (void)buildConversationContainerBelow:(UIView *)navBar {
    UIColor *ink = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *greenAccent = [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    self.conversationContainer = [[UIView alloc] init];
    self.conversationContainer.hidden = YES;
    self.conversationContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.conversationContainer];

    // Status row: mini equalizer + timer (left) | split-screen flip toggle (right)
    self.miniEqualizerView = [[AITF2FMiniEqualizerView alloc] init];
    self.miniEqualizerView.translatesAutoresizingMaskIntoConstraints = NO;

    self.convTimerLabel = [[UILabel alloc] init];
    self.convTimerLabel.text = @"00:00:00";
    self.convTimerLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightSemibold];
    self.convTimerLabel.textColor = ink;
    self.convTimerLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.splitToggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *spCfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
    [self.splitToggleButton setImage:[UIImage systemImageNamed:@"rectangle.split.2x1" withConfiguration:spCfg] forState:UIControlStateNormal];
    self.splitToggleButton.tintColor = ink;
    [self.splitToggleButton addTarget:self action:@selector(toggleSplitScreen) forControlEvents:UIControlEventTouchUpInside];
    self.splitToggleButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.conversationContainer addSubview:self.miniEqualizerView];
    [self.conversationContainer addSubview:self.convTimerLabel];
    [self.conversationContainer addSubview:self.splitToggleButton];

    // Unified conversation scroll area
    self.unifiedContainer = [[UIView alloc] init];
    self.unifiedContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.conversationContainer addSubview:self.unifiedContainer];

    self.unifiedScrollView = [[UIScrollView alloc] init];
    self.unifiedScrollView.alwaysBounceVertical = YES;
    self.unifiedScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.unifiedContainer addSubview:self.unifiedScrollView];

    self.unifiedStack = [[UIStackView alloc] init];
    self.unifiedStack.axis = UILayoutConstraintAxisVertical;
    self.unifiedStack.spacing = 12;
    self.unifiedStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.unifiedScrollView addSubview:self.unifiedStack];

    // Split-screen 180-deg flipped container
    self.splitContainer = [[UIView alloc] init];
    self.splitContainer.hidden = YES;
    self.splitContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.conversationContainer addSubview:self.splitContainer];

    UIView *topPanel = [[UIView alloc] init];
    topPanel.backgroundColor = UIColor.whiteColor;
    topPanel.layer.cornerRadius = 18;
    topPanel.transform = CGAffineTransformMakeRotation(M_PI);
    topPanel.translatesAutoresizingMaskIntoConstraints = NO;

    self.topSplitScrollView = [[UIScrollView alloc] init];
    self.topSplitScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [topPanel addSubview:self.topSplitScrollView];
    self.topSplitStack = [[UIStackView alloc] init];
    self.topSplitStack.axis = UILayoutConstraintAxisVertical;
    self.topSplitStack.spacing = 10;
    self.topSplitStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.topSplitScrollView addSubview:self.topSplitStack];

    UIView *bottomPanel = [[UIView alloc] init];
    bottomPanel.backgroundColor = UIColor.whiteColor;
    bottomPanel.layer.cornerRadius = 18;
    bottomPanel.translatesAutoresizingMaskIntoConstraints = NO;

    self.bottomSplitScrollView = [[UIScrollView alloc] init];
    self.bottomSplitScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomPanel addSubview:self.bottomSplitScrollView];
    self.bottomSplitStack = [[UIStackView alloc] init];
    self.bottomSplitStack.axis = UILayoutConstraintAxisVertical;
    self.bottomSplitStack.spacing = 10;
    self.bottomSplitStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.bottomSplitScrollView addSubview:self.bottomSplitStack];

    [self.splitContainer addSubview:topPanel];
    [self.splitContainer addSubview:bottomPanel];

    // Bottom dual-language pills + sparkle auto toggle + dual circular mic buttons (Screenshot 6)
    UIView *bottomArea = [[UIView alloc] init];
    bottomArea.translatesAutoresizingMaskIntoConstraints = NO;
    [self.conversationContainer addSubview:bottomArea];

    self.convLeftLangBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.convLeftLangBtn.backgroundColor = [UIColor colorWithRed:0xEB/255.0 green:0xF0/255.0 blue:0xF7/255.0 alpha:1.0];
    self.convLeftLangBtn.layer.cornerRadius = 10;
    [self.convLeftLangBtn setTitleColor:ink forState:UIControlStateNormal];
    self.convLeftLangBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [self.convLeftLangBtn addTarget:self action:@selector(pickLeftLanguage) forControlEvents:UIControlEventTouchUpInside];
    self.convLeftLangBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.convAutoBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.convAutoBtn.layer.cornerRadius = 7;
    UIImageSymbolConfiguration *spkCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold];
    [self.convAutoBtn setImage:[UIImage systemImageNamed:@"sparkle" withConfiguration:spkCfg] forState:UIControlStateNormal];
    self.convAutoBtn.tintColor = UIColor.whiteColor;
    [self.convAutoBtn addTarget:self action:@selector(toggleAutoRecognize) forControlEvents:UIControlEventTouchUpInside];
    self.convAutoBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.convRightLangBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.convRightLangBtn.backgroundColor = [UIColor colorWithRed:0xEB/255.0 green:0xF0/255.0 blue:0xF7/255.0 alpha:1.0];
    self.convRightLangBtn.layer.cornerRadius = 10;
    [self.convRightLangBtn setTitleColor:ink forState:UIControlStateNormal];
    self.convRightLangBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [self.convRightLangBtn addTarget:self action:@selector(pickRightLanguage) forControlEvents:UIControlEventTouchUpInside];
    self.convRightLangBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *micCfg = [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightMedium];
    self.convLeftMicBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.convLeftMicBtn.layer.cornerRadius = 34;
    [self.convLeftMicBtn setImage:[UIImage systemImageNamed:@"mic" withConfiguration:micCfg] forState:UIControlStateNormal];
    self.convLeftMicBtn.tintColor = greenAccent;
    [self.convLeftMicBtn addTarget:self action:@selector(leftSpeakerTapped) forControlEvents:UIControlEventTouchUpInside];
    self.convLeftMicBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.convRightMicBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.convRightMicBtn.layer.cornerRadius = 34;
    [self.convRightMicBtn setImage:[UIImage systemImageNamed:@"mic" withConfiguration:micCfg] forState:UIControlStateNormal];
    self.convRightMicBtn.tintColor = brandBlue;
    [self.convRightMicBtn addTarget:self action:@selector(rightSpeakerTapped) forControlEvents:UIControlEventTouchUpInside];
    self.convRightMicBtn.translatesAutoresizingMaskIntoConstraints = NO;

    // Single centered red-ring pill button + right "保存" button matching AITranslate mini-app screenshot
    self.proActionRow = [[UIView alloc] init];
    self.proActionRow.hidden = YES;
    self.proActionRow.translatesAutoresizingMaskIntoConstraints = NO;

    self.proToggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.proToggleButton.layer.cornerRadius = 27;
    self.proToggleButton.layer.borderWidth = 2.0;
    UIColor *proRed = [UIColor colorWithRed:0xFF/255.0 green:0x4A/255.0 blue:0x4A/255.0 alpha:1.0];
    self.proToggleButton.layer.borderColor = proRed.CGColor;
    self.proToggleButton.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF2/255.0 blue:0xF2/255.0 alpha:1.0];
    self.proToggleButton.tintColor = proRed;
    [self.proToggleButton addTarget:self action:@selector(proToggleTapped) forControlEvents:UIControlEventTouchUpInside];
    self.proToggleButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.proRecordDotView = [[UIView alloc] init];
    self.proRecordDotView.backgroundColor = proRed;
    self.proRecordDotView.layer.cornerRadius = 11;
    self.proRecordDotView.userInteractionEnabled = NO;
    self.proRecordDotView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.proToggleButton addSubview:self.proRecordDotView];

    self.proFinishButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.proFinishButton.tintColor = ink;
    [self.proFinishButton addTarget:self action:@selector(proFinishTapped) forControlEvents:UIControlEventTouchUpInside];
    self.proFinishButton.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *saveCfg = [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium];
    UIImageView *saveIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle" withConfiguration:saveCfg]];
    saveIcon.tintColor = ink;
    saveIcon.contentMode = UIViewContentModeScaleAspectFit;
    saveIcon.userInteractionEnabled = NO;

    UILabel *saveLabel = [[UILabel alloc] init];
    saveLabel.text = @"保存";
    saveLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    saveLabel.textColor = ink;
    saveLabel.textAlignment = NSTextAlignmentCenter;
    saveLabel.userInteractionEnabled = NO;

    UIStackView *saveStack = [[UIStackView alloc] initWithArrangedSubviews:@[saveIcon, saveLabel]];
    saveStack.axis = UILayoutConstraintAxisVertical;
    saveStack.alignment = UIStackViewAlignmentCenter;
    saveStack.spacing = 4;
    saveStack.userInteractionEnabled = NO;
    saveStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.proFinishButton addSubview:saveStack];

    [self.proActionRow addSubview:self.proToggleButton];
    [self.proActionRow addSubview:self.proFinishButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.proToggleButton.centerXAnchor constraintEqualToAnchor:self.proActionRow.centerXAnchor],
        [self.proToggleButton.centerYAnchor constraintEqualToAnchor:self.proActionRow.centerYAnchor],
        [self.proToggleButton.widthAnchor constraintEqualToConstant:126],
        [self.proToggleButton.heightAnchor constraintEqualToConstant:54],

        [self.proRecordDotView.centerXAnchor constraintEqualToAnchor:self.proToggleButton.centerXAnchor],
        [self.proRecordDotView.centerYAnchor constraintEqualToAnchor:self.proToggleButton.centerYAnchor],
        [self.proRecordDotView.widthAnchor constraintEqualToConstant:22],
        [self.proRecordDotView.heightAnchor constraintEqualToConstant:22],

        [self.proFinishButton.trailingAnchor constraintEqualToAnchor:self.proActionRow.trailingAnchor constant:-28],
        [self.proFinishButton.centerYAnchor constraintEqualToAnchor:self.proActionRow.centerYAnchor],
        [self.proFinishButton.widthAnchor constraintEqualToConstant:56],
        [self.proFinishButton.heightAnchor constraintEqualToConstant:56],

        [saveStack.centerXAnchor constraintEqualToAnchor:self.proFinishButton.centerXAnchor],
        [saveStack.centerYAnchor constraintEqualToAnchor:self.proFinishButton.centerYAnchor],
    ]];

    [bottomArea addSubview:self.convLeftLangBtn];
    [bottomArea addSubview:self.convAutoBtn];
    [bottomArea addSubview:self.convRightLangBtn];
    [bottomArea addSubview:self.convLeftMicBtn];
    [bottomArea addSubview:self.convRightMicBtn];
    [bottomArea addSubview:self.proActionRow];

    [NSLayoutConstraint activateConstraints:@[
        [self.conversationContainer.topAnchor constraintEqualToAnchor:navBar.bottomAnchor],
        [self.conversationContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.conversationContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.conversationContainer.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],

        [self.miniEqualizerView.leadingAnchor constraintEqualToAnchor:self.conversationContainer.leadingAnchor constant:18],
        [self.miniEqualizerView.topAnchor constraintEqualToAnchor:self.conversationContainer.topAnchor constant:12],
        [self.miniEqualizerView.heightAnchor constraintEqualToConstant:20],

        [self.convTimerLabel.leadingAnchor constraintEqualToAnchor:self.miniEqualizerView.trailingAnchor constant:8],
        [self.convTimerLabel.centerYAnchor constraintEqualToAnchor:self.miniEqualizerView.centerYAnchor],

        [self.splitToggleButton.trailingAnchor constraintEqualToAnchor:self.conversationContainer.trailingAnchor constant:-16],
        [self.splitToggleButton.centerYAnchor constraintEqualToAnchor:self.miniEqualizerView.centerYAnchor],
        [self.splitToggleButton.widthAnchor constraintEqualToConstant:36],
        [self.splitToggleButton.heightAnchor constraintEqualToConstant:36],

        // Bottom controls area
        [bottomArea.leadingAnchor constraintEqualToAnchor:self.conversationContainer.leadingAnchor constant:24],
        [bottomArea.trailingAnchor constraintEqualToAnchor:self.conversationContainer.trailingAnchor constant:-24],
        [bottomArea.bottomAnchor constraintEqualToAnchor:self.conversationContainer.bottomAnchor constant:-16],
        [bottomArea.heightAnchor constraintEqualToConstant:130],

        [self.convAutoBtn.centerXAnchor constraintEqualToAnchor:bottomArea.centerXAnchor],
        [self.convAutoBtn.topAnchor constraintEqualToAnchor:bottomArea.topAnchor constant:8],
        [self.convAutoBtn.widthAnchor constraintEqualToConstant:28],
        [self.convAutoBtn.heightAnchor constraintEqualToConstant:26],

        [self.convLeftLangBtn.centerYAnchor constraintEqualToAnchor:self.convAutoBtn.centerYAnchor],
        [self.convLeftLangBtn.leadingAnchor constraintEqualToAnchor:bottomArea.leadingAnchor],
        [self.convLeftLangBtn.trailingAnchor constraintEqualToAnchor:self.convAutoBtn.leadingAnchor constant:-14],
        [self.convLeftLangBtn.heightAnchor constraintEqualToConstant:40],

        [self.convRightLangBtn.centerYAnchor constraintEqualToAnchor:self.convAutoBtn.centerYAnchor],
        [self.convRightLangBtn.leadingAnchor constraintEqualToAnchor:self.convAutoBtn.trailingAnchor constant:14],
        [self.convRightLangBtn.trailingAnchor constraintEqualToAnchor:bottomArea.trailingAnchor],
        [self.convRightLangBtn.heightAnchor constraintEqualToConstant:40],

        [self.convLeftMicBtn.centerXAnchor constraintEqualToAnchor:self.convLeftLangBtn.centerXAnchor],
        [self.convLeftMicBtn.bottomAnchor constraintEqualToAnchor:bottomArea.bottomAnchor],
        [self.convLeftMicBtn.widthAnchor constraintEqualToConstant:68],
        [self.convLeftMicBtn.heightAnchor constraintEqualToConstant:68],

        [self.convRightMicBtn.centerXAnchor constraintEqualToAnchor:self.convRightLangBtn.centerXAnchor],
        [self.convRightMicBtn.bottomAnchor constraintEqualToAnchor:bottomArea.bottomAnchor],
        [self.convRightMicBtn.widthAnchor constraintEqualToConstant:68],
        [self.convRightMicBtn.heightAnchor constraintEqualToConstant:68],

        [self.proActionRow.leadingAnchor constraintEqualToAnchor:bottomArea.leadingAnchor],
        [self.proActionRow.trailingAnchor constraintEqualToAnchor:bottomArea.trailingAnchor],
        [self.proActionRow.bottomAnchor constraintEqualToAnchor:bottomArea.bottomAnchor constant:-2],
        [self.proActionRow.heightAnchor constraintEqualToConstant:60],

        // Unified scroll area
        [self.unifiedContainer.topAnchor constraintEqualToAnchor:self.miniEqualizerView.bottomAnchor constant:14],
        [self.unifiedContainer.leadingAnchor constraintEqualToAnchor:self.conversationContainer.leadingAnchor],
        [self.unifiedContainer.trailingAnchor constraintEqualToAnchor:self.conversationContainer.trailingAnchor],
        [self.unifiedContainer.bottomAnchor constraintEqualToAnchor:bottomArea.topAnchor constant:-10],
        [self.unifiedScrollView.topAnchor constraintEqualToAnchor:self.unifiedContainer.topAnchor],
        [self.unifiedScrollView.leadingAnchor constraintEqualToAnchor:self.unifiedContainer.leadingAnchor],
        [self.unifiedScrollView.trailingAnchor constraintEqualToAnchor:self.unifiedContainer.trailingAnchor],
        [self.unifiedScrollView.bottomAnchor constraintEqualToAnchor:self.unifiedContainer.bottomAnchor],
        [self.unifiedStack.topAnchor constraintEqualToAnchor:self.unifiedScrollView.contentLayoutGuide.topAnchor constant:8],
        [self.unifiedStack.leadingAnchor constraintEqualToAnchor:self.unifiedScrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.unifiedStack.trailingAnchor constraintEqualToAnchor:self.unifiedScrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.unifiedStack.bottomAnchor constraintEqualToAnchor:self.unifiedScrollView.contentLayoutGuide.bottomAnchor constant:-12],

        // Split-screen container
        [self.splitContainer.topAnchor constraintEqualToAnchor:self.miniEqualizerView.bottomAnchor constant:14],
        [self.splitContainer.leadingAnchor constraintEqualToAnchor:self.conversationContainer.leadingAnchor constant:16],
        [self.splitContainer.trailingAnchor constraintEqualToAnchor:self.conversationContainer.trailingAnchor constant:-16],
        [self.splitContainer.bottomAnchor constraintEqualToAnchor:bottomArea.topAnchor constant:-10],

        [topPanel.topAnchor constraintEqualToAnchor:self.splitContainer.topAnchor],
        [topPanel.leadingAnchor constraintEqualToAnchor:self.splitContainer.leadingAnchor],
        [topPanel.trailingAnchor constraintEqualToAnchor:self.splitContainer.trailingAnchor],
        [topPanel.heightAnchor constraintEqualToAnchor:bottomPanel.heightAnchor],

        [bottomPanel.topAnchor constraintEqualToAnchor:topPanel.bottomAnchor constant:12],
        [bottomPanel.leadingAnchor constraintEqualToAnchor:self.splitContainer.leadingAnchor],
        [bottomPanel.trailingAnchor constraintEqualToAnchor:self.splitContainer.trailingAnchor],
        [bottomPanel.bottomAnchor constraintEqualToAnchor:self.splitContainer.bottomAnchor],

        [self.topSplitScrollView.topAnchor constraintEqualToAnchor:topPanel.topAnchor constant:10],
        [self.topSplitScrollView.leadingAnchor constraintEqualToAnchor:topPanel.leadingAnchor constant:10],
        [self.topSplitScrollView.trailingAnchor constraintEqualToAnchor:topPanel.trailingAnchor constant:-10],
        [self.topSplitScrollView.bottomAnchor constraintEqualToAnchor:topPanel.bottomAnchor constant:-10],
        [self.topSplitStack.topAnchor constraintEqualToAnchor:self.topSplitScrollView.contentLayoutGuide.topAnchor],
        [self.topSplitStack.leadingAnchor constraintEqualToAnchor:self.topSplitScrollView.frameLayoutGuide.leadingAnchor],
        [self.topSplitStack.trailingAnchor constraintEqualToAnchor:self.topSplitScrollView.frameLayoutGuide.trailingAnchor],
        [self.topSplitStack.bottomAnchor constraintEqualToAnchor:self.topSplitScrollView.contentLayoutGuide.bottomAnchor],

        [self.bottomSplitScrollView.topAnchor constraintEqualToAnchor:bottomPanel.topAnchor constant:10],
        [self.bottomSplitScrollView.leadingAnchor constraintEqualToAnchor:bottomPanel.leadingAnchor constant:10],
        [self.bottomSplitScrollView.trailingAnchor constraintEqualToAnchor:bottomPanel.trailingAnchor constant:-10],
        [self.bottomSplitScrollView.bottomAnchor constraintEqualToAnchor:bottomPanel.bottomAnchor constant:-10],
        [self.bottomSplitStack.topAnchor constraintEqualToAnchor:self.bottomSplitScrollView.contentLayoutGuide.topAnchor],
        [self.bottomSplitStack.leadingAnchor constraintEqualToAnchor:self.bottomSplitScrollView.frameLayoutGuide.leadingAnchor],
        [self.bottomSplitStack.trailingAnchor constraintEqualToAnchor:self.bottomSplitScrollView.frameLayoutGuide.trailingAnchor],
        [self.bottomSplitStack.bottomAnchor constraintEqualToAnchor:self.bottomSplitScrollView.contentLayoutGuide.bottomAnchor],
    ]];
}

#pragma mark - Data & UI Sync

- (void)loadInitialData {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchTranslationLanguagesWithCompletion:^(NSArray<AITranslateLanguageOption *> *languages) {
        weakSelf.languages = languages;
        [weakSelf updateSetupUI];
        [weakSelf updateConversationUI];
    }];
    [[AITranslateService sharedInstance] fetchDevicesWithCompletion:^(NSArray<ThingSmartDeviceModel *> *devices) {
        weakSelf.devices = devices;
        weakSelf.selectedDevice = [weakSelf resolvedEarphoneDevice];
        [weakSelf updateSetupUI];
    }];
}

- (void)updateSetupUI {
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];

    for (UIButton *b in self.modeButtons) {
        b.tintColor = (b.tag == self.selectedMode) ? brandBlue : ink;
    }
    self.modePillLeadingConstraint.constant = 3 + self.selectedMode * 64.0;
    [UIView animateWithDuration:0.20 animations:^{
        [self.setupContainer layoutIfNeeded];
    }];

    self.setupTopLangLabel.text = [self displayNameForLanguageCode:self.leftLanguage];
    self.setupBottomLangLabel.text = [self displayNameForLanguageCode:self.rightLanguage];

    BOOL needsEarphone = (self.selectedMode != AITF2FModePhone);
    ThingSmartDeviceModel *earphone = needsEarphone ? [self resolvedEarphoneDevice] : nil;
    if (needsEarphone) {
        self.selectedDevice = earphone;
    }
    BOOL hasEarphone = !needsEarphone || (earphone != nil);
    BOOL isOnline = !needsEarphone || [self isEarphoneDeviceOnline:earphone];

    if (self.selectedMode == AITF2FModePhone) {
        self.modeTitleLabel.text = @"手机模式";
        self.modeDescLabel.text = @"无需耳机 — 翻译直接通过手机扬声器播放";
        self.setupTopIcon.hidden = YES;
        self.setupBottomIcon.hidden = YES;
        self.setupTopTitle.text = @"朋友语言";
        self.setupBottomTitle.text = @"我的语言";
    } else if (self.selectedMode == AITF2FModeEarphoneShare) {
        self.modeTitleLabel.text = @"耳机共享";
        self.modeDescLabel.text = @"与朋友分享一个耳塞，聆听翻译内容。";
        self.setupTopIcon.hidden = YES;
        self.setupBottomIcon.hidden = YES;
        self.setupTopTitle.text = @"朋友语言";
        self.setupBottomTitle.text = @"我的语言";
    } else {
        self.modeTitleLabel.text = @"耳机-手机模式";
        self.modeDescLabel.text = @"一个人使用手机，一个人使用耳机，实现两个人面对面互相翻译功能";
        self.setupTopIcon.hidden = NO;
        self.setupBottomIcon.hidden = NO;
        self.setupTopTitle.text = @"手机";
        self.setupBottomTitle.text = @"耳机";
    }

    if (needsEarphone && earphone) {
        NSString *name = earphone.name.length > 0 ? earphone.name : earphone.devId;
        [self.deviceSwitchButton setTitle:name forState:UIControlStateNormal];
        self.deviceSwitchButton.hidden = NO;
    } else {
        self.deviceSwitchButton.hidden = YES;
    }

    self.setupMicButton.hidden = !hasEarphone;
    self.setupMicButton.alpha = isOnline ? 1.0 : 0.25;
    self.noDeviceHintLabel.hidden = hasEarphone;
    self.addDeviceButton.hidden = hasEarphone;
}

- (void)updateConversationUI {
    UIColor *greenAccent = [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *softPill = [UIColor colorWithRed:0xEB/255.0 green:0xF0/255.0 blue:0xF7/255.0 alpha:1.0];

    [self.convLeftLangBtn setTitle:[self displayNameForLanguageCode:self.leftLanguage] forState:UIControlStateNormal];
    [self.convRightLangBtn setTitle:[self displayNameForLanguageCode:self.rightLanguage] forState:UIControlStateNormal];

    BOOL supportsAutoDetect = ![self isCurrentEarphonePro] && (self.selectedMode != AITF2FModeEarphoneAndPhone);
    UIImageSymbolConfiguration *centerCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold];
    if (supportsAutoDetect) {
        [self.convAutoBtn setImage:[UIImage systemImageNamed:@"sparkle" withConfiguration:centerCfg] forState:UIControlStateNormal];
        self.convAutoBtn.backgroundColor = self.autoRecognize
            ? brandBlue
            : [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
        self.convAutoBtn.tintColor = UIColor.whiteColor;
    } else {
        UIImageSymbolConfiguration *swapCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        [self.convAutoBtn setImage:[UIImage systemImageNamed:@"arrow.left.arrow.right" withConfiguration:swapCfg] forState:UIControlStateNormal];
        self.convAutoBtn.backgroundColor = [self isCurrentEarphonePro] ? UIColor.clearColor : softPill;
        self.convAutoBtn.tintColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    }

    BOOL isPro = [self isCurrentEarphonePro];
    self.convLeftMicBtn.hidden = isPro;
    self.convRightMicBtn.hidden = isPro;
    self.proActionRow.hidden = !isPro;

    if (isPro) {
        UIColor *proRed = [UIColor colorWithRed:0xFF/255.0 green:0x4A/255.0 blue:0x4A/255.0 alpha:1.0];
        UIImageSymbolConfiguration *proCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightBold];
        self.proToggleButton.enabled = !self.operationPending;
        self.proToggleButton.alpha = self.operationPending ? 0.6 : 1.0;

        self.proToggleButton.layer.borderWidth = 2.0;
        self.proToggleButton.layer.borderColor = proRed.CGColor;
        self.proToggleButton.tintColor = proRed;

        if (self.recordState == ThingAudioRecordStateOngoing) {
            self.proToggleButton.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF2/255.0 blue:0xF2/255.0 alpha:1.0];
            self.proRecordDotView.hidden = YES;
            [self.proToggleButton setImage:[UIImage systemImageNamed:@"pause.fill" withConfiguration:proCfg] forState:UIControlStateNormal];
        } else if (self.recordState == ThingAudioRecordStatePaused) {
            self.proToggleButton.backgroundColor = UIColor.whiteColor;
            self.proRecordDotView.hidden = YES;
            [self.proToggleButton setImage:[UIImage systemImageNamed:@"play.fill" withConfiguration:proCfg] forState:UIControlStateNormal];
        } else {
            self.proToggleButton.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF2/255.0 blue:0xF2/255.0 alpha:1.0];
            self.proRecordDotView.hidden = NO;
            [self.proToggleButton setImage:nil forState:UIControlStateNormal];
        }

        BOOL canFinish = (self.recordState == ThingAudioRecordStateOngoing ||
                          self.recordState == ThingAudioRecordStatePaused ||
                          self.activeDeviceId.length > 0 ||
                          self.bubbles.count > 0);
        self.proFinishButton.enabled = !self.operationPending;
        self.proFinishButton.alpha = canFinish ? 1.0 : 0.85;
    } else {
        BOOL leftActive = (self.recordState == ThingAudioRecordStateOngoing && self.activeSpeaker == 0);
        BOOL rightActive = (self.recordState == ThingAudioRecordStateOngoing && self.activeSpeaker == 1);

        self.convLeftMicBtn.backgroundColor = leftActive ? greenAccent : softPill;
        self.convLeftMicBtn.tintColor = leftActive ? UIColor.whiteColor : greenAccent;
        self.convRightMicBtn.backgroundColor = rightActive ? brandBlue : softPill;
        self.convRightMicBtn.tintColor = rightActive ? UIColor.whiteColor : brandBlue;
    }

    [self.miniEqualizerView setAnimating:(self.recordState == ThingAudioRecordStateOngoing)];

    UIImageSymbolConfiguration *spCfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
    [self.splitToggleButton setImage:[UIImage systemImageNamed:(self.splitScreenFlipped ? @"rectangle.split.2x1.fill" : @"rectangle.split.2x1") withConfiguration:spCfg]
                            forState:UIControlStateNormal];
    self.splitToggleButton.tintColor = self.splitScreenFlipped ? brandBlue : [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];

    self.setupContainer.hidden = self.inConversation;
    self.conversationContainer.hidden = !self.inConversation;
}

#pragma mark - Actions

- (BOOL)hasActiveConversationTask {
    return (self.recordState == ThingAudioRecordStateOngoing ||
            self.recordState == ThingAudioRecordStatePaused ||
            self.operationPending ||
            self.activeDeviceId.length > 0 ||
            self.bubbles.count > 0);
}

- (void)handleBackTapped {
    if (self.inConversation && [self hasActiveConversationTask]) {
        __weak typeof(self) weakSelf = self;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"结束对话翻译"
                                                                       message:@"退出将结束当前对话翻译任务，是否确认退出？"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"结束并退出" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            (void)action;
            [weakSelf finishAndExitConversation];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    if (self.inConversation) {
        [self finishAndExitConversation];
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)finishAndExitConversation {
    [self stopAllSessions];
    self.activeSpeaker = -1;
    self.operationPending = NO;
    self.recordState = ThingAudioRecordStateFinish;
    [self updateConversationUI];
    if (self.navigationController && self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)modeButtonTapped:(UIButton *)sender {
    [AITranslateStyle triggerLightHaptic];
    self.selectedMode = (AITF2FMode)sender.tag;
    [self updateSetupUI];
}

- (void)enterConversationTapped {
    [AITranslateStyle triggerLightHaptic];
    if (self.selectedMode != AITF2FModePhone) {
        ThingSmartDeviceModel *ear = [self resolvedEarphoneDevice];
        if (!ear) {
            [AITranslateStyle showToastInView:self.view message:@"未检测到符合要求的耳机，请先添加"];
            return;
        }
        if (![self isEarphoneDeviceOnline:ear]) {
            [AITranslateStyle showToastInView:self.view message:@"设备离线，请先连接耳机"];
            return;
        }
    }
    self.inConversation = YES;
    self.elapsedMs = 0;
    self.convTimerLabel.text = @"00:00:00";
    [self updateConversationUI];
}

- (void)showEarphonePicker {
    [AITranslateStyle triggerLightHaptic];
    NSArray<ThingSmartDeviceModel *> *earphones = [self compatibleEarphoneDevices];
    if (earphones.count == 0) {
        [self addDeviceTapped];
        return;
    }
    ThingSmartDeviceModel *current = [self resolvedEarphoneDevice];
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray arrayWithCapacity:earphones.count + 1];
    __weak typeof(self) weakSelf = self;
    for (ThingSmartDeviceModel *d in earphones) {
        BOOL online = [self isEarphoneDeviceOnline:d];
        NSString *type = [self productTypeForDevice:d];
        NSString *typeText = [self productTypeDisplayNameForType:type];
        NSString *subtitle = online ? [NSString stringWithFormat:@"在线 · %@", typeText]
                                    : [NSString stringWithFormat:@"离线 · %@", typeText];
        BOOL selected = [current.devId isEqualToString:d.devId];
        AINativeSelectionItem *item = [AINativeSelectionItem itemWithTitle:(d.name.length > 0 ? d.name : d.devId)
                                                                  subtitle:subtitle
                                                                  iconName:@"airpodspro"
                                                                  selected:selected
                                                                   handler:^{
            weakSelf.selectedDevice = d;
            if (d.devId.length > 0) {
                [[NSUserDefaults standardUserDefaults] setObject:d.devId forKey:@"ait_ftf_cached_dev_id"];
            }
            [weakSelf updateSetupUI];
        }];
        item.disabled = !online;
        item.iconColor = online
            ? [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
            : [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
        [items addObject:item];
    }
    [items addObject:[AINativeSelectionItem accentActionWithTitle:@"+ 添加耳机设备" handler:^{
        [weakSelf addDeviceTapped];
    }]];
    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"选择耳机设备"
                                                  subtitle:@"仅显示支持对话翻译的耳机品类（已过滤录音卡等非耳机设备）"
                                                     items:items];
}

- (void)addDeviceTapped {
    [AITranslateStyle triggerLightHaptic];
    // Switch to the "我的" tab where pairing / device list live, or prompt cleanly
    if (self.tabBarController && self.tabBarController.viewControllers.count >= 4) {
        self.tabBarController.selectedIndex = 3;
    } else {
        [AITranslateStyle showToastInView:self.view message:@"请前往「我的 → 添加设备 / 配网」连接支持的耳机"];
    }
}

- (void)toggleSplitScreen {
    [AITranslateStyle triggerLightHaptic];
    self.splitScreenFlipped = !self.splitScreenFlipped;
    self.unifiedContainer.hidden = self.splitScreenFlipped;
    self.splitContainer.hidden = !self.splitScreenFlipped;
    [self rebuildConversationViews];
    [self updateConversationUI];
}

- (void)toggleAutoRecognize {
    [AITranslateStyle triggerLightHaptic];
    BOOL supportsAutoDetect = ![self isCurrentEarphonePro] && (self.selectedMode != AITF2FModeEarphoneAndPhone);
    if (!supportsAutoDetect) {
        NSString *tmp = self.leftLanguage;
        self.leftLanguage = self.rightLanguage;
        self.rightLanguage = tmp;
        [AITranslateService sharedInstance].f2fLeftLang = self.leftLanguage;
        [AITranslateService sharedInstance].f2fRightLang = self.rightLanguage;
        [self updateSetupUI];
        [self updateConversationUI];
        return;
    }
    self.autoRecognize = !self.autoRecognize;
    [self updateConversationUI];
}

- (void)pickLeftLanguage {
    __weak typeof(self) weakSelf = self;
    NSString *title = (self.selectedMode == AITF2FModeEarphoneAndPhone) ? @"选择手机语言" : @"选择朋友语言";
    [AITranslateLanguagePickerViewController presentFrom:self
                                                   title:title
                                               languages:self.languages
                                            selectedCode:self.leftLanguage
                                              completion:^(AITranslateLanguageOption *selected) {
        weakSelf.leftLanguage = selected.code;
        [AITranslateService sharedInstance].f2fLeftLang = selected.code;
        [weakSelf updateSetupUI];
        [weakSelf updateConversationUI];
    }];
}

- (void)pickRightLanguage {
    __weak typeof(self) weakSelf = self;
    NSString *title = (self.selectedMode == AITF2FModeEarphoneAndPhone) ? @"选择耳机语言" : @"选择我的语言";
    [AITranslateLanguagePickerViewController presentFrom:self
                                                   title:title
                                               languages:self.languages
                                            selectedCode:self.rightLanguage
                                              completion:^(AITranslateLanguageOption *selected) {
        weakSelf.rightLanguage = selected.code;
        [AITranslateService sharedInstance].f2fRightLang = selected.code;
        [weakSelf updateSetupUI];
        [weakSelf updateConversationUI];
    }];
}

#pragma mark - Dual Channel Recording

- (void)leftSpeakerTapped {
    [self handleSpeakerTap:0];
}

- (void)rightSpeakerTapped {
    [self handleSpeakerTap:1];
}

- (void)proToggleTapped {
    [self handleSpeakerTap:0];
}

- (void)proFinishTapped {
    if (self.operationPending) { return; }
    [AITranslateStyle triggerMediumHaptic];
    [self finishAndExitConversation];
}

- (void)handleSpeakerTap:(NSInteger)speaker {
    if (self.operationPending) { return; }
    [AITranslateStyle triggerMediumHaptic];

    BOOL isPro = [self isCurrentEarphonePro];
    if (self.recordState == ThingAudioRecordStateOngoing) {
        if (isPro || self.activeSpeaker == speaker) {
            [self pauseThenStartSpeaker:-1];
        } else {
            [self pauseThenStartSpeaker:speaker];
        }
        return;
    }
    if (isPro && self.recordState == ThingAudioRecordStatePaused && self.activeDeviceId.length > 0) {
        [self resumeCurrentSpeaker];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] requestMicrophonePermissionWithCompletion:^(BOOL granted) {
        if (!granted) {
            [AITranslateStyle showToastInView:weakSelf.view message:@"请在系统设置中开启麦克风权限"];
            return;
        }
        [weakSelf startSpeaker:speaker];
    }];
}

- (void)resumeCurrentSpeaker {
    NSString *devId = self.activeDeviceId;
    if (devId.length == 0) { return; }
    self.operationPending = YES;
    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] resumeRecordingWithDeviceId:devId success:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.endingSession) { return; }
        self.operationPending = NO;
        self.recordState = ThingAudioRecordStateOngoing;
        [self startTimer];
        [self updateConversationUI];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.operationPending = NO;
        [self updateConversationUI];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"恢复失败"];
    }];
}

- (void)pauseThenStartSpeaker:(NSInteger)nextSpeaker {
    NSString *devId = self.activeDeviceId;
    if (devId.length == 0) { return; }
    self.operationPending = YES;
    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] pauseRecordingWithDeviceId:devId success:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.endingSession) { return; }
        self.operationPending = NO;
        self.recordState = ThingAudioRecordStatePaused;
        self.activeSpeaker = -1;
        [self stopTimer];
        [self updateConversationUI];
        if (nextSpeaker >= 0) {
            [self startSpeaker:nextSpeaker];
        }
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.operationPending = NO;
        [self updateConversationUI];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"暂停失败"];
    }];
}

- (void)startSpeaker:(NSInteger)speaker {
    [self stopTTSPlayback];
    BOOL isPhoneMode = (self.selectedMode == AITF2FModePhone);
    ThingSmartDeviceModel *earphone = isPhoneMode ? nil : [self resolvedEarphoneDevice];
    NSString *devId = isPhoneMode ? AITranslatePhoneDeviceId : (earphone.devId ?: @"");
    if (!isPhoneMode && devId.length == 0) {
        [AITranslateStyle showToastInView:self.view message:@"未检测到符合要求的耳机，请先添加"];
        return;
    }

    NSString *devType = isPhoneMode ? @"phone" : [self productTypeForDevice:earphone];
    BOOL isPro = [devType isEqualToString:@"pro_version"];
    BOOL isEntryOrOs = [devType isEqualToString:@"entry_version"] || [devType isEqualToString:@"os_buds"];
    BOOL isPhoneEar = (self.selectedMode == AITF2FModeEarphoneAndPhone && !isPhoneMode);
    BOOL isEntryPhoneEar = isPhoneEar && isEntryOrOs;
    BOOL isOpusCelt = isPhoneMode ? NO : [self isOpusCeltForDevice:earphone];

    // Align with AITranslate Recording/index.tsx: entry phone-ear allows phone side (speaker 0) offline.
    BOOL allowOfflinePhoneSide = isEntryPhoneEar && speaker == 0;
    if (!isPhoneMode && ![self isEarphoneDeviceOnline:earphone] && !allowOfflinePhoneSide) {
        [AITranslateStyle showToastInView:self.view message:@"设备离线，请先连接耳机"];
        return;
    }

    [self bindListenerToDeviceId:devId];

    self.operationPending = YES;
    self.activeSpeaker = speaker;
    self.activeDeviceId = devId;
    self.turnSequence += 1;
    self.currentTurnKey = [NSString stringWithFormat:@"f2f-%ld-%ld", (long)self.turnSequence, (long)speaker];
    [self updateConversationUI];

    // Align recordType / audioSourceList / ttsConfigList strictly with AITranslate Recording/index.tsx + utils/recording.ts.
    ThingAudioRecordType recordType;
    NSArray<NSNumber *> *audioSourceList;
    if (isPhoneEar) {
        recordType = ThingAudioRecordTypePhoneAndBluetoothBudsMode; // 6
        if (isPro) {
            audioSourceList = @[@(ThingSystemMic16KMono), @(ThingEarPhonePro16KMono)]; // [1, 20] -> ThingPhoneAndProBudsRecordTask
        } else if (speaker == 0) {
            audioSourceList = @[@(ThingSystemMic16KMono)]; // [1] phone side -> ThingPhoneAndEntryBudsRecordTask
        } else {
            audioSourceList = @[@(ThingSystemBlueTooth16KMono)]; // [0] earphone side -> ThingPhoneAndEntryBudsRecordTask
        }
    } else if (isPro) {
        recordType = ThingAudioRecordTypeSimultaneousInterpretation; // 2 (RecordType.FaceToFacePro)
        audioSourceList = @[@(ThingEarPhoneProDouble16KMono)]; // [23] (AudioSource.proFaceToface)
    } else if (isEntryOrOs) {
        recordType = ThingAudioRecordTypeFaceToFace; // 3
        audioSourceList = @[@(ThingSystemBlueTooth16KMono)]; // [0] (AudioSource.entry)
    } else {
        recordType = ThingAudioRecordTypeFaceToFace; // 3
        audioSourceList = @[@(ThingSystemMic16KMono)]; // [1] (AudioSource.phone)
    }

    ThingAudioRecordConfig *config = [[ThingAudioRecordConfig alloc] init];
    config.saveDataWhenError = YES;
    config.recordType = recordType;
    config.businessType = ThingAudioBusinessTypeTranslate;
    config.controlTimeout = 5;
    config.dataTimeout = 10;
    config.transferType = ThingAudioRecordTransferTypeRealTime;
    config.audioSource = (ThingAudioSource)audioSourceList.lastObject.unsignedIntegerValue;
    config.audioSourceList = audioSourceList;
    config.needAsr = YES;
    config.needTranslate = YES;
    config.needAutoRecognize = (isPro || isPhoneEar) ? NO : self.autoRecognize;
    config.needTTS = self.ttsEnabled;
    config.ttsPlaybackMode = @(self.ttsPlaybackMode);
    config.ttsEncode = isOpusCelt ? 1 : 0; // Matches Recording/index.tsx legacy top-level ttsEncode.
    config.originalLanguage = isPro ? self.leftLanguage : (speaker == 0 ? self.leftLanguage : self.rightLanguage);
    config.targetLanguage = isPro ? self.rightLanguage : (speaker == 0 ? self.rightLanguage : self.leftLanguage);
    if (!isPro) {
        config.f2fChannel = (int)speaker;
    }

    if (config.needTTS) {
        ThingAudioTTSEncode ttsEnc = isOpusCelt
            ? ThingAudioTTSEncode_OPUS_CELT
            : (isPro ? ThingAudioTTSEncode_OPUS_SILK : ThingAudioTTSEncode_DEFAULT);
        NSString *ttsDevId = (isEntryOrOs || isPhoneMode) ? @"" : devId;
        NSMutableArray<ThingAudioTTSConfig *> *ttsConfigs = [NSMutableArray arrayWithCapacity:audioSourceList.count];
        for (NSNumber *srcNum in audioSourceList) {
            ThingAudioSource src = (ThingAudioSource)srcNum.unsignedIntegerValue;
            ThingAudioTTSOutput output = ThingAudioTTSOutput_DEVICE;
            if (src == ThingSystemMic16KMono) {
                output = isPhoneEar
                    ? (isPro ? ThingAudioTTSOutput_DEVICE : ThingAudioTTSOutput_SYSTEM_BLUETOOTH)
                    : ThingAudioTTSOutput_SYSTEM_MIC;
            } else if (src == ThingSystemBlueTooth16KMono) {
                output = isPhoneEar ? ThingAudioTTSOutput_SYSTEM_MIC : ThingAudioTTSOutput_SYSTEM_BLUETOOTH;
            } else if (src == ThingEarPhonePro16KMono) {
                output = isPhoneEar ? ThingAudioTTSOutput_SYSTEM_MIC : ThingAudioTTSOutput_DEVICE;
            }
            ThingAudioTTSConfig *itemCfg = [[ThingAudioTTSConfig alloc] initTtsConfigWith:output
                                                                                   encode:ttsEnc
                                                                                  channel:ThingAudioTTSOutputChannel_DEFAULT
                                                                                 deviceId:ttsDevId];
            [ttsConfigs addObject:itemCfg];
        }
        config.ttsConfig = ttsConfigs.lastObject;
        config.ttsConfigList = [ttsConfigs copy];
    }
    config.audio3AConfig = [ThingAudio3AConfig optimalConfigForSupportTTS:config.needTTS];

    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] startRecordingWithDeviceId:devId config:config success:^(ThingAudioRecordObject *task) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.endingSession) { return; }
        self.operationPending = NO;
        self.recordState = ThingAudioRecordStateOngoing;
        self.activeDeviceId = task.deviceId.length > 0 ? task.deviceId : devId;
        if (task.recordId.length > 0) { self.lastRecordId = task.recordId; }
        [self startTimer];
        [self updateConversationUI];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.operationPending = NO;
        self.activeSpeaker = -1;
        [self updateConversationUI];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"启动对话失败"];
    }];
}

- (void)stopAllSessions {
    if (self.endingSession) { return; }
    self.endingSession = YES;
    [self stopTimer];
    [self stopTTSPlayback];
    [self.miniEqualizerView setAnimating:NO];

    NSMutableSet<NSString *> *deviceIds = [NSMutableSet setWithSet:self.boundDeviceIds];
    if (self.activeDeviceId.length > 0) {
        [deviceIds addObject:self.activeDeviceId];
    }
    for (NSString *devId in deviceIds) {
        [[NativeAudioService sharedInstance] stopRecordingWithDeviceId:devId success:nil failure:nil];
    }
    self.activeDeviceId = nil;
}

- (void)startTimer {
    if (self.durationTimer) { return; }
    __weak typeof(self) weakSelf = self;
    self.durationTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        (void)timer;
        if (!weakSelf || weakSelf.recordState != ThingAudioRecordStateOngoing) { return; }
        weakSelf.elapsedMs += 1000;
        weakSelf.convTimerLabel.text = [weakSelf formatFullTimerMs:weakSelf.elapsedMs];
    }];
}

- (void)stopTimer {
    [self.durationTimer invalidate];
    self.durationTimer = nil;
}

#pragma mark - Listener

- (void)bindListenerToDeviceId:(NSString *)deviceId {
    if (deviceId.length == 0 || [self.boundDeviceIds containsObject:deviceId]) { return; }
    [[NativeAudioService sharedInstance] addRecordListener:self deviceId:deviceId];
    [self.boundDeviceIds addObject:deviceId];
}

- (void)unbindAllListeners {
    for (NSString *devId in self.boundDeviceIds) {
        [[NativeAudioService sharedInstance] removeRecordListener:self deviceId:devId];
    }
    [self.boundDeviceIds removeAllObjects];
}

- (void)record:(NSString *)deviceId didUpdateStatus:(ThingAudioRecordStatus *)status {
    (void)deviceId;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.endingSession) { return; }
        self.recordState = status.state;
        self.operationPending = status.isStarting || status.isPausing || status.isStoping;
        if (status.state == ThingAudioRecordStateOngoing) {
            [self startTimer];
        } else if (status.state == ThingAudioRecordStatePaused || status.state == ThingAudioRecordStateFinish) {
            [self stopTimer];
            self.activeSpeaker = -1;
        }
        [self updateConversationUI];
    });
}

- (void)record:(NSString *)deviceId didFinishWithError:(NSError *)error {
    (void)deviceId;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.operationPending = NO;
        self.recordState = ThingAudioRecordStateFinish;
        self.activeSpeaker = -1;
        [self stopTimer];
        [self updateConversationUI];
        if (error) {
            [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"对话异常结束"];
        }
    });
}

- (void)record:(NSString *)deviceId onProcessResult:(ThingAudioRecordProcessResult *)result {
    NSLog(@"[AITranslateF2F] process dev=%@ phase=%ld status=%ld asrId=%lld req=%@ text=%@ trans=%@ err=%@",
          deviceId ?: @"-", (long)result.phase, (long)result.status, result.asrId,
          result.requestId ?: @"-", result.text ?: @"-", result.translateText ?: @"-",
          result.error.localizedDescription ?: @"none");
    dispatch_async(dispatch_get_main_queue(), ^{
        if (result.recordId.length > 0) { self.lastRecordId = result.recordId; }
        if (result.error) {
            [AITranslateStyle showToastInView:self.view message:[NSString stringWithFormat:@"对话翻译异常（%ld）：%@", (long)result.error.code, result.error.localizedDescription ?: @"请稍后重试"]];
            return;
        }
        if (result.text.length == 0 && result.translateText.length == 0) { return; }

        NSString *resKey = result.requestId.length > 0
            ? [NSString stringWithFormat:@"%@-%d", result.requestId, result.channel]
            : (result.asrId != 0 ? [NSString stringWithFormat:@"%lld-%d", result.asrId, result.channel] : (self.currentTurnKey ?: @"default"));
        NSString *mapped = self.bubbleKeyByResultKey[resKey];
        NSInteger speaker = (result.channel == 0 || result.channel == 1) ? result.channel : (self.activeSpeaker >= 0 ? self.activeSpeaker : 0);
        if (!mapped) {
            mapped = self.activeBubbleKeyBySpeaker[@(speaker)] ?: resKey;
            self.bubbleKeyByResultKey[resKey] = mapped;
            self.activeBubbleKeyBySpeaker[@(speaker)] = mapped;
        }

        AITF2FBubbleModel *model = self.bubbleByKey[mapped];
        if (!model) {
            model = [[AITF2FBubbleModel alloc] init];
            model.key = mapped;
            model.speaker = speaker;
            model.originText = @"";
            model.translatedText = @"";
            self.bubbleByKey[mapped] = model;
            [self.bubbles addObject:model];
        }
        if (result.recordId.length > 0) { model.recordId = result.recordId; }
        if (result.requestId.length > 0) { model.requestId = result.requestId; }
        if (result.asrId > 0) { model.asrId = result.asrId; }
        model.channel = result.channel;
        if (result.text.length > 0) { model.originText = result.text; }
        if (result.translateText.length > 0) { model.translatedText = result.translateText; }

        if (result.status == ThingAudioRecordProcessStatusEnd || result.status == ThingAudioRecordProcessStatusCancel) {
            if ([self.activeBubbleKeyBySpeaker[@(speaker)] isEqualToString:mapped]) {
                [self.activeBubbleKeyBySpeaker removeObjectForKey:@(speaker)];
            }
        }
        [self rebuildConversationViews];
    });
}

#pragma mark - Bubble Rendering

- (void)rebuildConversationViews {
    for (UIStackView *stack in @[self.unifiedStack, self.topSplitStack, self.bottomSplitStack]) {
        for (UIView *sub in stack.arrangedSubviews) {
            [stack removeArrangedSubview:sub];
            [sub removeFromSuperview];
        }
    }
    for (AITF2FBubbleModel *m in self.bubbles) {
        [self.unifiedStack addArrangedSubview:[self buildBubbleRowForModel:m compact:NO]];
        UIView *splitBubble = [self buildBubbleRowForModel:m compact:YES];
        if (m.speaker == 0) {
            [self.topSplitStack addArrangedSubview:splitBubble];
        } else {
            [self.bottomSplitStack addArrangedSubview:splitBubble];
        }
    }
    [self scrollToBottom:self.unifiedScrollView];
    [self scrollToBottom:self.topSplitScrollView];
    [self scrollToBottom:self.bottomSplitScrollView];
}

- (UIView *)buildBubbleRowForModel:(AITF2FBubbleModel *)m compact:(BOOL)compact {
    UIColor *accent = m.speaker == 0
        ? [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0]
        : [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIView *bubble = [[UIView alloc] init];
    bubble.backgroundColor = [accent colorWithAlphaComponent:0.10];
    bubble.layer.cornerRadius = 14;
    bubble.layer.cornerCurve = kCACornerCurveContinuous;

    UILabel *origin = [[UILabel alloc] init];
    origin.text = m.originText.length > 0 ? m.originText : @"识别中…";
    origin.font = [UIFont systemFontOfSize:compact ? 14 : 15 weight:UIFontWeightMedium];
    origin.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    origin.numberOfLines = 0;

    UILabel *trans = [[UILabel alloc] init];
    trans.text = m.translatedText.length > 0 ? m.translatedText : @"翻译中…";
    trans.font = [UIFont systemFontOfSize:compact ? 14 : 15 weight:UIFontWeightRegular];
    trans.textColor = accent;
    trans.numberOfLines = 0;

    UIButton *ttsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
    BOOL isPlaying = [self.playingBubbleKey isEqualToString:m.key];
    [ttsBtn setImage:[UIImage systemImageNamed:(isPlaying ? @"stop.fill" : @"speaker.wave.2.fill") withConfiguration:symCfg] forState:UIControlStateNormal];
    ttsBtn.tintColor = accent;
    __weak typeof(self) weakSelf = self;
    [ttsBtn addAction:[UIAction actionWithHandler:^(__kindof UIAction * _Nonnull action) {
        (void)action;
        [weakSelf playTTSForBubble:m];
    }] forControlEvents:UIControlEventTouchUpInside];
    [ttsBtn.widthAnchor constraintEqualToConstant:28].active = YES;
    [ttsBtn.heightAnchor constraintEqualToConstant:28].active = YES;

    UIStackView *transRow = [[UIStackView alloc] initWithArrangedSubviews:@[trans, ttsBtn]];
    transRow.axis = UILayoutConstraintAxisHorizontal;
    transRow.alignment = UIStackViewAlignmentTop;
    transRow.spacing = 6;

    UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:@[origin, transRow]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.spacing = 5;
    texts.translatesAutoresizingMaskIntoConstraints = NO;
    [bubble addSubview:texts];
    [NSLayoutConstraint activateConstraints:@[
        [texts.topAnchor constraintEqualToAnchor:bubble.topAnchor constant:10],
        [texts.leadingAnchor constraintEqualToAnchor:bubble.leadingAnchor constant:12],
        [texts.trailingAnchor constraintEqualToAnchor:bubble.trailingAnchor constant:-10],
        [texts.bottomAnchor constraintEqualToAnchor:bubble.bottomAnchor constant:-10],
    ]];

    if (compact) { return bubble; }

    UIView *spacer = [[UIView alloc] init];
    UIStackView *row = m.speaker == 0
        ? [[UIStackView alloc] initWithArrangedSubviews:@[bubble, spacer]]
        : [[UIStackView alloc] initWithArrangedSubviews:@[spacer, bubble]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 36;
    [bubble.widthAnchor constraintLessThanOrEqualToAnchor:row.widthAnchor multiplier:0.84].active = YES;
    return row;
}

- (void)scrollToBottom:(UIScrollView *)scrollView {
    [scrollView layoutIfNeeded];
    CGFloat maxOffset = MAX(0, scrollView.contentSize.height - scrollView.bounds.size.height);
    if (maxOffset > 0) {
        [scrollView setContentOffset:CGPointMake(0, maxOffset) animated:YES];
    }
}

#pragma mark - Per-Bubble TTS Replay

- (void)playTTSForBubble:(AITF2FBubbleModel *)bubble {
    if ([self.playingBubbleKey isEqualToString:bubble.key]) {
        [self stopTTSPlayback];
        return;
    }
    if (bubble.recordId.length == 0) {
        [AITranslateStyle showToastInView:self.view message:@"暂无 TTS 缓存"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] fetchTTSSentencesWithRecordId:bubble.recordId success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
        for (ThingAudioRecordAsrResult *s in list) {
            if ((bubble.asrId > 0 && s.asrId == bubble.asrId) ||
                (bubble.requestId.length > 0 && [s.requestId isEqualToString:bubble.requestId])) {
                if (s.ttsPath.length > 0 && [[NSFileManager defaultManager] isReadableFileAtPath:s.ttsPath]) {
                    [weakSelf startPlayerWithPath:s.ttsPath bubbleKey:bubble.key];
                    return;
                }
            }
        }
        [AITranslateStyle showToastInView:weakSelf.view message:@"未找到该句 TTS 缓存，请确认已开启缓存模式"];
    } failure:^(NSError *error) {
        [AITranslateStyle showToastInView:weakSelf.view message:error.localizedDescription ?: @"读取 TTS 失败"];
    }];
}

- (void)startPlayerWithPath:(NSString *)path bubbleKey:(NSString *)key {
    [self stopTTSPlayback];
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:nil];
    if (!player) { return; }
    player.delegate = self;
    self.ttsPlayer = player;
    self.playingBubbleKey = key;
    [player play];
    [self rebuildConversationViews];
}

- (void)stopTTSPlayback {
    [self.ttsPlayer stop];
    self.ttsPlayer = nil;
    self.playingBubbleKey = nil;
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)flag;
    if (player == self.ttsPlayer) {
        [self stopTTSPlayback];
        [self rebuildConversationViews];
    }
}

@end

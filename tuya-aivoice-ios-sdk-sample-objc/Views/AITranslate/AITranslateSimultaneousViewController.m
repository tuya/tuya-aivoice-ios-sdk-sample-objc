//
//  AITranslateSimultaneousViewController.m
//  AIVoiceDemo
//
//  High-fidelity Simultaneous Interpretation page matching the mini-app:
//  clean off-white canvas, "<  同声传译" header (no live-share QR button),
//  full-height white card with mini gradient equalizer + 00:00:00 timer +
//  typing dots, bottom-left "中文（简体） → 英语 ⇕" pair picker, bottom-right
//  TTS mute/unmute icon, and clean 3-button dock defaulting to phone mic.
//

#import "AITranslateSimultaneousViewController.h"
#import "AINativeSelectionPopup.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "AITranslateComponents.h"
#import "NativeAudioService.h"
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>

@interface AITSimSegment : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, assign) NSInteger channel; // Call recording: 0 = 对方, 1 = 自己
@property (nonatomic, copy) NSString *originText;
@property (nonatomic, copy) NSString *translatedText;
@property (nonatomic, copy) NSString *timestamp;
@end

@implementation AITSimSegment
@end

#pragma mark - Mini Gradient Equalizer Icon

@interface AITSimMiniEqualizerView : UIView
@property (nonatomic, strong) NSArray<UIView *> *bars;
@property (nonatomic, strong, nullable) NSTimer *animTimer;
@property (nonatomic, assign) BOOL animating;
- (void)setAnimating:(BOOL)animating;
@end

@implementation AITSimMiniEqualizerView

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

#pragma mark - AITranslateSimultaneousViewController

@interface AITranslateSimultaneousViewController () <UITableViewDataSource, UITableViewDelegate, ThingAudioRecordManagerDelegate>

@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *languages;
@property (nonatomic, copy) NSString *sourceLang;
@property (nonatomic, copy) NSString *targetLang;
@property (nonatomic, assign) BOOL ttsEnabled;

@property (nonatomic, assign) ThingAudioRecordState recordState;
@property (nonatomic, assign) BOOL isStarting;
@property (nonatomic, assign) ThingAudioRecordChannel selectedChannel;
@property (nonatomic, copy, nullable) NSString *activeDeviceId;
@property (nonatomic, assign) BOOL endingSession;
@property (nonatomic, assign) BOOL isPausingForError;
@property (nonatomic, assign) BOOL userScrolledUp;
@property (nonatomic, strong, nullable) NSTimer *durationTimer;
@property (nonatomic, assign) long elapsedMs;

@property (nonatomic, strong) NSMutableArray<AITSimSegment *> *segments;
@property (nonatomic, strong) NSMutableDictionary<NSString *, AITSimSegment *> *segmentByKey;

// UI
@property (nonatomic, strong) UIView *contentCard;
@property (nonatomic, strong) AITSimMiniEqualizerView *miniEqualizerView;
@property (nonatomic, strong) UILabel *inlineTimerLabel;
@property (nonatomic, strong) UIView *listeningDotsView;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIButton *jumpBottomButton;
@property (nonatomic, strong) UIButton *sourceLanguageBtn;
@property (nonatomic, strong) UIButton *targetLanguageBtn;
@property (nonatomic, strong) UIButton *ttsMuteButton;

@property (nonatomic, strong) UIButton *sourceSwitchButton;
@property (nonatomic, strong) UIButton *centerControlButton;
@property (nonatomic, strong) UIButton *finishButton;

@end

@implementation AITranslateSimultaneousViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];

    AITranslateService *svc = [AITranslateService sharedInstance];
    self.sourceLang = svc.simSourceLang.length > 0 ? svc.simSourceLang : @"zh";
    self.targetLang = svc.simTargetLang.length > 0 ? svc.simTargetLang : @"en";
    self.languages = [svc fallbackLanguages];
    self.ttsEnabled = NO;
    self.selectedChannel = self.callRecordingMode ? ThingAudioRecordChannelBt : ThingAudioRecordChannelMicro;
    self.recordState = ThingAudioRecordStateUnknown;
    self.segments = [NSMutableArray array];
    self.segmentByKey = [NSMutableDictionary dictionary];

    [self setupUI];
    [self updateSourceSwitchButtonUI];
    [self updateLanguageButtonsUI];
    [self restoreExistingCallTaskIfAny];
    [self updateControls];

    __weak typeof(self) weakSelf = self;
    [svc fetchTranslationLanguagesWithCompletion:^(NSArray<AITranslateLanguageOption *> *languages) {
        weakSelf.languages = languages;
        [weakSelf updateLanguageButtonsUI];
    }];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    if (self.recordState == ThingAudioRecordStateOngoing) {
        [self startTimer];
        [self.miniEqualizerView setAnimating:YES];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self.miniEqualizerView setAnimating:NO];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    BOOL popped = self.navigationController && ![self.navigationController.viewControllers containsObject:self];
    BOOL dismissed = self.isBeingDismissed || self.navigationController.isBeingDismissed;
    if ((popped || dismissed) && !self.endingSession) {
        [self stopSession];
    }
}

- (void)dealloc {
    [self stopTimer];
    [self.miniEqualizerView setAnimating:NO];
    if (self.activeDeviceId.length > 0) {
        [[NativeAudioService sharedInstance] removeRecordListener:self deviceId:self.activeDeviceId];
    }
}

#pragma mark - UI

- (void)setupUI {
    UIColor *inkColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    // Custom header: "<" | "同声传译" (no live share QR button)
    UIView *navBar = [[UIView alloc] init];
    navBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:navBar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = inkColor;
    [backBtn addTarget:self action:@selector(handleDismiss) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *navTitle = [[UILabel alloc] init];
    navTitle.text = self.callRecordingMode ? @"电话录音" : @"同声传译";
    navTitle.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    navTitle.textColor = inkColor;
    navTitle.translatesAutoresizingMaskIntoConstraints = NO;

    [navBar addSubview:backBtn];
    [navBar addSubview:navTitle];

    // Bottom dock matching mini-app screenshot
    UIView *dock = [[UIView alloc] init];
    dock.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:dock];

    self.sourceSwitchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sourceSwitchButton.tintColor = inkColor;
    self.sourceSwitchButton.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    [self.sourceSwitchButton addTarget:self action:@selector(handlePickChannel) forControlEvents:UIControlEventTouchUpInside];
    self.sourceSwitchButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.centerControlButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.centerControlButton.layer.cornerRadius = 28;
    self.centerControlButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.centerControlButton addTarget:self action:@selector(primaryActionTapped) forControlEvents:UIControlEventTouchUpInside];

    self.finishButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.finishButton setTitle:@"完成" forState:UIControlStateNormal];
    [self.finishButton setTitleColor:brandBlue forState:UIControlStateNormal];
    self.finishButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [self.finishButton addTarget:self action:@selector(stopTapped) forControlEvents:UIControlEventTouchUpInside];
    self.finishButton.translatesAutoresizingMaskIntoConstraints = NO;

    [dock addSubview:self.sourceSwitchButton];
    [dock addSubview:self.centerControlButton];
    [dock addSubview:self.finishButton];

    // Full-height clean white card (equalizer + timer directly at top-left, no title row)
    self.contentCard = [[UIView alloc] init];
    self.contentCard.backgroundColor = UIColor.whiteColor;
    self.contentCard.layer.cornerRadius = 20;
    self.contentCard.layer.masksToBounds = YES;
    self.contentCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.contentCard];

    self.miniEqualizerView = [[AITSimMiniEqualizerView alloc] init];
    self.miniEqualizerView.translatesAutoresizingMaskIntoConstraints = NO;

    self.inlineTimerLabel = [[UILabel alloc] init];
    self.inlineTimerLabel.text = @"00:00:00";
    self.inlineTimerLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightSemibold];
    self.inlineTimerLabel.textColor = inkColor;
    self.inlineTimerLabel.translatesAutoresizingMaskIntoConstraints = NO;

    // 3 soft blue dots indicating active listening when waiting for transcript
    self.listeningDotsView = [[UIView alloc] init];
    self.listeningDotsView.hidden = YES;
    self.listeningDotsView.translatesAutoresizingMaskIntoConstraints = NO;
    UIStackView *dotsStack = [[UIStackView alloc] init];
    dotsStack.axis = UILayoutConstraintAxisHorizontal;
    dotsStack.spacing = 6;
    dotsStack.translatesAutoresizingMaskIntoConstraints = NO;
    NSArray<NSNumber *> *dotAlphas = @[@0.45, @0.65, @0.90];
    for (NSNumber *a in dotAlphas) {
        UIView *dot = [[UIView alloc] init];
        dot.backgroundColor = [UIColor colorWithRed:0x60/255.0 green:0x95/255.0 blue:0xF8/255.0 alpha:a.doubleValue];
        dot.layer.cornerRadius = 2.5;
        [dot.widthAnchor constraintEqualToConstant:5].active = YES;
        [dot.heightAnchor constraintEqualToConstant:5].active = YES;
        [dotsStack addArrangedSubview:dot];
    }
    [self.listeningDotsView addSubview:dotsStack];
    [NSLayoutConstraint activateConstraints:@[
        [dotsStack.leadingAnchor constraintEqualToAnchor:self.listeningDotsView.leadingAnchor],
        [dotsStack.trailingAnchor constraintEqualToAnchor:self.listeningDotsView.trailingAnchor],
        [dotsStack.topAnchor constraintEqualToAnchor:self.listeningDotsView.topAnchor],
        [dotsStack.bottomAnchor constraintEqualToAnchor:self.listeningDotsView.bottomAnchor],
    ]];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.contentInset = UIEdgeInsetsMake(4, 0, 12, 0);
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;

    self.jumpBottomButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.jumpBottomButton setTitle:@"↓ 回到底部" forState:UIControlStateNormal];
    self.jumpBottomButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    [self.jumpBottomButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.jumpBottomButton.backgroundColor = brandBlue;
    self.jumpBottomButton.layer.cornerRadius = 15;
    self.jumpBottomButton.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
    self.jumpBottomButton.hidden = YES;
    self.jumpBottomButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.jumpBottomButton addTarget:self action:@selector(jumpToBottom) forControlEvents:UIControlEventTouchUpInside];

    // Bottom bar inside card: left "中文（简体） → 英语 ⇕" | right TTS speaker icon
    UIView *bottomBar = [[UIView alloc] init];
    bottomBar.translatesAutoresizingMaskIntoConstraints = NO;

    self.sourceLanguageBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sourceLanguageBtn.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    [self.sourceLanguageBtn setTitleColor:inkColor forState:UIControlStateNormal];
    [self.sourceLanguageBtn addTarget:self action:@selector(pickSourceLanguageTapped) forControlEvents:UIControlEventTouchUpInside];
    self.sourceLanguageBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *arrowBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *arrCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightBold];
    [arrowBtn setImage:[UIImage systemImageNamed:@"arrow.right" withConfiguration:arrCfg] forState:UIControlStateNormal];
    arrowBtn.tintColor = inkColor;
    [arrowBtn addTarget:self action:@selector(swapLanguagesTapped) forControlEvents:UIControlEventTouchUpInside];
    arrowBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
    self.targetLanguageBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.targetLanguageBtn.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    [self.targetLanguageBtn setTitleColor:inkColor forState:UIControlStateNormal];
    [self.targetLanguageBtn setImage:[UIImage systemImageNamed:@"chevron.up.chevron.down" withConfiguration:chevCfg] forState:UIControlStateNormal];
    self.targetLanguageBtn.tintColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    self.targetLanguageBtn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.targetLanguageBtn.imageEdgeInsets = UIEdgeInsetsMake(0, 5, 0, -5);
    [self.targetLanguageBtn addTarget:self action:@selector(pickTargetLanguageTapped) forControlEvents:UIControlEventTouchUpInside];
    self.targetLanguageBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.ttsMuteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.ttsMuteButton addTarget:self action:@selector(toggleTTS) forControlEvents:UIControlEventTouchUpInside];
    self.ttsMuteButton.translatesAutoresizingMaskIntoConstraints = NO;

    [bottomBar addSubview:self.sourceLanguageBtn];
    [bottomBar addSubview:arrowBtn];
    [bottomBar addSubview:self.targetLanguageBtn];
    [bottomBar addSubview:self.ttsMuteButton];

    [self.contentCard addSubview:self.miniEqualizerView];
    [self.contentCard addSubview:self.inlineTimerLabel];
    [self.contentCard addSubview:self.listeningDotsView];
    [self.contentCard addSubview:self.tableView];
    [self.contentCard addSubview:self.jumpBottomButton];
    [self.contentCard addSubview:bottomBar];

    [NSLayoutConstraint activateConstraints:@[
        // Nav bar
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

        // Bottom dock
        [dock.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [dock.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [dock.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-18],
        [dock.heightAnchor constraintEqualToConstant:64],

        [self.centerControlButton.centerXAnchor constraintEqualToAnchor:dock.centerXAnchor],
        [self.centerControlButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.centerControlButton.widthAnchor constraintEqualToConstant:136],
        [self.centerControlButton.heightAnchor constraintEqualToConstant:56],

        [self.sourceSwitchButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.sourceSwitchButton.leadingAnchor constraintEqualToAnchor:dock.leadingAnchor constant:34],
        [self.sourceSwitchButton.heightAnchor constraintEqualToConstant:44],
        [self.sourceSwitchButton.widthAnchor constraintGreaterThanOrEqualToConstant:48],

        [self.finishButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.finishButton.trailingAnchor constraintEqualToAnchor:dock.trailingAnchor constant:-36],
        [self.finishButton.widthAnchor constraintGreaterThanOrEqualToConstant:48],
        [self.finishButton.heightAnchor constraintEqualToConstant:44],

        // Main white card
        [self.contentCard.topAnchor constraintEqualToAnchor:navBar.bottomAnchor constant:8],
        [self.contentCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [self.contentCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        [self.contentCard.bottomAnchor constraintEqualToAnchor:dock.topAnchor constant:-16],

        [self.miniEqualizerView.leadingAnchor constraintEqualToAnchor:self.contentCard.leadingAnchor constant:18],
        [self.miniEqualizerView.topAnchor constraintEqualToAnchor:self.contentCard.topAnchor constant:20],
        [self.miniEqualizerView.heightAnchor constraintEqualToConstant:20],

        [self.inlineTimerLabel.leadingAnchor constraintEqualToAnchor:self.miniEqualizerView.trailingAnchor constant:8],
        [self.inlineTimerLabel.centerYAnchor constraintEqualToAnchor:self.miniEqualizerView.centerYAnchor],

        [self.listeningDotsView.leadingAnchor constraintEqualToAnchor:self.contentCard.leadingAnchor constant:20],
        [self.listeningDotsView.topAnchor constraintEqualToAnchor:self.miniEqualizerView.bottomAnchor constant:14],

        [self.tableView.topAnchor constraintEqualToAnchor:self.miniEqualizerView.bottomAnchor constant:10],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.contentCard.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.contentCard.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:bottomBar.topAnchor constant:-6],

        [self.jumpBottomButton.centerXAnchor constraintEqualToAnchor:self.contentCard.centerXAnchor],
        [self.jumpBottomButton.bottomAnchor constraintEqualToAnchor:bottomBar.topAnchor constant:-10],
        [self.jumpBottomButton.heightAnchor constraintEqualToConstant:30],

        [bottomBar.leadingAnchor constraintEqualToAnchor:self.contentCard.leadingAnchor constant:16],
        [bottomBar.trailingAnchor constraintEqualToAnchor:self.contentCard.trailingAnchor constant:-12],
        [bottomBar.bottomAnchor constraintEqualToAnchor:self.contentCard.bottomAnchor constant:-12],
        [bottomBar.heightAnchor constraintEqualToConstant:38],

        [self.sourceLanguageBtn.leadingAnchor constraintEqualToAnchor:bottomBar.leadingAnchor],
        [self.sourceLanguageBtn.centerYAnchor constraintEqualToAnchor:bottomBar.centerYAnchor],

        [arrowBtn.leadingAnchor constraintEqualToAnchor:self.sourceLanguageBtn.trailingAnchor constant:4],
        [arrowBtn.centerYAnchor constraintEqualToAnchor:bottomBar.centerYAnchor],
        [arrowBtn.widthAnchor constraintEqualToConstant:22],
        [arrowBtn.heightAnchor constraintEqualToConstant:28],

        [self.targetLanguageBtn.leadingAnchor constraintEqualToAnchor:arrowBtn.trailingAnchor constant:2],
        [self.targetLanguageBtn.centerYAnchor constraintEqualToAnchor:bottomBar.centerYAnchor],
        [self.targetLanguageBtn.trailingAnchor constraintLessThanOrEqualToAnchor:self.ttsMuteButton.leadingAnchor constant:-10],

        [self.ttsMuteButton.trailingAnchor constraintEqualToAnchor:bottomBar.trailingAnchor],
        [self.ttsMuteButton.centerYAnchor constraintEqualToAnchor:bottomBar.centerYAnchor],
        [self.ttsMuteButton.widthAnchor constraintEqualToConstant:40],
        [self.ttsMuteButton.heightAnchor constraintEqualToConstant:40],
    ]];
}

#pragma mark - Controls & State

- (nullable NSDictionary *)jsonDictFromMetaValue:(nullable id)rawValue {
    if ([rawValue isKindOfClass:[NSDictionary class]]) { return (NSDictionary *)rawValue; }
    NSData *data = nil;
    if ([rawValue isKindOfClass:[NSString class]]) {
        data = [(NSString *)rawValue dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([rawValue isKindOfClass:[NSData class]]) {
        data = (NSData *)rawValue;
    }
    if (data.length == 0) { return nil; }
    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    return (!err && [obj isKindOfClass:[NSDictionary class]]) ? (NSDictionary *)obj : nil;
}

- (BOOL)isProEarphoneDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSDictionary *dict = [self jsonDictFromMetaValue:device.configMetas[@"tyabiw4jrd"]];
    id rawType = dict[@"product_type"];
    if (![rawType isKindOfClass:[NSString class]] || ![(NSString *)rawType isEqualToString:@"pro_version"]) {
        return NO;
    }
    id supportVal = device.configMetas[@"tyabim4spe"];
    return ([supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1);
}

- (BOOL)isOpusCeltForDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSDictionary *dict = [self jsonDictFromMetaValue:device.configMetas[@"tyabiw4r8f"]];
    id format = dict[@"audio_code_format"];
    return [format isKindOfClass:[NSString class]] && [(NSString *)format isEqualToString:@"opus_celt"];
}

- (BOOL)isTranslationEnabled {
    if (!self.callRecordingMode) {
        return YES;
    }
    return (self.targetLang.length > 0 && ![self.targetLang isEqualToString:self.sourceLang]);
}

- (void)restoreExistingCallTaskIfAny {
    if (!self.callRecordingMode || self.preferredDevice.devId.length == 0) { return; }
    NSString *devId = self.preferredDevice.devId;
    ThingAudioRecordObject *task = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:devId];
    if (task && task.recordType == ThingAudioRecordTypeCall &&
        (task.state == ThingAudioRecordStateOngoing || task.state == ThingAudioRecordStatePaused)) {
        self.activeDeviceId = devId;
        self.recordState = task.state;
        self.elapsedMs = task.userRecordDuration;
        self.inlineTimerLabel.text = [self formatFullTimerMs:self.elapsedMs];
        if (task.originalLanguage.length > 0) {
            self.sourceLang = task.originalLanguage;
        }
        self.targetLang = (task.needTranslate && task.targetLanguage.length > 0) ? task.targetLanguage : @"";
        self.ttsEnabled = [self isTranslationEnabled] && task.needTts;
        [[NativeAudioService sharedInstance] addRecordListener:self deviceId:devId];
        [self updateLanguageButtonsUI];
        if (task.state == ThingAudioRecordStateOngoing) {
            [self startTimer];
        }
    }
}

- (BOOL)hardwareSupportsRecording {
    if (!self.preferredDevice || !self.preferredDevice.isOnline) { return NO; }
    id supportVal = self.preferredDevice.configMetas[@"tyabim4spe"];
    return ([supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1);
}

- (NSString *)targetDeviceId {
    if (self.callRecordingMode) {
        return self.preferredDevice.devId ?: @"";
    }
    if (self.selectedChannel == ThingAudioRecordChannelMicro) {
        return AITranslatePhoneDeviceId;
    }
    if ([self hardwareSupportsRecording] && self.preferredDevice.devId.length > 0) {
        return self.preferredDevice.devId;
    }
    return AITranslatePhoneDeviceId;
}

- (void)updateSourceSwitchButtonUI {
    UIImageSymbolConfiguration *srcCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    NSString *symbol = @"iphone";
    if (self.callRecordingMode || self.selectedChannel == ThingAudioRecordChannelBt) {
        symbol = @"airpodspro";
    } else if (self.selectedChannel == ThingAudioRecordChannelOpus) {
        symbol = @"rectangle.portrait";
    }
    [self.sourceSwitchButton setImage:[UIImage systemImageNamed:symbol withConfiguration:srcCfg] forState:UIControlStateNormal];
    [self.sourceSwitchButton setTitle:@" ⌄" forState:UIControlStateNormal];
    [self.sourceSwitchButton setTitleColor:[UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0] forState:UIControlStateNormal];
    self.sourceSwitchButton.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
}

- (NSString *)displayNameForLanguageCode:(NSString *)code {
    if (code.length == 0) { return @"不翻译"; }
    NSString *name = [[AITranslateService sharedInstance] languageNameForCode:code];
    if ([name isEqualToString:@"中文"]) { return @"中文（简体）"; }
    return name.length > 0 ? name : code;
}

- (void)updateLanguageButtonsUI {
    [self.sourceLanguageBtn setTitle:[self displayNameForLanguageCode:self.sourceLang] forState:UIControlStateNormal];
    [self.targetLanguageBtn setTitle:[self displayNameForLanguageCode:self.targetLang] forState:UIControlStateNormal];
    if (self.callRecordingMode && ![self isTranslationEnabled]) {
        self.ttsEnabled = NO;
    }
    self.ttsMuteButton.hidden = (self.callRecordingMode && ![self isTranslationEnabled]);
}

- (void)updateControls {
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *pauseRed = [UIColor colorWithRed:0xF0/255.0 green:0x4A/255.0 blue:0x4A/255.0 alpha:1.0];
    UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightBold];
    UIImageSymbolConfiguration *spCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightRegular];

    // Bottom-right TTS speaker icon (matches mini-app screenshot)
    NSString *spSymbol = self.ttsEnabled ? @"speaker.wave.2.fill" : @"speaker.slash";
    [self.ttsMuteButton setImage:[UIImage systemImageNamed:spSymbol withConfiguration:spCfg] forState:UIControlStateNormal];
    self.ttsMuteButton.tintColor = self.ttsEnabled ? brandBlue : inkColor;

    // Show listening dots only when actively running and no text yet
    self.listeningDotsView.hidden = !(self.recordState == ThingAudioRecordStateOngoing && self.segments.count == 0);

    if (self.isStarting) {
        self.centerControlButton.enabled = NO;
        self.centerControlButton.backgroundColor = [brandBlue colorWithAlphaComponent:0.75];
        self.centerControlButton.layer.borderWidth = 0;
        [self.centerControlButton setImage:nil forState:UIControlStateNormal];
        [self.centerControlButton setTitle:@"启动中…" forState:UIControlStateNormal];
        [self.centerControlButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        self.centerControlButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        self.finishButton.enabled = NO;
        self.finishButton.alpha = 0.35;
        [self.miniEqualizerView setAnimating:NO];
    } else if (self.recordState == ThingAudioRecordStateOngoing) {
        // Matches mini-app screenshot: clean white pill with soft gray border & "暂停"
        self.centerControlButton.enabled = YES;
        self.centerControlButton.backgroundColor = UIColor.whiteColor;
        self.centerControlButton.layer.borderWidth = 2.0;
        self.centerControlButton.layer.borderColor = [UIColor colorWithRed:0xD1/255.0 green:0xD5/255.0 blue:0xDB/255.0 alpha:1.0].CGColor;
        [self.centerControlButton setImage:nil forState:UIControlStateNormal];
        [self.centerControlButton setTitle:@"暂停" forState:UIControlStateNormal];
        [self.centerControlButton setTitleColor:inkColor forState:UIControlStateNormal];
        self.centerControlButton.titleLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightMedium];
        self.finishButton.enabled = YES;
        self.finishButton.alpha = 1.0;
        [self.miniEqualizerView setAnimating:YES];
    } else if (self.recordState == ThingAudioRecordStatePaused) {
        self.centerControlButton.enabled = YES;
        self.centerControlButton.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF0/255.0 blue:0xF0/255.0 alpha:1.0];
        self.centerControlButton.layer.borderWidth = 2.5;
        self.centerControlButton.layer.borderColor = pauseRed.CGColor;
        [self.centerControlButton setImage:[UIImage systemImageNamed:@"play.fill" withConfiguration:iconCfg] forState:UIControlStateNormal];
        [self.centerControlButton setTitle:nil forState:UIControlStateNormal];
        self.centerControlButton.tintColor = pauseRed;
        self.finishButton.enabled = YES;
        self.finishButton.alpha = 1.0;
        [self.miniEqualizerView setAnimating:NO];
    } else {
        self.centerControlButton.enabled = YES;
        self.centerControlButton.backgroundColor = brandBlue;
        self.centerControlButton.layer.borderWidth = 0;
        [self.centerControlButton setImage:[UIImage systemImageNamed:@"mic.fill" withConfiguration:iconCfg] forState:UIControlStateNormal];
        [self.centerControlButton setTitle:@" 开始" forState:UIControlStateNormal];
        [self.centerControlButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        self.centerControlButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        self.centerControlButton.tintColor = UIColor.whiteColor;
        self.finishButton.enabled = NO;
        self.finishButton.alpha = 0.35;
        [self.miniEqualizerView setAnimating:NO];
    }
}

- (ThingAudioRecordConfig *)buildConfig {
    NSString *devId = [self targetDeviceId];
    if (self.callRecordingMode) {
        BOOL needTranslate = [self isTranslationEnabled];
        BOOL needTTS = needTranslate && self.ttsEnabled;
        BOOL isOpusCelt = [self isOpusCeltForDevice:self.preferredDevice];

        ThingAudioRecordConfig *config = [[ThingAudioRecordConfig alloc] init];
        config.saveDataWhenError = YES;
        config.businessType = ThingAudioBusinessTypeNote;
        config.recordType = ThingAudioRecordTypeCall; // 0: 电话录音
        config.transferType = ThingAudioRecordTransferTypeRealTime;
        config.audioSource = ThingEarPhonePro16KStereo; // 21: AudioSource.proCall
        config.audioSourceList = @[@(ThingEarPhonePro16KStereo)];
        config.needAsr = YES;
        config.needTranslate = needTranslate;
        config.needTTS = needTTS;
        config.needAmplitude = NO;
        config.ttsEncode = isOpusCelt ? 1 : 0;
        config.ttsPlaybackMode = @(ThingAudioTtsPlaybackModeImmediate);
        config.needAutoRecognize = NO;
        config.startLivingStatus = 0;
        config.originalLanguage = self.sourceLang.length > 0 ? self.sourceLang : @"zh";
        config.targetLanguage = needTranslate ? self.targetLang : nil;
        if (needTTS) {
            ThingAudioTTSEncode enc = isOpusCelt ? ThingAudioTTSEncode_OPUS_CELT : ThingAudioTTSEncode_OPUS_SILK;
            ThingAudioTTSConfig *ttsCfg = [[ThingAudioTTSConfig alloc] initTtsConfigWith:ThingAudioTTSOutput_DEVICE
                                                                                  encode:enc
                                                                                 channel:ThingAudioTTSOutputChannel_DEFAULT
                                                                                deviceId:devId];
            config.ttsConfig = ttsCfg;
            config.ttsConfigList = @[ttsCfg];
        }
        config.audio3AConfig = [ThingAudio3AConfig optimalConfigForSupportTTS:config.needTTS];
        return config;
    }

    BOOL usePhone = [devId isEqualToString:AITranslatePhoneDeviceId];
    ThingAudioSource source = usePhone ? ThingSystemMic16KMono : ThingEarPhonePro16KMono;
    ThingAudioRecordConfig *config = [[ThingAudioRecordConfig alloc] init];
    config.saveDataWhenError = YES;
    config.businessType = ThingAudioBusinessTypeTranslate;
    config.recordType = ThingAudioRecordTypeMeet;
    config.transferType = ThingAudioRecordTransferTypeRealTime;
    config.audioSource = source;
    config.audioSourceList = @[@(source)];
    config.needAsr = YES;
    config.needTranslate = YES;
    config.needTTS = self.ttsEnabled;
    config.ttsPlaybackMode = @(ThingAudioTtsPlaybackModeImmediate);
    config.needAutoRecognize = NO;
    config.startLivingStatus = 0;
    config.originalLanguage = self.sourceLang.length > 0 ? self.sourceLang : @"zh";
    config.targetLanguage = self.targetLang.length > 0 ? self.targetLang : @"en";
    if (self.ttsEnabled) {
        ThingAudioTTSConfig *ttsCfg = [[ThingAudioTTSConfig alloc] initTtsConfigWith:usePhone ? ThingAudioTTSOutput_SYSTEM_MIC : ThingAudioTTSOutput_SYSTEM_BLUETOOTH
                                                                              encode:ThingAudioTTSEncode_DEFAULT
                                                                             channel:ThingAudioTTSOutputChannel_DEFAULT
                                                                            deviceId:@""];
        config.ttsConfig = ttsCfg;
    }
    config.audio3AConfig = [ThingAudio3AConfig optimalConfigForSupportTTS:config.needTTS];
    return config;
}

- (void)pushUpdatedParamsIfActive {
    if (self.recordState != ThingAudioRecordStateOngoing && self.recordState != ThingAudioRecordStatePaused) { return; }
    if (self.activeDeviceId.length == 0) { return; }
    [[ThingAudioDetectManagerNative sharedInstance] updateParamsWithDeviceId:self.activeDeviceId config:[self buildConfig] success:nil failure:nil];
}

- (NSString *)formatFullTimerMs:(long)durationMs {
    if (durationMs < 0) { durationMs = 0; }
    long totalSeconds = durationMs / 1000;
    long hours = totalSeconds / 3600;
    long minutes = (totalSeconds % 3600) / 60;
    long seconds = totalSeconds % 60;
    return [NSString stringWithFormat:@"%02ld:%02ld:%02ld", hours, minutes, seconds];
}

- (void)startTimer {
    if (self.durationTimer) { return; }
    __weak typeof(self) weakSelf = self;
    self.durationTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        (void)timer;
        if (!weakSelf || weakSelf.recordState != ThingAudioRecordStateOngoing) { return; }
        weakSelf.elapsedMs += 1000;
        weakSelf.inlineTimerLabel.text = [weakSelf formatFullTimerMs:weakSelf.elapsedMs];
    }];
}

- (void)stopTimer {
    [self.durationTimer invalidate];
    self.durationTimer = nil;
}

#pragma mark - Actions

- (void)handleDismiss {
    if (self.callRecordingMode &&
        (self.recordState == ThingAudioRecordStateOngoing || self.recordState == ThingAudioRecordStatePaused)) {
        __weak typeof(self) weakSelf = self;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"结束电话录音"
                                                                       message:@"退出将结束当前电话录音任务，是否确认退出？"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"结束并退出" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            (void)action;
            [weakSelf stopSession];
            [weakSelf.navigationController popViewControllerAnimated:YES];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)pickSourceLanguageTapped {
    [self pickLanguageIsTarget:NO];
}

- (void)pickTargetLanguageTapped {
    [self pickLanguageIsTarget:YES];
}

- (void)swapLanguagesTapped {
    if (self.callRecordingMode && ![self isTranslationEnabled]) { return; }
    [AITranslateStyle triggerLightHaptic];
    NSString *tmp = self.sourceLang;
    self.sourceLang = self.targetLang;
    self.targetLang = tmp;
    [AITranslateService sharedInstance].simSourceLang = self.sourceLang;
    [AITranslateService sharedInstance].simTargetLang = self.targetLang;
    [self updateLanguageButtonsUI];
    [self pushUpdatedParamsIfActive];
}

- (void)pickLanguageIsTarget:(BOOL)isTarget {
    __weak typeof(self) weakSelf = self;
    NSArray<AITranslateLanguageOption *> *pickerList = self.languages;
    if (self.callRecordingMode && isTarget) {
        NSMutableArray<AITranslateLanguageOption *> *withNone = [NSMutableArray arrayWithCapacity:self.languages.count + 1];
        [withNone addObject:[AITranslateLanguageOption optionWithCode:@"" name:@"不翻译" englishName:@"None"]];
        [withNone addObjectsFromArray:self.languages];
        pickerList = [withNone copy];
    }
    [AITranslateLanguagePickerViewController presentFrom:self
                                                   title:isTarget ? @"选择目标语言" : @"选择源语言"
                                               languages:pickerList
                                            selectedCode:isTarget ? (self.targetLang ?: @"") : self.sourceLang
                                              completion:^(AITranslateLanguageOption *selected) {
        if (isTarget) {
            weakSelf.targetLang = selected.code ?: @"";
            if (!weakSelf.callRecordingMode && weakSelf.targetLang.length > 0) {
                [AITranslateService sharedInstance].simTargetLang = weakSelf.targetLang;
            }
        } else {
            weakSelf.sourceLang = selected.code;
            if (!weakSelf.callRecordingMode) {
                [AITranslateService sharedInstance].simSourceLang = selected.code;
            }
        }
        [weakSelf updateLanguageButtonsUI];
        [weakSelf updateControls];
        [weakSelf pushUpdatedParamsIfActive];
    }];
}

- (void)handlePickChannel {
    __weak typeof(self) weakSelf = self;
    if (self.callRecordingMode) {
        NSMutableArray<ThingSmartDeviceModel *> *proList = [NSMutableArray array];
        for (ThingSmartDeviceModel *d in self.availableProDevices) {
            if ([self isProEarphoneDevice:d]) {
                [proList addObject:d];
            }
        }
        if (proList.count == 0 && self.preferredDevice && [self isProEarphoneDevice:self.preferredDevice]) {
            [proList addObject:self.preferredDevice];
        }
        if (proList.count == 0) {
            [AITranslateStyle showToastInView:self.view message:@"电话录音仅支持在线的专业版（Pro）耳机"];
            return;
        }
        NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray arrayWithCapacity:proList.count];
        for (ThingSmartDeviceModel *d in proList) {
            ThingSmartDeviceModel *live = (d.devId.length > 0) ? [ThingSmartDevice deviceWithDeviceId:d.devId].deviceModel : nil;
            ThingSmartDeviceModel *effective = live ?: d;
            BOOL selected = [effective.devId isEqualToString:self.preferredDevice.devId];
            AINativeSelectionItem *it = [AINativeSelectionItem itemWithTitle:(effective.name.length > 0 ? effective.name : effective.devId)
                                                                    subtitle:(effective.isOnline ? @"在线 · 专业版耳机" : @"离线 · 专业版耳机")
                                                                    iconName:@"airpodspro"
                                                                    selected:selected
                                                                     handler:^{
                if (weakSelf.recordState == ThingAudioRecordStateOngoing || weakSelf.recordState == ThingAudioRecordStatePaused) {
                    [AITranslateStyle showToastInView:weakSelf.view message:@"通话录音进行中暂不支持切换设备"];
                    return;
                }
                weakSelf.preferredDevice = effective;
                [weakSelf updateSourceSwitchButtonUI];
            }];
            it.disabled = !effective.isOnline;
            [items addObject:it];
        }
        [AINativeSelectionPopup presentPopoverFromViewController:self
                                                    sourceView:self.sourceSwitchButton
                                                         items:items];
        return;
    }
    BOOL hardwareSupported = [self hardwareSupportsRecording];
    NSString *hardwareSub = self.preferredDevice
        ? (hardwareSupported ? (self.preferredDevice.name ?: @"硬件设备") : [NSString stringWithFormat:@"%@（暂不支持录音）", self.preferredDevice.name ?: @"设备"])
        : @"未选择硬件设备";

    AINativeSelectionItem *phoneItem = [AINativeSelectionItem itemWithTitle:@"手机"
                                                                   subtitle:@"手机内置麦克风"
                                                                   iconName:@"iphone"
                                                                   selected:(self.selectedChannel == ThingAudioRecordChannelMicro)
                                                                    handler:^{
        [weakSelf applyChannel:ThingAudioRecordChannelMicro];
    }];
    AINativeSelectionItem *btItem = [AINativeSelectionItem itemWithTitle:@"蓝牙耳机"
                                                                subtitle:hardwareSub
                                                                iconName:@"airpodspro"
                                                                selected:(self.selectedChannel == ThingAudioRecordChannelBt)
                                                                 handler:^{
        [weakSelf applyChannel:ThingAudioRecordChannelBt];
    }];
    btItem.disabled = !hardwareSupported;

    AINativeSelectionItem *opusItem = [AINativeSelectionItem itemWithTitle:@"设备 Opus"
                                                                  subtitle:hardwareSub
                                                                  iconName:@"rectangle.portrait"
                                                                  selected:(self.selectedChannel == ThingAudioRecordChannelOpus)
                                                                   handler:^{
        [weakSelf applyChannel:ThingAudioRecordChannelOpus];
    }];
    opusItem.disabled = !hardwareSupported;

    [AINativeSelectionPopup presentPopoverFromViewController:self
                                                sourceView:self.sourceSwitchButton
                                                     items:@[phoneItem, btItem, opusItem]];
}

- (void)applyChannel:(ThingAudioRecordChannel)ch {
    if (ch != ThingAudioRecordChannelMicro && ![self hardwareSupportsRecording]) {
        [AITranslateStyle showToastInView:self.view message:@"当前硬件设备暂不支持录音，请使用手机麦克风"];
        return;
    }
    self.selectedChannel = ch;
    [self updateSourceSwitchButtonUI];
    if (self.recordState == ThingAudioRecordStateOngoing || self.recordState == ThingAudioRecordStatePaused) {
        NSString *devId = [self targetDeviceId];
        [[ThingAudioDetectManagerNative sharedInstance] switchRecordChannelWithDeviceId:devId
                                                                          recordChannel:ch
                                                                                success:nil
                                                                                failure:nil];
    }
}

- (void)toggleTTS {
    [AITranslateStyle triggerLightHaptic];
    self.ttsEnabled = !self.ttsEnabled;
    [self updateControls];
    [self pushUpdatedParamsIfActive];
}

- (void)primaryActionTapped {
    [AITranslateStyle triggerMediumHaptic];
    __weak typeof(self) weakSelf = self;
    if (self.recordState == ThingAudioRecordStateOngoing) {
        [[NativeAudioService sharedInstance] pauseRecordingWithDeviceId:self.activeDeviceId success:^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.recordState = ThingAudioRecordStatePaused;
            [self stopTimer];
            [self updateControls];
        } failure:^(NSError *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"暂停失败"];
        }];
    } else if (self.recordState == ThingAudioRecordStatePaused) {
        [[NativeAudioService sharedInstance] resumeRecordingWithDeviceId:self.activeDeviceId success:^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.recordState = ThingAudioRecordStateOngoing;
            [self startTimer];
            [self updateControls];
        } failure:^(NSError *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"恢复失败"];
        }];
    } else {
        if (self.callRecordingMode) {
            if (!self.preferredDevice || ![self isProEarphoneDevice:self.preferredDevice]) {
                [AITranslateStyle showToastInView:self.view message:@"电话录音需要专业版（Pro）耳机支持"];
                return;
            }
            ThingSmartDeviceModel *live = (self.preferredDevice.devId.length > 0)
                ? [ThingSmartDevice deviceWithDeviceId:self.preferredDevice.devId].deviceModel
                : nil;
            BOOL online = live ? live.isOnline : self.preferredDevice.isOnline;
            if (!online) {
                [AITranslateStyle showToastInView:self.view message:@"Pro 耳机当前离线，请先连接耳机"];
                return;
            }
            self.isStarting = YES;
            [self updateControls];
            NSString *proDevId = self.preferredDevice.devId;
            [[ThingAudioDetectManagerNative sharedInstance] getEarPhoneBTConnectedStatus:proDevId success:^(BOOL connected) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    __strong typeof(weakSelf) self = weakSelf;
                    if (!self) { return; }
                    if (!connected) {
                        self.isStarting = NO;
                        [self updateControls];
                        [AITranslateStyle showToastInView:self.view message:@"Pro 耳机经典蓝牙未连接，请先在系统蓝牙中连接耳机"];
                        return;
                    }
                    [self beginActiveRecordingOnDeviceId:proDevId];
                });
            } failure:^(NSError *error) {
                (void)error;
                dispatch_async(dispatch_get_main_queue(), ^{
                    __strong typeof(weakSelf) self = weakSelf;
                    if (!self) { return; }
                    [self beginActiveRecordingOnDeviceId:proDevId];
                });
            }];
            return;
        }

        self.isStarting = YES;
        [self updateControls];
        [[AITranslateService sharedInstance] requestMicrophonePermissionWithCompletion:^(BOOL granted) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            if (!granted) {
                self.isStarting = NO;
                [self updateControls];
                [AITranslateStyle showToastInView:self.view message:@"请先开启麦克风权限"];
                return;
            }
            [self beginActiveRecordingOnDeviceId:[self targetDeviceId]];
        }];
    }
}

- (void)beginActiveRecordingOnDeviceId:(NSString *)devId {
    if (devId.length == 0) {
        self.isStarting = NO;
        [self updateControls];
        [AITranslateStyle showToastInView:self.view message:@"未找到可用的录音设备"];
        return;
    }
    self.activeDeviceId = devId;
    self.isPausingForError = NO;
    [self.segments removeAllObjects];
    [self.segmentByKey removeAllObjects];
    [self.tableView reloadData];
    self.elapsedMs = 0;
    self.inlineTimerLabel.text = @"00:00:00";
    [[NativeAudioService sharedInstance] addRecordListener:self deviceId:devId];
    ThingAudioRecordConfig *cfg = [self buildConfig];
    NSLog(@"[AITranslateSim] start callMode=%d dev=%@ type=%lu src=%lu orig=%@ target=%@ trans=%d tts=%d",
          self.callRecordingMode, devId, (unsigned long)cfg.recordType, (unsigned long)cfg.audioSource,
          cfg.originalLanguage, cfg.targetLanguage ?: @"(nil)", cfg.needTranslate, cfg.needTTS);
    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] startRecordingWithDeviceId:devId config:cfg success:^(ThingAudioRecordObject *task) {
        __strong typeof(weakSelf) innerSelf = weakSelf;
        if (!innerSelf) { return; }
        NSLog(@"[AITranslateSim] start success recordId=%@", task.recordId ?: @"-");
        innerSelf.isStarting = NO;
        innerSelf.recordState = ThingAudioRecordStateOngoing;
        [innerSelf startTimer];
        [innerSelf updateControls];
    } failure:^(NSError *error) {
        NSLog(@"[AITranslateSim] start failure code=%ld desc=%@", (long)error.code, error.localizedDescription);
        __strong typeof(weakSelf) innerSelf = weakSelf;
        if (!innerSelf) { return; }
        innerSelf.isStarting = NO;
        [innerSelf stopTimer];
        [innerSelf.miniEqualizerView setAnimating:NO];
        [innerSelf updateControls];
        NSString *msg = error.localizedDescription ?: (innerSelf.callRecordingMode ? @"启动电话录音失败" : @"启动同传失败");
        if (innerSelf.callRecordingMode && error.code == ThingAudioRecordDeviceError) {
            msg = @"请确认当前正使用 Pro 耳机进行通话后再开启电话录音";
        }
        [AITranslateStyle showToastInView:innerSelf.view message:msg];
    }];
}

- (void)stopTapped {
    if (self.recordState != ThingAudioRecordStateOngoing && self.recordState != ThingAudioRecordStatePaused) {
        return;
    }
    [self stopSession];
}

- (void)stopSession {
    self.endingSession = YES;
    self.isPausingForError = NO;
    [self stopTimer];
    if (self.activeDeviceId.length > 0) {
        __weak typeof(self) weakSelf = self;
        [[NativeAudioService sharedInstance] stopRecordingWithDeviceId:self.activeDeviceId success:^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.recordState = ThingAudioRecordStateFinish;
            self.endingSession = NO;
            [self updateControls];
        } failure:^(NSError *error) {
            (void)error;
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.endingSession = NO;
            [self updateControls];
        }];
    }
    [self updateControls];
}

- (void)jumpToBottom {
    self.userScrolledUp = NO;
    self.jumpBottomButton.hidden = YES;
    if (self.segments.count > 0) {
        NSIndexPath *last = [NSIndexPath indexPathForRow:(NSInteger)self.segments.count - 1 inSection:0];
        [self.tableView scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:YES];
    }
}

- (void)pauseCurrentTaskDueToError:(NSError *)error {
    if (self.isPausingForError || self.endingSession) { return; }
    if (self.recordState != ThingAudioRecordStateOngoing || self.activeDeviceId.length == 0) { return; }
    self.isPausingForError = YES;
    [self stopTimer];
    [self.miniEqualizerView setAnimating:NO];
    NSString *devId = self.activeDeviceId;
    NSLog(@"[AITranslateSim] auto-pausing task due to error code=%ld desc=%@ dev=%@",
          (long)error.code, error.localizedDescription ?: @"-", devId);
    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] pauseRecordingWithDeviceId:devId success:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isPausingForError = NO;
        if (self.recordState != ThingAudioRecordStateFinish && !self.endingSession) {
            self.recordState = ThingAudioRecordStatePaused;
            [self stopTimer];
            [self.miniEqualizerView setAnimating:NO];
            [self updateControls];
        }
    } failure:^(NSError *pauseError) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isPausingForError = NO;
        NSLog(@"[AITranslateSim] auto-pause failed code=%ld desc=%@",
              (long)pauseError.code, pauseError.localizedDescription ?: @"-");
        if (self.recordState == ThingAudioRecordStateOngoing) {
            self.recordState = ThingAudioRecordStatePaused;
            [self stopTimer];
            [self.miniEqualizerView setAnimating:NO];
            [self updateControls];
        }
    }];
}

#pragma mark - Listener

- (void)record:(NSString *)deviceId didUpdateStatus:(ThingAudioRecordStatus *)status {
    (void)deviceId;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || self.endingSession) { return; }
        self.recordState = status.state;
        if (status.state == ThingAudioRecordStateOngoing) { [self startTimer]; }
        else { [self stopTimer]; }
        [self updateControls];
    });
}

- (void)record:(NSString *)deviceId didFinishWithError:(NSError *)error {
    (void)deviceId;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.isStarting = NO;
        self.isPausingForError = NO;
        self.recordState = ThingAudioRecordStateFinish;
        [self stopTimer];
        [self.miniEqualizerView setAnimating:NO];
        [self updateControls];
        if (error) {
            NSString *fallback = self.callRecordingMode ? @"电话录音异常结束" : @"同传异常结束";
            [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: fallback];
        }
    });
}

- (void)record:(NSString *)deviceId onProcessResult:(ThingAudioRecordProcessResult *)result {
    NSLog(@"[AITranslateSim] process dev=%@ phase=%ld status=%ld asrId=%lld req=%@ text=%@ trans=%@ err=%@",
          deviceId ?: @"-", (long)result.phase, (long)result.status, result.asrId,
          result.requestId ?: @"-", result.text ?: @"-", result.translateText ?: @"-",
          result.error.localizedDescription ?: @"none");
    dispatch_async(dispatch_get_main_queue(), ^{
        if (result.error) {
            [self pauseCurrentTaskDueToError:result.error];
            NSString *prefix = self.callRecordingMode ? @"电话录音异常" : @"同传异常";
            [AITranslateStyle showToastInView:self.view message:[NSString stringWithFormat:@"%@（%ld）：%@", prefix, (long)result.error.code, result.error.localizedDescription ?: @"请稍后重试"]];
            return;
        }
        if (result.text.length == 0 && result.translateText.length == 0) { return; }

        NSString *key = (result.asrId != 0)
            ? [NSString stringWithFormat:@"%lld-%d", result.asrId, result.channel]
            : (result.requestId.length > 0
               ? [NSString stringWithFormat:@"%@-%d", result.requestId, result.channel]
               : [NSString stringWithFormat:@"sim-%d", result.channel]);
        AITSimSegment *seg = self.segmentByKey[key];
        if (!seg) {
            seg = [[AITSimSegment alloc] init];
            seg.key = key;
            seg.channel = result.channel;
            seg.originText = @"";
            seg.translatedText = @"";
            seg.timestamp = [self formatFullTimerMs:self.elapsedMs];
            self.segmentByKey[key] = seg;
            [self.segments addObject:seg];
        }
        seg.channel = result.channel;
        if (result.text.length > 0) { seg.originText = result.text; }
        if (result.translateText.length > 0) { seg.translatedText = result.translateText; }

        self.listeningDotsView.hidden = YES;
        [self.tableView reloadData];
        if (!self.userScrolledUp) {
            [self jumpToBottom];
        }
    });
}

#pragma mark - TableView

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    CGFloat distanceFromBottom = scrollView.contentSize.height - scrollView.contentOffset.y - scrollView.bounds.size.height;
    self.userScrolledUp = (distanceFromBottom > 80);
    self.jumpBottomButton.hidden = !self.userScrolledUp;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.segments.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *rid = @"AITSimCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:rid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid];
        cell.backgroundColor = UIColor.clearColor;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        UILabel *timeLbl = [[UILabel alloc] init];
        timeLbl.tag = 101;
        timeLbl.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightMedium];
        timeLbl.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];

        UILabel *originLbl = [[UILabel alloc] init];
        originLbl.tag = 102;
        originLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        originLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
        originLbl.numberOfLines = 0;

        UILabel *transLbl = [[UILabel alloc] init];
        transLbl.tag = 103;
        transLbl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
        transLbl.textColor = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
        transLbl.numberOfLines = 0;

        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[timeLbl, originLbl, transLbl]];
        stack.axis = UILayoutConstraintAxisVertical;
        stack.spacing = 4;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:stack];

        [NSLayoutConstraint activateConstraints:@[
            [stack.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:8],
            [stack.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:18],
            [stack.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-18],
            [stack.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-8],
        ]];
    }
    AITSimSegment *seg = self.segments[indexPath.row];
    UILabel *timeLbl = (UILabel *)[cell.contentView viewWithTag:101];
    UILabel *originLbl = (UILabel *)[cell.contentView viewWithTag:102];
    UILabel *transLbl = (UILabel *)[cell.contentView viewWithTag:103];
    timeLbl.text = seg.timestamp;

    NSString *originBody = seg.originText.length > 0 ? seg.originText : @"识别中…";
    if (self.callRecordingMode) {
        // ThingAudioRecordCallAudioAdapter: channel 0 = 对方音频, channel 1 = 自己音频
        BOOL isSelf = (seg.channel == 1);
        NSString *tagText = isSelf ? @"【自己】" : @"【对方】";
        UIColor *tagColor = isSelf
            ? [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
            : [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];
        UIColor *bodyColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
        NSMutableAttributedString *attr = [[NSMutableAttributedString alloc]
            initWithString:[NSString stringWithFormat:@"%@%@", tagText, originBody]
                attributes:@{
                    NSFontAttributeName: [UIFont systemFontOfSize:15 weight:UIFontWeightRegular],
                    NSForegroundColorAttributeName: bodyColor,
                }];
        [attr addAttributes:@{
            NSFontAttributeName: [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold],
            NSForegroundColorAttributeName: tagColor,
        } range:NSMakeRange(0, tagText.length)];
        originLbl.attributedText = attr;
    } else {
        originLbl.attributedText = nil;
        originLbl.text = originBody;
    }

    if (self.callRecordingMode && ![self isTranslationEnabled] && seg.translatedText.length == 0) {
        transLbl.hidden = YES;
        transLbl.text = nil;
    } else {
        transLbl.hidden = NO;
        transLbl.text = seg.translatedText.length > 0 ? seg.translatedText : @"翻译中…";
    }
    return cell;
}

@end

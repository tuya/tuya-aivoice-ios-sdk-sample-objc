//
//  AINoteRecordingViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity Native AI Note Recording page matching the latest mini-app UI:
//  clean off-white canvas, downward chevron header, large centered 00:00:00 timer,
//  scrolling blue-cyan waveform with red playhead & time ruler, gradient
//  "AI 实时转写" pill button (toggleable live ASR panel), and bottom 3-button dock.
//

#import "AINoteRecordingViewController.h"
#import "AINoteTheme.h"
#import "AINativeSelectionPopup.h"
#import "DeviceService.h"
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>
#import <ThingModuleManager/ThingModule.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>
#import <TUniAudioDetectManager/ThingAudioAuthorizationManager.h>
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>
#import <TUniAudioDetectManager/ThingAudioConfigurationManager.h>
#import <TUniAudioDetectManager/ThingAudioBusinessContext.h>

#pragma mark - Live Utterance Model

@interface AINoteLiveUtterance : NSObject
@property (nonatomic, copy) NSString *requestId;
@property (nonatomic, assign) NSInteger channel;
@property (nonatomic, assign) long long beginTime;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy, nullable) NSString *translateText;
@property (nonatomic, assign) BOOL isFinal;
@end

@implementation AINoteLiveUtterance
@end

#pragma mark - Scrolling Timeline Waveform View

@interface AINoteScrollingWaveformView : UIView
@property (nonatomic, assign) NSTimeInterval elapsedSeconds;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *samples;
- (void)appendAmplitude:(double)amplitude;
- (void)reset;
@end

@implementation AINoteScrollingWaveformView

static const CGFloat kBarWidth = 2.6;
static const CGFloat kBarSpacing = 4.4;
static const CGFloat kBarStep = kBarWidth + kBarSpacing;
static const CGFloat kBarsPerSecond = 8.0; // 56pt per second -> ~6s visible smoothly across screen
static const CGFloat kRulerHeight = 28.0;

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        _samples = [NSMutableArray array];
    }
    return self;
}

- (void)setElapsedSeconds:(NSTimeInterval)elapsedSeconds {
    _elapsedSeconds = MAX(0, elapsedSeconds);
    [self setNeedsDisplay];
}

- (void)appendAmplitude:(double)amplitude {
    double normalized = amplitude;
    if (normalized > 1.0) {
        normalized = MIN(1.0, normalized / 32768.0);
    }
    normalized = MAX(0.08, MIN(1.0, fabs(normalized)));
    [self.samples addObject:@(normalized)];
    if (self.samples.count > 2400) {
        [self.samples removeObjectsInRange:NSMakeRange(0, 600)];
    }
    [self setNeedsDisplay];
}

- (void)reset {
    [self.samples removeAllObjects];
    _elapsedSeconds = 0;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) { return; }

    CGFloat w = CGRectGetWidth(rect);
    CGFloat h = CGRectGetHeight(rect);
    if (w <= 0 || h <= kRulerHeight + 16) { return; }

    CGFloat centerX = floor(w / 2.0) + 0.5;
    CGFloat waveHeight = h - kRulerHeight - 10;
    CGFloat waveMidY = waveHeight / 2.0 + 4.0;
    CGFloat maxBarH = MIN(72.0, waveHeight - 28.0);
    CGFloat minBarH = 6.0;

    // 1. Draw right-side placeholder faint gray bars
    UIColor *futureColor = [UIColor colorWithRed:0xDC/255.0 green:0xE0/255.0 blue:0xE6/255.0 alpha:1.0];
    [futureColor setFill];
    CGFloat startRightX = centerX + kBarSpacing;
    for (CGFloat x = startRightX; x < w + kBarStep; x += kBarStep) {
        CGRect barRect = CGRectMake(x, waveMidY - minBarH / 2.0, kBarWidth, minBarH);
        [[UIBezierPath bezierPathWithRoundedRect:barRect cornerRadius:kBarWidth / 2.0] fill];
    }

    // 2. Draw left-side active blue->cyan gradient waveform bars
    NSInteger leftCount = (NSInteger)ceil(centerX / kBarStep) + 1;
    NSInteger sampleCount = (NSInteger)self.samples.count;
    CGFloat activeStartX = centerX - kBarSpacing;

    CGFloat startRed = 0x2B / 255.0, startGreen = 0x6F / 255.0, startBlue = 0xF7 / 255.0;
    CGFloat endRed = 0x27 / 255.0, endGreen = 0xC6 / 255.0, endBlue = 0xF0 / 255.0;

    for (NSInteger i = 0; i < leftCount; i++) {
        CGFloat x = activeStartX - i * kBarStep;
        if (x + kBarWidth < 0) { break; }

        double barVal = 0.14;
        if (sampleCount > 0 && i < sampleCount) {
            barVal = self.samples[(NSUInteger)(sampleCount - 1 - i)].doubleValue;
        } else if (self.elapsedSeconds > 0 && i < (NSInteger)ceil(self.elapsedSeconds * kBarsPerSecond)) {
            // Subtle idle pulse when timer is advancing between amplitude packets
            barVal = 0.14 + 0.06 * fabs(sin((double)i * 0.65));
        } else if (i >= (NSInteger)ceil(self.elapsedSeconds * kBarsPerSecond)) {
            // Before t=0: draw faint gray baseline ticks
            [futureColor setFill];
            CGRect barRect = CGRectMake(x, waveMidY - minBarH / 2.0, kBarWidth, minBarH);
            [[UIBezierPath bezierPathWithRoundedRect:barRect cornerRadius:kBarWidth / 2.0] fill];
            continue;
        }

        CGFloat barH = MAX(minBarH, (CGFloat)(barVal * maxBarH));
        CGFloat t = 1.0 - MIN(1.0, (CGFloat)i / (CGFloat)MAX(1, leftCount - 1));
        UIColor *barColor = [UIColor colorWithRed:(startRed + (endRed - startRed) * t)
                                            green:(startGreen + (endGreen - startGreen) * t)
                                             blue:(startBlue + (endBlue - startBlue) * t)
                                            alpha:1.0];
        [barColor setFill];
        CGRect barRect = CGRectMake(x, waveMidY - barH / 2.0, kBarWidth, barH);
        [[UIBezierPath bezierPathWithRoundedRect:barRect cornerRadius:kBarWidth / 2.0] fill];
    }

    // 3. Draw vertical red playhead line with top & bottom solid red dots
    UIColor *playheadRed = [UIColor colorWithRed:0xEC/255.0 green:0x33/255.0 blue:0x27/255.0 alpha:1.0];
    [playheadRed setStroke];
    [playheadRed setFill];

    CGFloat topDotY = 12.0;
    CGFloat bottomDotY = waveHeight - 6.0;
    CGFloat dotRadius = 4.2;

    UIBezierPath *line = [UIBezierPath bezierPath];
    line.lineWidth = 1.5;
    [line moveToPoint:CGPointMake(centerX, topDotY)];
    [line addLineToPoint:CGPointMake(centerX, bottomDotY)];
    [line stroke];

    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(centerX - dotRadius, topDotY - dotRadius, dotRadius * 2, dotRadius * 2)] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(centerX - dotRadius, bottomDotY - dotRadius, dotRadius * 2, dotRadius * 2)] fill];

    // 4. Draw scrolling time ruler below waveform (e.g. 00:04  00:05  00:06  00:07  00:08)
    CGFloat pixelsPerSecond = kBarsPerSecond * kBarStep;
    NSInteger minSec = MAX(0, (NSInteger)floor(self.elapsedSeconds - centerX / pixelsPerSecond) - 1);
    NSInteger maxSec = (NSInteger)ceil(self.elapsedSeconds + (w - centerX) / pixelsPerSecond) + 1;

    UIFont *tickFont = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    UIColor *tickColor = [UIColor colorWithRed:0x5B/255.0 green:0x64/255.0 blue:0x72/255.0 alpha:1.0];
    NSDictionary *attrs = @{
        NSFontAttributeName: tickFont,
        NSForegroundColorAttributeName: tickColor,
    };
    CGFloat labelY = waveHeight + 10.0;

    for (NSInteger sec = minSec; sec <= maxSec; sec++) {
        CGFloat x = centerX + ((CGFloat)sec - (CGFloat)self.elapsedSeconds) * pixelsPerSecond;
        if (x < -40 || x > w + 40) { continue; }
        NSString *text = [NSString stringWithFormat:@"%02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
        CGSize sz = [text sizeWithAttributes:attrs];
        [text drawAtPoint:CGPointMake(x - sz.width / 2.0, labelY) withAttributes:attrs];
    }
}

@end

#pragma mark - Gradient Pill Button ("AI 实时转写")

@interface AINoteGradientPillButton : UIButton
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@end

@implementation AINoteGradientPillButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.layer.cornerRadius = 22;
        self.layer.masksToBounds = NO;
        self.layer.shadowColor = [UIColor colorWithRed:0x9B/255.0 green:0x6B/255.0 blue:0xFF/255.0 alpha:1.0].CGColor;
        self.layer.shadowOpacity = 0.35;
        self.layer.shadowOffset = CGSizeMake(0, 6);
        self.layer.shadowRadius = 14;

        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.colors = @[
            (__bridge id)[UIColor colorWithRed:0x5D/255.0 green:0x9B/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
            (__bridge id)[UIColor colorWithRed:0xA2/255.0 green:0x7B/255.0 blue:0xF8/255.0 alpha:1.0].CGColor,
            (__bridge id)[UIColor colorWithRed:0xF4/255.0 green:0x72/255.0 blue:0xC4/255.0 alpha:1.0].CGColor,
        ];
        _gradientLayer.startPoint = CGPointMake(0.0, 0.5);
        _gradientLayer.endPoint = CGPointMake(1.0, 0.5);
        _gradientLayer.cornerRadius = 22;
        [self.layer insertSublayer:_gradientLayer atIndex:0];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.gradientLayer.frame = self.bounds;
    self.gradientLayer.cornerRadius = CGRectGetHeight(self.bounds) / 2.0;
    self.layer.cornerRadius = CGRectGetHeight(self.bounds) / 2.0;
}

@end

#pragma mark - Mini Gradient Equalizer Icon (Realtime Transcript Card)

@interface AINoteMiniEqualizerView : UIView
@property (nonatomic, strong) NSArray<UIView *> *bars;
@property (nonatomic, strong, nullable) NSTimer *animTimer;
@property (nonatomic, assign) BOOL animating;
- (void)setAnimating:(BOOL)animating;
@end

@implementation AINoteMiniEqualizerView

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

#pragma mark - AINoteRecordingViewController

@interface AINoteRecordingViewController () <
    UITableViewDataSource,
    UITableViewDelegate,
    ThingAudioRecordManagerDelegate
>

@property (nonatomic, copy) NSString *deviceId;
@property (nonatomic, copy) NSString *deviceName;
@property (nonatomic, copy, nullable) NSString *hardwareDeviceId;
@property (nonatomic, copy, nullable) NSString *hardwareDeviceName;
@property (nonatomic, copy, nullable) NSString *listenerDeviceId;
@property (nonatomic, copy, nullable) NSString *ownerId;
@property (nonatomic, assign) BOOL handlingPrecheckAction;

// State
@property (nonatomic, assign) ThingAudioRecordState recordState;
@property (nonatomic, assign) BOOL isStarting;
@property (nonatomic, assign) ThingAudioRecordChannel selectedChannel;
@property (nonatomic, copy) NSString *sourceLanguageCode;
@property (nonatomic, copy, nullable) NSString *targetLanguageCode; // nil == 不翻译
@property (nonatomic, assign) BOOL ttsEnabled;
@property (nonatomic, copy) NSArray<ThingAudioLanguageItem *> *supportedLanguages;
@property (nonatomic, strong) NSMutableArray<AINoteLiveUtterance *> *utterances;
@property (nonatomic, strong, nullable) NSTimer *elapsedTimer;
@property (nonatomic, assign) long long elapsedMs;
@property (nonatomic, strong, nullable) ThingAudioAvailabilityResult *lastAvailability;
@property (nonatomic, assign) BOOL transcriptMode;
@property (nonatomic, assign) NSUInteger amplitudeEventCount;
@property (nonatomic, assign) NSUInteger processEventCount;
@property (nonatomic, copy, nullable) NSString *lastProcessErrorText;
@property (nonatomic, copy, nullable) NSString *lastProcessStageText;

// UI
@property (nonatomic, strong) UILabel *navTitleLabel;
@property (nonatomic, strong) UIView *precheckBanner;
@property (nonatomic, strong) UILabel *precheckLabel;
@property (nonatomic, strong) UIButton *precheckActionButton;
@property (nonatomic, strong) NSLayoutConstraint *precheckHeightConstraint;

// Waveform mode UI
@property (nonatomic, strong) UIView *waveformContainer;
@property (nonatomic, strong) UILabel *timerLabel;
@property (nonatomic, strong) AINoteScrollingWaveformView *waveformView;
@property (nonatomic, strong) AINoteGradientPillButton *aiTranscriptPillButton;

// Full-screen Realtime Transcript Card UI
@property (nonatomic, strong) UIView *transcriptCard;
@property (nonatomic, strong) UILabel *cardTitleLabel;
@property (nonatomic, strong) UIButton *closeCardBtn;
@property (nonatomic, strong) AINoteMiniEqualizerView *miniEqualizerView;
@property (nonatomic, strong) UILabel *inlineTimerLabel;
@property (nonatomic, strong) UILabel *inlineStateBadge;
@property (nonatomic, strong) UITableView *transcriptTableView;
@property (nonatomic, strong) UILabel *emptyTranscriptLabel;
@property (nonatomic, strong) UIButton *sourceLanguageBtn;
@property (nonatomic, strong) UIButton *targetLanguageBtn;
@property (nonatomic, strong) UIButton *ttsToggleButton;

// Bottom Dock
@property (nonatomic, strong) UIButton *sourceSwitchButton;
@property (nonatomic, strong) UIButton *centerControlButton;
@property (nonatomic, strong) UIButton *finishButton;
@property (nonatomic, strong) UILabel *aiFooterLabel;

@end

@implementation AINoteRecordingViewController

#pragma mark - Init & Lifecycle

- (instancetype)initWithDeviceId:(nullable NSString *)deviceId
                      deviceName:(nullable NSString *)deviceName {
    return [self initWithDeviceId:deviceId deviceName:deviceName initialTranscriptMode:NO];
}

- (instancetype)initWithDeviceId:(nullable NSString *)deviceId
                      deviceName:(nullable NSString *)deviceName
           initialTranscriptMode:(BOOL)initialTranscriptMode {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        BOOL hasHardware = (deviceId.length > 0 && ![deviceId.uppercaseString isEqualToString:@"PHONE"]);
        if (hasHardware) {
            _hardwareDeviceId = [deviceId copy];
            _hardwareDeviceName = deviceName.length > 0 ? [deviceName copy] : [deviceId copy];
        }
        // Always default to phone microphone so source selection and dock icon stay consistent.
        _deviceId = @"PHONE";
        _deviceName = @"手机麦克风";
        _recordState = ThingAudioRecordStateUnknown;
        _selectedChannel = ThingAudioRecordChannelMicro;
        _sourceLanguageCode = @"zh";
        _targetLanguageCode = nil;
        _transcriptMode = initialTranscriptMode;
        _utterances = [NSMutableArray array];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF7/255.0 green:0xF8/255.0 blue:0xFA/255.0 alpha:1.0];

    [self setupUI];
    [self bindRecordListenerForDeviceId:[self effectiveDeviceId]];
    [self restoreExistingTaskIfAny];
    [self loadConfigurationAndPrecheck];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    if (self.recordState == ThingAudioRecordStateOngoing) {
        [self startTimer];
        [self.miniEqualizerView setAnimating:self.transcriptMode];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self stopTimer];
    [self.miniEqualizerView setAnimating:NO];
}

- (void)dealloc {
    [self stopTimer];
    [self.miniEqualizerView setAnimating:NO];
    [self unbindRecordListener];
}

- (NSString *)effectiveDeviceId {
    if (self.selectedChannel == ThingAudioRecordChannelMicro) {
        return @"PHONE";
    }
    if (self.hardwareDeviceId.length > 0 && [self deviceSupportsRecording:self.hardwareDeviceId]) {
        return self.hardwareDeviceId;
    }
    return self.deviceId.length > 0 ? self.deviceId : @"PHONE";
}

- (BOOL)deviceSupportsRecording:(NSString *)deviceId {
    if (deviceId.length == 0 || [deviceId.uppercaseString isEqualToString:@"PHONE"]) {
        return YES;
    }
    ThingSmartDeviceModel *model = [ThingSmartDevice deviceWithDeviceId:deviceId].deviceModel;
    if (!model) { return NO; }
    id supportVal = model.configMetas[@"tyabim4spe"];
    return ([supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1);
}

- (void)bindRecordListenerForDeviceId:(NSString *)deviceId {
    if (deviceId.length == 0) { return; }
    if ([self.listenerDeviceId isEqualToString:deviceId]) { return; }
    [self unbindRecordListener];
    [[ThingAudioDetectManagerNative sharedInstance] addRecordListener:self deviceId:deviceId];
    self.listenerDeviceId = deviceId;
}

- (void)unbindRecordListener {
    if (self.listenerDeviceId.length > 0) {
        [[ThingAudioDetectManagerNative sharedInstance] removeRecordListener:self deviceId:self.listenerDeviceId];
        self.listenerDeviceId = nil;
    }
}

#pragma mark - UI Setup

- (void)setupUI {
    UIColor *inkColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    // Custom header: left chevron.down, center "录音" / "实时转写"
    UIView *navBar = [[UIView alloc] init];
    navBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:navBar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = inkColor;
    [backBtn addTarget:self action:@selector(handleDismiss) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.navTitleLabel = [[UILabel alloc] init];
    self.navTitleLabel.text = self.transcriptMode ? @"实时转写" : @"录音";
    self.navTitleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    self.navTitleLabel.textColor = inkColor;
    self.navTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    [navBar addSubview:backBtn];
    [navBar addSubview:self.navTitleLabel];

    // Slim conditional pre-check warning banner (hidden when ready)
    self.precheckBanner = [[UIView alloc] init];
    self.precheckBanner.backgroundColor = [AINoteTheme warningSoftBgColor];
    self.precheckBanner.layer.cornerRadius = 10;
    self.precheckBanner.clipsToBounds = YES;
    self.precheckBanner.alpha = 0;
    self.precheckBanner.userInteractionEnabled = NO;
    self.precheckBanner.translatesAutoresizingMaskIntoConstraints = NO;
    UITapGestureRecognizer *bannerTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handlePrecheckAction)];
    [self.precheckBanner addGestureRecognizer:bannerTap];
    [self.view addSubview:self.precheckBanner];

    self.precheckLabel = [[UILabel alloc] init];
    self.precheckLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.precheckLabel.textColor = [AINoteTheme warningColor];
    self.precheckLabel.numberOfLines = 1;
    self.precheckLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.precheckLabel.userInteractionEnabled = NO;
    self.precheckLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.precheckActionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.precheckActionButton setTitle:@"去处理" forState:UIControlStateNormal];
    [self.precheckActionButton setTitleColor:[AINoteTheme primaryColor] forState:UIControlStateNormal];
    self.precheckActionButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    self.precheckActionButton.contentEdgeInsets = UIEdgeInsetsMake(0, 8, 0, 8);
    [self.precheckActionButton setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.precheckActionButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.precheckActionButton addTarget:self action:@selector(handlePrecheckAction) forControlEvents:UIControlEventTouchUpInside];
    self.precheckActionButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.precheckBanner addSubview:self.precheckLabel];
    [self.precheckBanner addSubview:self.precheckActionButton];

    // Bottom dock + AI disclaimer footer
    UIView *dock = [[UIView alloc] init];
    dock.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:dock];

    self.sourceSwitchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *srcCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    [self.sourceSwitchButton setImage:[UIImage systemImageNamed:@"iphone.radiowaves.left.and.right" withConfiguration:srcCfg] forState:UIControlStateNormal];
    self.sourceSwitchButton.tintColor = inkColor;
    [self.sourceSwitchButton addTarget:self action:@selector(handlePickChannel) forControlEvents:UIControlEventTouchUpInside];
    self.sourceSwitchButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.centerControlButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.centerControlButton.layer.cornerRadius = 28;
    self.centerControlButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.centerControlButton addTarget:self action:@selector(handleCenterControlTap) forControlEvents:UIControlEventTouchUpInside];

    self.finishButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.finishButton setTitle:@"完成" forState:UIControlStateNormal];
    [self.finishButton setTitleColor:brandBlue forState:UIControlStateNormal];
    self.finishButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [self.finishButton addTarget:self action:@selector(handleFinishTap) forControlEvents:UIControlEventTouchUpInside];
    self.finishButton.translatesAutoresizingMaskIntoConstraints = NO;

    [dock addSubview:self.sourceSwitchButton];
    [dock addSubview:self.centerControlButton];
    [dock addSubview:self.finishButton];

    self.aiFooterLabel = [[UILabel alloc] init];
    self.aiFooterLabel.text = @"内容由AI生成";
    self.aiFooterLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    self.aiFooterLabel.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    self.aiFooterLabel.textAlignment = NSTextAlignmentCenter;
    self.aiFooterLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.aiFooterLabel];

    // -------- Mode 1: Waveform view container --------
    self.waveformContainer = [[UIView alloc] init];
    self.waveformContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.waveformContainer];

    self.timerLabel = [[UILabel alloc] init];
    self.timerLabel.text = @"00:00:00";
    self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:48 weight:UIFontWeightMedium];
    self.timerLabel.textColor = inkColor;
    self.timerLabel.textAlignment = NSTextAlignmentCenter;
    self.timerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.waveformContainer addSubview:self.timerLabel];

    self.waveformView = [[AINoteScrollingWaveformView alloc] init];
    self.waveformView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.waveformContainer addSubview:self.waveformView];

    self.aiTranscriptPillButton = [AINoteGradientPillButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *sparkCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    [self.aiTranscriptPillButton setImage:[UIImage systemImageNamed:@"sparkles" withConfiguration:sparkCfg] forState:UIControlStateNormal];
    [self.aiTranscriptPillButton setTitle:@" AI 实时转写" forState:UIControlStateNormal];
    [self.aiTranscriptPillButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.aiTranscriptPillButton.tintColor = UIColor.whiteColor;
    self.aiTranscriptPillButton.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    self.aiTranscriptPillButton.contentEdgeInsets = UIEdgeInsetsMake(0, 20, 0, 22);
    [self.aiTranscriptPillButton addTarget:self action:@selector(handleEnterTranscriptMode) forControlEvents:UIControlEventTouchUpInside];
    self.aiTranscriptPillButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.waveformContainer addSubview:self.aiTranscriptPillButton];

    // -------- Mode 2: Full-height Realtime Transcript Card (no waveform!) --------
    self.transcriptCard = [[UIView alloc] init];
    self.transcriptCard.backgroundColor = UIColor.whiteColor;
    self.transcriptCard.layer.cornerRadius = 20;
    self.transcriptCard.layer.masksToBounds = YES;
    self.transcriptCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.transcriptCard];

    self.cardTitleLabel = [[UILabel alloc] init];
    self.cardTitleLabel.text = @"实时转写";
    self.cardTitleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.cardTitleLabel.textColor = brandBlue;
    self.cardTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.closeCardBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.closeCardBtn.backgroundColor = [UIColor colorWithRed:0xF1/255.0 green:0xF3/255.0 blue:0xF6/255.0 alpha:1.0];
    self.closeCardBtn.layer.cornerRadius = 13;
    UIImageSymbolConfiguration *xCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightBold];
    [self.closeCardBtn setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:xCfg] forState:UIControlStateNormal];
    self.closeCardBtn.tintColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    [self.closeCardBtn addTarget:self action:@selector(handleExitTranscriptMode) forControlEvents:UIControlEventTouchUpInside];
    self.closeCardBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *cardDivider = [[UIView alloc] init];
    cardDivider.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF5/255.0 alpha:1.0];
    cardDivider.translatesAutoresizingMaskIntoConstraints = NO;

    self.miniEqualizerView = [[AINoteMiniEqualizerView alloc] init];
    self.miniEqualizerView.translatesAutoresizingMaskIntoConstraints = NO;

    self.inlineTimerLabel = [[UILabel alloc] init];
    self.inlineTimerLabel.text = @"00:00:00";
    self.inlineTimerLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightMedium];
    self.inlineTimerLabel.textColor = inkColor;
    self.inlineTimerLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.inlineStateBadge = [[UILabel alloc] init];
    self.inlineStateBadge.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    self.inlineStateBadge.layer.cornerRadius = 9;
    self.inlineStateBadge.layer.masksToBounds = YES;
    self.inlineStateBadge.textAlignment = NSTextAlignmentCenter;
    self.inlineStateBadge.hidden = YES;
    self.inlineStateBadge.translatesAutoresizingMaskIntoConstraints = NO;

    self.transcriptTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.transcriptTableView.backgroundColor = UIColor.clearColor;
    self.transcriptTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.transcriptTableView.dataSource = self;
    self.transcriptTableView.delegate = self;
    self.transcriptTableView.contentInset = UIEdgeInsetsMake(6, 0, 12, 0);
    self.transcriptTableView.translatesAutoresizingMaskIntoConstraints = NO;

    self.emptyTranscriptLabel = [[UILabel alloc] init];
    self.emptyTranscriptLabel.text = @"准确选择语言，音频将实时转写为文本。";
    self.emptyTranscriptLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    self.emptyTranscriptLabel.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
    self.emptyTranscriptLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyTranscriptLabel.numberOfLines = 0;
    self.emptyTranscriptLabel.translatesAutoresizingMaskIntoConstraints = NO;

    // Bottom language bar inside card: [中文（简体） ⌄]  [ → ]  [不翻译 ⌄]
    UIView *langBar = [[UIView alloc] init];
    langBar.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *langChevCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
    UIImage *langChevImg = [UIImage systemImageNamed:@"chevron.down" withConfiguration:langChevCfg];

    self.sourceLanguageBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sourceLanguageBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [self.sourceLanguageBtn setTitleColor:inkColor forState:UIControlStateNormal];
    [self.sourceLanguageBtn setImage:langChevImg forState:UIControlStateNormal];
    self.sourceLanguageBtn.tintColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    self.sourceLanguageBtn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.sourceLanguageBtn.imageEdgeInsets = UIEdgeInsetsMake(1, 5, 0, -5);
    [self.sourceLanguageBtn addTarget:self action:@selector(handlePickSourceLanguage) forControlEvents:UIControlEventTouchUpInside];
    self.sourceLanguageBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *arrowPill = [[UIView alloc] init];
    arrowPill.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
    arrowPill.layer.cornerRadius = 11;
    arrowPill.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *arrCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightBold];
    UIImageView *arrIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.right" withConfiguration:arrCfg]];
    arrIcon.tintColor = inkColor;
    arrIcon.translatesAutoresizingMaskIntoConstraints = NO;
    [arrowPill addSubview:arrIcon];

    self.targetLanguageBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.targetLanguageBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    self.targetLanguageBtn.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.targetLanguageBtn setImage:langChevImg forState:UIControlStateNormal];
    self.targetLanguageBtn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.targetLanguageBtn.imageEdgeInsets = UIEdgeInsetsMake(1, 5, 0, -5);
    [self.targetLanguageBtn addTarget:self action:@selector(handlePickTargetLanguage) forControlEvents:UIControlEventTouchUpInside];
    self.targetLanguageBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.ttsToggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.ttsToggleButton.accessibilityLabel = @"TTS 播报";
    self.ttsToggleButton.hidden = YES;
    [self.ttsToggleButton addTarget:self action:@selector(handleToggleTTS) forControlEvents:UIControlEventTouchUpInside];
    self.ttsToggleButton.translatesAutoresizingMaskIntoConstraints = NO;

    [langBar addSubview:self.sourceLanguageBtn];
    [langBar addSubview:arrowPill];
    [langBar addSubview:self.targetLanguageBtn];
    [langBar addSubview:self.ttsToggleButton];

    [self.transcriptCard addSubview:self.cardTitleLabel];
    [self.transcriptCard addSubview:self.closeCardBtn];
    [self.transcriptCard addSubview:cardDivider];
    [self.transcriptCard addSubview:self.miniEqualizerView];
    [self.transcriptCard addSubview:self.inlineTimerLabel];
    [self.transcriptCard addSubview:self.inlineStateBadge];
    [self.transcriptCard addSubview:self.transcriptTableView];
    [self.transcriptCard addSubview:self.emptyTranscriptLabel];
    [self.transcriptCard addSubview:langBar];

    self.precheckHeightConstraint = [self.precheckBanner.heightAnchor constraintEqualToConstant:0];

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

        [self.navTitleLabel.centerXAnchor constraintEqualToAnchor:navBar.centerXAnchor],
        [self.navTitleLabel.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],

        // Precheck banner
        [self.precheckBanner.topAnchor constraintEqualToAnchor:navBar.bottomAnchor constant:6],
        [self.precheckBanner.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [self.precheckBanner.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        self.precheckHeightConstraint,

        [self.precheckLabel.leadingAnchor constraintEqualToAnchor:self.precheckBanner.leadingAnchor constant:12],
        [self.precheckLabel.centerYAnchor constraintEqualToAnchor:self.precheckBanner.centerYAnchor],
        [self.precheckLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.precheckActionButton.leadingAnchor constant:-8],

        [self.precheckActionButton.trailingAnchor constraintEqualToAnchor:self.precheckBanner.trailingAnchor constant:-4],
        [self.precheckActionButton.centerYAnchor constraintEqualToAnchor:self.precheckBanner.centerYAnchor],
        [self.precheckActionButton.heightAnchor constraintEqualToConstant:36],

        // Footer disclaimer
        [self.aiFooterLabel.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-6],
        [self.aiFooterLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],

        // Bottom dock
        [dock.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [dock.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [dock.bottomAnchor constraintEqualToAnchor:self.aiFooterLabel.topAnchor constant:-10],
        [dock.heightAnchor constraintEqualToConstant:64],

        [self.centerControlButton.centerXAnchor constraintEqualToAnchor:dock.centerXAnchor],
        [self.centerControlButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.centerControlButton.widthAnchor constraintEqualToConstant:136],
        [self.centerControlButton.heightAnchor constraintEqualToConstant:56],

        [self.sourceSwitchButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.sourceSwitchButton.leadingAnchor constraintEqualToAnchor:dock.leadingAnchor constant:38],
        [self.sourceSwitchButton.widthAnchor constraintEqualToConstant:44],
        [self.sourceSwitchButton.heightAnchor constraintEqualToConstant:44],

        [self.finishButton.centerYAnchor constraintEqualToAnchor:dock.centerYAnchor],
        [self.finishButton.trailingAnchor constraintEqualToAnchor:dock.trailingAnchor constant:-36],
        [self.finishButton.widthAnchor constraintGreaterThanOrEqualToConstant:48],
        [self.finishButton.heightAnchor constraintEqualToConstant:44],

        // Waveform container
        [self.waveformContainer.topAnchor constraintEqualToAnchor:self.precheckBanner.bottomAnchor constant:4],
        [self.waveformContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.waveformContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.waveformContainer.bottomAnchor constraintEqualToAnchor:dock.topAnchor],

        [self.timerLabel.topAnchor constraintEqualToAnchor:self.waveformContainer.topAnchor constant:84],
        [self.timerLabel.leadingAnchor constraintEqualToAnchor:self.waveformContainer.leadingAnchor constant:20],
        [self.timerLabel.trailingAnchor constraintEqualToAnchor:self.waveformContainer.trailingAnchor constant:-20],

        [self.waveformView.topAnchor constraintEqualToAnchor:self.timerLabel.bottomAnchor constant:44],
        [self.waveformView.leadingAnchor constraintEqualToAnchor:self.waveformContainer.leadingAnchor],
        [self.waveformView.trailingAnchor constraintEqualToAnchor:self.waveformContainer.trailingAnchor],
        [self.waveformView.heightAnchor constraintEqualToConstant:210],

        [self.aiTranscriptPillButton.centerXAnchor constraintEqualToAnchor:self.waveformContainer.centerXAnchor],
        [self.aiTranscriptPillButton.bottomAnchor constraintEqualToAnchor:self.waveformContainer.bottomAnchor constant:-30],
        [self.aiTranscriptPillButton.heightAnchor constraintEqualToConstant:44],

        // Full-screen Realtime Transcript Card
        [self.transcriptCard.topAnchor constraintEqualToAnchor:self.precheckBanner.bottomAnchor constant:8],
        [self.transcriptCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [self.transcriptCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        [self.transcriptCard.bottomAnchor constraintEqualToAnchor:dock.topAnchor constant:-14],

        [self.cardTitleLabel.leadingAnchor constraintEqualToAnchor:self.transcriptCard.leadingAnchor constant:18],
        [self.cardTitleLabel.topAnchor constraintEqualToAnchor:self.transcriptCard.topAnchor constant:16],
        [self.cardTitleLabel.heightAnchor constraintEqualToConstant:24],

        [self.closeCardBtn.trailingAnchor constraintEqualToAnchor:self.transcriptCard.trailingAnchor constant:-14],
        [self.closeCardBtn.centerYAnchor constraintEqualToAnchor:self.cardTitleLabel.centerYAnchor],
        [self.closeCardBtn.widthAnchor constraintEqualToConstant:26],
        [self.closeCardBtn.heightAnchor constraintEqualToConstant:26],

        [cardDivider.topAnchor constraintEqualToAnchor:self.cardTitleLabel.bottomAnchor constant:12],
        [cardDivider.leadingAnchor constraintEqualToAnchor:self.transcriptCard.leadingAnchor constant:14],
        [cardDivider.trailingAnchor constraintEqualToAnchor:self.transcriptCard.trailingAnchor constant:-14],
        [cardDivider.heightAnchor constraintEqualToConstant:1],

        [self.miniEqualizerView.leadingAnchor constraintEqualToAnchor:self.transcriptCard.leadingAnchor constant:18],
        [self.miniEqualizerView.topAnchor constraintEqualToAnchor:cardDivider.bottomAnchor constant:14],
        [self.miniEqualizerView.heightAnchor constraintEqualToConstant:20],

        [self.inlineTimerLabel.leadingAnchor constraintEqualToAnchor:self.miniEqualizerView.trailingAnchor constant:8],
        [self.inlineTimerLabel.centerYAnchor constraintEqualToAnchor:self.miniEqualizerView.centerYAnchor],

        [self.inlineStateBadge.leadingAnchor constraintEqualToAnchor:self.inlineTimerLabel.trailingAnchor constant:10],
        [self.inlineStateBadge.centerYAnchor constraintEqualToAnchor:self.inlineTimerLabel.centerYAnchor],
        [self.inlineStateBadge.heightAnchor constraintEqualToConstant:18],

        [self.transcriptTableView.topAnchor constraintEqualToAnchor:self.miniEqualizerView.bottomAnchor constant:10],
        [self.transcriptTableView.leadingAnchor constraintEqualToAnchor:self.transcriptCard.leadingAnchor],
        [self.transcriptTableView.trailingAnchor constraintEqualToAnchor:self.transcriptCard.trailingAnchor],
        [self.transcriptTableView.bottomAnchor constraintEqualToAnchor:langBar.topAnchor constant:-6],

        [self.emptyTranscriptLabel.centerXAnchor constraintEqualToAnchor:self.transcriptTableView.centerXAnchor],
        [self.emptyTranscriptLabel.centerYAnchor constraintEqualToAnchor:self.transcriptTableView.centerYAnchor],
        [self.emptyTranscriptLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.transcriptCard.leadingAnchor constant:24],
        [self.emptyTranscriptLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.transcriptCard.trailingAnchor constant:-24],

        [langBar.leadingAnchor constraintEqualToAnchor:self.transcriptCard.leadingAnchor constant:16],
        [langBar.trailingAnchor constraintEqualToAnchor:self.transcriptCard.trailingAnchor constant:-16],
        [langBar.bottomAnchor constraintEqualToAnchor:self.transcriptCard.bottomAnchor constant:-14],
        [langBar.heightAnchor constraintEqualToConstant:36],

        [arrowPill.centerXAnchor constraintEqualToAnchor:langBar.centerXAnchor],
        [arrowPill.centerYAnchor constraintEqualToAnchor:langBar.centerYAnchor],
        [arrowPill.widthAnchor constraintEqualToConstant:32],
        [arrowPill.heightAnchor constraintEqualToConstant:22],

        [arrIcon.centerXAnchor constraintEqualToAnchor:arrowPill.centerXAnchor],
        [arrIcon.centerYAnchor constraintEqualToAnchor:arrowPill.centerYAnchor],

        [self.sourceLanguageBtn.centerYAnchor constraintEqualToAnchor:langBar.centerYAnchor],
        [self.sourceLanguageBtn.trailingAnchor constraintEqualToAnchor:arrowPill.leadingAnchor constant:-18],
        [self.sourceLanguageBtn.leadingAnchor constraintGreaterThanOrEqualToAnchor:langBar.leadingAnchor],

        [self.targetLanguageBtn.centerYAnchor constraintEqualToAnchor:langBar.centerYAnchor],
        [self.targetLanguageBtn.leadingAnchor constraintEqualToAnchor:arrowPill.trailingAnchor constant:18],
        [self.targetLanguageBtn.trailingAnchor constraintLessThanOrEqualToAnchor:self.ttsToggleButton.leadingAnchor constant:-6],

        [self.ttsToggleButton.trailingAnchor constraintEqualToAnchor:langBar.trailingAnchor],
        [self.ttsToggleButton.centerYAnchor constraintEqualToAnchor:langBar.centerYAnchor],
        [self.ttsToggleButton.widthAnchor constraintEqualToConstant:36],
        [self.ttsToggleButton.heightAnchor constraintEqualToConstant:36],
    ]];

    [self updateSourceSwitchButtonIcon];
    [self updateLanguageButtonsUI];
    [self updateCardTabUI];
    [self applyTranscriptModeAnimated:NO];

    [self updateControlsForState];
}

#pragma mark - Configuration & Pre-check

- (void)restoreExistingTaskIfAny {
    NSString *effectiveId = [self effectiveDeviceId];
    ThingAudioRecordObject *task = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:effectiveId];
    if (!task && self.hardwareDeviceId.length > 0 && ![self.hardwareDeviceId isEqualToString:effectiveId]) {
        task = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:self.hardwareDeviceId];
        if (task && (task.state == ThingAudioRecordStateOngoing || task.state == ThingAudioRecordStatePaused)) {
            self.deviceId = self.hardwareDeviceId;
            self.deviceName = self.hardwareDeviceName ?: self.hardwareDeviceId;
            self.selectedChannel = ThingAudioRecordChannelBt;
            [self updateSourceSwitchButtonIcon];
            [self bindRecordListenerForDeviceId:self.hardwareDeviceId];
        }
    }
    if (task && (task.state == ThingAudioRecordStateOngoing || task.state == ThingAudioRecordStatePaused)) {
        self.recordState = task.state;
        self.elapsedMs = task.userRecordDuration;
        if (task.originalLanguage.length > 0) {
            self.sourceLanguageCode = task.originalLanguage;
        }
        if (task.needTranslate && task.targetLanguage.length > 0) {
            self.targetLanguageCode = task.targetLanguage;
        }
        self.ttsEnabled = [self isTranslationEnabled] && task.needTts;
        [self updateLanguageButtonsUI];
        NSString *timerText = [self formatFullTimerMs:self.elapsedMs];
        self.timerLabel.text = timerText;
        self.inlineTimerLabel.text = timerText;
        self.waveformView.elapsedSeconds = self.elapsedMs / 1000.0;
        [self updateControlsForState];
        if (task.state == ThingAudioRecordStateOngoing) {
            [self startTimer];
        }
    }
}

- (void)loadConfigurationAndPrecheck {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        weakSelf.ownerId = homeId > 0 ? [NSString stringWithFormat:@"%lld", homeId] : @"";
        if (homeId > 0) {
            id<ThingFamilyProtocol> familyImpl = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
            long long currentId = (familyImpl && [familyImpl respondsToSelector:@selector(currentFamilyId)]) ? [familyImpl currentFamilyId] : 0;
            if (currentId <= 0 && familyImpl && [familyImpl respondsToSelector:@selector(updateCurrentFamilyId:)]) {
                NSLog(@"[AINoteRecording] syncing ThingFamilyProtocol currentFamilyId=%lld", homeId);
                [familyImpl updateCurrentFamilyId:homeId];
            }
        }
        [weakSelf runAvailabilityPrecheck];
    }];

    [[ThingAudioConfigurationManager sharedInstance] getSupportedLanguagesForScene:ThingAudioSceneRealtime
                                                                           success:^(NSArray<ThingAudioLanguageItem *> * _Nonnull languages) {
        weakSelf.supportedLanguages = languages ?: @[];
        [weakSelf updateLanguageButtonsUI];
    } failure:^(NSError * _Nonnull error) {
        // Keep default fallback language list
    }];
}

- (void)runAvailabilityPrecheck {
    NSString *effectiveId = [self effectiveDeviceId];
    BOOL isPhone = [effectiveId.uppercaseString isEqualToString:@"PHONE"];
    ThingAudioBusinessContext *ctx = [[ThingAudioBusinessContext alloc] init];
    ctx.ownerId = self.ownerId ?: @"";
    ctx.deviceId = effectiveId;
    ctx.businessType = ThingAudioBusinessTypeNote;
    ctx.source = isPhone ? ThingAudioSourceTypePhone : ThingAudioSourceTypeDevice;

    ThingAudioAvailabilityRequest *req = [[ThingAudioAvailabilityRequest alloc] init];
    req.context = ctx;
    req.requiredPermissions = @[@(ThingAudioPermissionTypeMicrophone)];
    req.requiredAgreementTypes = @[];
    req.checkDeviceCapability = !isPhone;
    req.checkBenefit = (self.ownerId.length > 0);

    __weak typeof(self) weakSelf = self;
    [[ThingAudioAuthorizationManager sharedInstance] checkAvailabilityWithRequest:req completion:^(ThingAudioAvailabilityResult * _Nonnull result) {
        weakSelf.lastAvailability = result;
        BOOL showWarning = !result.available;
        weakSelf.precheckHeightConstraint.constant = showWarning ? 36 : 0;
        weakSelf.precheckBanner.alpha = showWarning ? 1.0 : 0.0;
        weakSelf.precheckBanner.userInteractionEnabled = showWarning;
        weakSelf.precheckActionButton.enabled = showWarning && !weakSelf.handlingPrecheckAction;
        if (showWarning) {
            NSString *reason = [weakSelf localizedPrecheckReason:result];
            weakSelf.precheckLabel.text = [NSString stringWithFormat:@"待处理：%@", reason];
            [weakSelf.precheckActionButton setTitle:[weakSelf actionTitleForSuggestedAction:result.suggestedAction]
                                           forState:UIControlStateNormal];
        }
    }];
}

- (NSString *)localizedPrecheckReason:(ThingAudioAvailabilityResult *)result {
    switch (result.suggestedAction) {
        case ThingAudioAvailabilitySuggestedActionRequestPermission:
            return @"尚未授予麦克风权限";
        case ThingAudioAvailabilitySuggestedActionOpenSystemSettings:
            return @"麦克风权限已关闭，请前往设置开启";
        case ThingAudioAvailabilitySuggestedActionConnectDevice:
            return @"所选硬件设备离线，可切换至手机录音";
        case ThingAudioAvailabilitySuggestedActionSwitchSource:
            return @"所选设备暂不支持录音，可切换至手机";
        case ThingAudioAvailabilitySuggestedActionPurchaseBenefit:
            return @"当前权益额度不足";
        default:
            return result.unavailableReasons.firstObject ?: @"部分条件尚未满足";
    }
}

- (NSString *)actionTitleForSuggestedAction:(ThingAudioAvailabilitySuggestedAction)action {
    switch (action) {
        case ThingAudioAvailabilitySuggestedActionOpenSystemSettings: return @"去设置";
        case ThingAudioAvailabilitySuggestedActionSwitchSource:
        case ThingAudioAvailabilitySuggestedActionConnectDevice: return @"切手机";
        default: return @"去处理";
    }
}

- (void)handlePrecheckAction {
    if (self.handlingPrecheckAction || !self.precheckBanner.userInteractionEnabled) {
        return;
    }
    ThingAudioAvailabilitySuggestedAction action = self.lastAvailability.suggestedAction;
    __weak typeof(self) weakSelf = self;
    if (action == ThingAudioAvailabilitySuggestedActionRequestPermission) {
        self.handlingPrecheckAction = YES;
        self.precheckActionButton.enabled = NO;
        [[ThingAudioAuthorizationManager sharedInstance] requestPermissionForType:ThingAudioPermissionTypeMicrophone completion:^(ThingAudioPermissionStatus status, NSError * _Nullable error) {
            weakSelf.handlingPrecheckAction = NO;
            weakSelf.precheckActionButton.enabled = YES;
            if (error) {
                [weakSelf showMessage:error.localizedDescription ?: @"麦克风权限申请失败"];
            }
            [weakSelf runAvailabilityPrecheck];
        }];
    } else if (action == ThingAudioAvailabilitySuggestedActionOpenSystemSettings) {
        NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
        if (url) { [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil]; }
    } else if (action == ThingAudioAvailabilitySuggestedActionSwitchSource ||
               action == ThingAudioAvailabilitySuggestedActionConnectDevice) {
        [self applyChannel:ThingAudioRecordChannelMicro];
        [self showMessage:@"已切换为手机麦克风"];
    } else {
        NSString *msg = self.lastAvailability.unavailableReasons.firstObject ?: @"请检查权限、设备或权益状态";
        [self showMessage:msg];
        [self runAvailabilityPrecheck];
    }
}

#pragma mark - Actions

- (void)handleDismiss {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)handleEnterTranscriptMode {
    self.transcriptMode = YES;
    [self applyTranscriptModeAnimated:YES];
}

- (void)handleExitTranscriptMode {
    self.transcriptMode = NO;
    [self applyTranscriptModeAnimated:YES];
}

- (void)applyTranscriptModeAnimated:(BOOL)animated {
    self.navTitleLabel.text = self.transcriptMode ? @"实时转写" : @"录音";
    void (^updates)(void) = ^{
        self.waveformContainer.alpha = self.transcriptMode ? 0.0 : 1.0;
        self.transcriptCard.alpha = self.transcriptMode ? 1.0 : 0.0;
    };
    void (^completion)(BOOL) = ^(BOOL finished) {
        self.waveformContainer.hidden = self.transcriptMode;
        self.transcriptCard.hidden = !self.transcriptMode;
    };
    self.waveformContainer.hidden = NO;
    self.transcriptCard.hidden = NO;
    if (animated) {
        [UIView animateWithDuration:0.22 animations:updates completion:completion];
    } else {
        updates();
        completion(YES);
    }
    [self.miniEqualizerView setAnimating:(self.transcriptMode && self.recordState == ThingAudioRecordStateOngoing)];
}

- (void)updateCardTabUI {
    self.transcriptTableView.hidden = NO;
    self.emptyTranscriptLabel.hidden = (self.utterances.count > 0);
}

- (void)updateSourceSwitchButtonIcon {
    UIImageSymbolConfiguration *srcCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    NSString *symbol = @"iphone.radiowaves.left.and.right";
    if (self.selectedChannel == ThingAudioRecordChannelBt) {
        symbol = @"airpodspro";
    } else if (self.selectedChannel == ThingAudioRecordChannelOpus) {
        symbol = @"rectangle.portrait";
    }
    [self.sourceSwitchButton setImage:[UIImage systemImageNamed:symbol withConfiguration:srcCfg] forState:UIControlStateNormal];
}

- (NSString *)displayNameForLanguageCode:(nullable NSString *)code {
    if (code.length == 0) { return @"不翻译"; }
    NSString *normalizedCode = code.lowercaseString;
    for (ThingAudioLanguageItem *item in self.supportedLanguages) {
        if ([item.code.lowercaseString isEqualToString:normalizedCode]) {
            if (item.name.length > 0 && ![item.name.lowercaseString isEqualToString:normalizedCode]) {
                return item.name;
            }
            if (item.selfDescribing.length > 0 && ![item.selfDescribing.lowercaseString isEqualToString:normalizedCode]) {
                return item.selfDescribing;
            }
        }
    }
    NSDictionary<NSString *, NSString *> *fallback = @{
        @"zh": @"中文（简体）",
        @"zh-hans": @"中文（简体）",
        @"zh-tw": @"中文（繁体）",
        @"zh-hant": @"中文（繁体）",
        @"en": @"英语",
        @"ja": @"日语",
        @"ko": @"韩语",
        @"fr": @"法语",
        @"de": @"德语",
        @"es": @"西班牙语",
        @"ru": @"俄语",
        @"pt": @"葡萄牙语",
        @"it": @"意大利语",
        @"ar": @"阿拉伯语",
    };
    return fallback[normalizedCode] ?: code;
}

- (BOOL)isTranslationEnabled {
    NSString *originLang = self.sourceLanguageCode.length > 0 ? self.sourceLanguageCode : @"zh";
    return (self.targetLanguageCode.length > 0 && ![self.targetLanguageCode isEqualToString:originLang]);
}

- (void)updateTTSButtonUI {
    BOOL showTTS = [self isTranslationEnabled];
    if (!showTTS) {
        self.ttsEnabled = NO;
    }
    self.ttsToggleButton.hidden = !showTTS;
    if (!showTTS) {
        return;
    }
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *inkColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    UIImageSymbolConfiguration *spCfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    NSString *symbol = self.ttsEnabled ? @"speaker.wave.2.fill" : @"speaker.slash";
    [self.ttsToggleButton setImage:[UIImage systemImageNamed:symbol withConfiguration:spCfg] forState:UIControlStateNormal];
    self.ttsToggleButton.tintColor = self.ttsEnabled ? brandBlue : inkColor;
}

- (void)updateLanguageButtonsUI {
    [self.sourceLanguageBtn setTitle:[self displayNameForLanguageCode:self.sourceLanguageCode] forState:UIControlStateNormal];
    BOOL hasTarget = [self isTranslationEnabled];
    [self.targetLanguageBtn setTitle:[self displayNameForLanguageCode:hasTarget ? self.targetLanguageCode : nil] forState:UIControlStateNormal];
    UIColor *activeInk = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *mutedGray = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    [self.targetLanguageBtn setTitleColor:(hasTarget ? activeInk : mutedGray) forState:UIControlStateNormal];
    self.targetLanguageBtn.tintColor = hasTarget ? [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0] : mutedGray;
    [self updateTTSButtonUI];
}

- (ThingAudioRecordConfig *)buildRealtimeConfigForDeviceId:(NSString *)effectiveDeviceId {
    BOOL isPhone = [effectiveDeviceId.uppercaseString isEqualToString:@"PHONE"];
    NSString *originLang = self.sourceLanguageCode.length > 0 ? self.sourceLanguageCode : @"zh";
    BOOL needTranslate = [self isTranslationEnabled];
    BOOL needTTS = needTranslate && self.ttsEnabled;

    ThingAudioRecordConfig *config = [[ThingAudioConfigurationManager sharedInstance]
        recordingConfigForScene:ThingAudioSceneRealtime
                       deviceId:isPhone ? nil : effectiveDeviceId
                 sourceLanguage:originLang
                 targetLanguage:needTranslate ? self.targetLanguageCode : nil];
    ThingAudioSource source = isPhone ? ThingSystemMic16KMono : ThingEarPhonePro16KMono;
    config.audioSource = source;
    config.audioSourceList = @[@(source)];
    config.ttsPlaybackMode = @(ThingAudioTtsPlaybackModeImmediate);
    config.needAutoRecognize = NO;
    config.startLivingStatus = 0;
    config.needAmplitude = YES;
    config.needAsr = YES;
    config.needTranslate = needTranslate;
    config.needTTS = needTTS;
    config.businessType = ThingAudioBusinessTypeNote;
    config.audio3AConfig = [ThingAudio3AConfig optimalConfigForSupportTTS:needTTS];
    if (needTTS) {
        ThingAudioTTSOutput ttsOutput = isPhone ? ThingAudioTTSOutput_SYSTEM_MIC : ThingAudioTTSOutput_DEVICE;
        ThingAudioTTSEncode ttsEncode = isPhone ? ThingAudioTTSEncode_DEFAULT : ThingAudioTTSEncode_OPUS_SILK;
        NSString *ttsDevId = isPhone ? @"" : effectiveDeviceId;
        config.ttsConfig = [[ThingAudioTTSConfig alloc] initTtsConfigWith:ttsOutput
                                                                   encode:ttsEncode
                                                                  channel:ThingAudioTTSOutputChannel_DEFAULT
                                                                 deviceId:ttsDevId];
    } else {
        config.ttsConfig = nil;
    }
    return config;
}

- (void)handleToggleTTS {
    if (![self isTranslationEnabled]) {
        return;
    }
    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [gen impactOccurred];
    }
    self.ttsEnabled = !self.ttsEnabled;
    [self updateTTSButtonUI];
    NSLog(@"[AINoteRecording] toggle TTS -> %d", self.ttsEnabled);
    if (self.recordState == ThingAudioRecordStateOngoing || self.recordState == ThingAudioRecordStatePaused) {
        [self pushUpdatedLanguagesIfRecording];
    } else {
        [self showMessage:self.ttsEnabled ? @"已开启 TTS 播报" : @"已关闭 TTS 播报"];
    }
}

- (void)pushUpdatedLanguagesIfRecording {
    if (self.recordState != ThingAudioRecordStateOngoing && self.recordState != ThingAudioRecordStatePaused) {
        return;
    }
    NSString *effectiveDeviceId = [self effectiveDeviceId];
    ThingAudioRecordConfig *config = [self buildRealtimeConfigForDeviceId:effectiveDeviceId];
    NSLog(@"[AINoteRecording] updateParams dev=%@ orig=%@ target=%@ trans=%d tts=%d",
          effectiveDeviceId, config.originalLanguage ?: @"(nil)", config.targetLanguage ?: @"(nil)", config.needTranslate, config.needTTS);
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] updateParamsWithDeviceId:effectiveDeviceId
                                                                      config:config
                                                                     success:^{
        NSLog(@"[AINoteRecording] updateParams success");
    } failure:^(NSError * _Nonnull error) {
        NSLog(@"[AINoteRecording] updateParams failure code=%ld desc=%@", (long)error.code, error.localizedDescription);
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.lastProcessErrorText = [NSString stringWithFormat:@"更新参数失败（%ld）：%@",
                                             (long)error.code, error.localizedDescription ?: @"未知错误"];
            [weakSelf refreshEmptyTranscriptLabel];
        });
    }];
}

- (void)handlePickSourceLanguage {
    [self presentLanguagePickerWithTitle:@"选择源语言" includeNone:NO current:self.sourceLanguageCode onSelect:^(NSString * _Nullable code) {
        if (code.length == 0) { return; }
        self.sourceLanguageCode = code;
        [self updateLanguageButtonsUI];
        [self pushUpdatedLanguagesIfRecording];
    }];
}

- (void)handlePickTargetLanguage {
    [self presentLanguagePickerWithTitle:@"选择翻译语言" includeNone:YES current:self.targetLanguageCode onSelect:^(NSString * _Nullable code) {
        self.targetLanguageCode = (code.length > 0) ? code : nil;
        [self updateLanguageButtonsUI];
        [self pushUpdatedLanguagesIfRecording];
    }];
}

- (void)presentLanguagePickerWithTitle:(NSString *)title
                           includeNone:(BOOL)includeNone
                               current:(nullable NSString *)currentCode
                              onSelect:(void (^)(NSString * _Nullable code))onSelect {
    NSArray *fallback = @[
        @{@"code": @"zh", @"name": @"中文（简体）"},
        @{@"code": @"en", @"name": @"英语"},
        @{@"code": @"ja", @"name": @"日语"},
        @{@"code": @"ko", @"name": @"韩语"},
        @{@"code": @"fr", @"name": @"法语"},
        @{@"code": @"de", @"name": @"德语"},
        @{@"code": @"es", @"name": @"西班牙语"},
    ];
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    if (includeNone) {
        [items addObject:[AINativeSelectionItem itemWithTitle:@"不翻译"
                                                    countText:nil
                                                     selected:(currentCode.length == 0)
                                                      handler:^{
            if (onSelect) { onSelect(nil); }
        }]];
    }
    if (self.supportedLanguages.count > 0) {
        NSUInteger maxShow = MIN(self.supportedLanguages.count, 20);
        for (NSUInteger i = 0; i < maxShow; i++) {
            ThingAudioLanguageItem *item = self.supportedLanguages[i];
            NSString *code = item.code ?: @"zh";
            NSString *label = [self displayNameForLanguageCode:code];
            [items addObject:[AINativeSelectionItem itemWithTitle:label
                                                        countText:nil
                                                         selected:[code isEqualToString:currentCode]
                                                          handler:^{
                if (onSelect) { onSelect(code); }
            }]];
        }
    } else {
        for (NSDictionary *item in fallback) {
            NSString *code = item[@"code"];
            NSString *label = item[@"name"];
            [items addObject:[AINativeSelectionItem itemWithTitle:label
                                                        countText:nil
                                                         selected:[code isEqualToString:currentCode]
                                                          handler:^{
                if (onSelect) { onSelect(code); }
            }]];
        }
    }
    [AINativeSelectionPopup presentSheetFromViewController:self title:title subtitle:nil items:items];
}

- (void)handlePickChannel {
    __weak typeof(self) weakSelf = self;
    BOOL hasHardware = (self.hardwareDeviceId.length > 0);
    BOOL hardwareSupported = hasHardware && [self deviceSupportsRecording:self.hardwareDeviceId];
    NSString *hardwareSubtitle = nil;
    if (!hasHardware) {
        hardwareSubtitle = @"未选择硬件设备";
    } else if (!hardwareSupported) {
        hardwareSubtitle = [NSString stringWithFormat:@"%@（暂不支持录音）", self.hardwareDeviceName ?: self.hardwareDeviceId];
    } else {
        hardwareSubtitle = self.hardwareDeviceName ?: self.hardwareDeviceId;
    }

    AINativeSelectionItem *phoneItem = [AINativeSelectionItem itemWithTitle:@"手机"
                                                                   subtitle:@"手机内置麦克风"
                                                                   iconName:@"iphone"
                                                                   selected:(self.selectedChannel == ThingAudioRecordChannelMicro)
                                                                    handler:^{
        [weakSelf applyChannel:ThingAudioRecordChannelMicro];
    }];
    AINativeSelectionItem *btItem = [AINativeSelectionItem itemWithTitle:@"蓝牙耳机"
                                                                subtitle:hardwareSubtitle
                                                                iconName:@"airpodspro"
                                                                selected:(self.selectedChannel == ThingAudioRecordChannelBt)
                                                                 handler:^{
        [weakSelf applyChannel:ThingAudioRecordChannelBt];
    }];
    btItem.disabled = !hardwareSupported;

    AINativeSelectionItem *opusItem = [AINativeSelectionItem itemWithTitle:@"设备 Opus"
                                                                  subtitle:hardwareSubtitle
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
    if (ch != ThingAudioRecordChannelMicro && ![self deviceSupportsRecording:self.hardwareDeviceId]) {
        [self showMessage:@"当前硬件设备暂不支持录音，请使用手机麦克风"];
        return;
    }
    self.selectedChannel = ch;
    [self updateSourceSwitchButtonIcon];
    NSString *effectiveId = [self effectiveDeviceId];
    self.deviceId = effectiveId;
    self.deviceName = [effectiveId isEqualToString:@"PHONE"] ? @"手机麦克风" : (self.hardwareDeviceName ?: effectiveId);
    [self bindRecordListenerForDeviceId:effectiveId];
    if (self.recordState == ThingAudioRecordStateOngoing || self.recordState == ThingAudioRecordStatePaused) {
        [[ThingAudioDetectManagerNative sharedInstance] switchRecordChannelWithDeviceId:effectiveId
                                                                          recordChannel:ch
                                                                                success:nil
                                                                                failure:nil];
    } else {
        [self runAvailabilityPrecheck];
    }
}

- (NSString *)channelDisplayName:(ThingAudioRecordChannel)channel {
    switch (channel) {
        case ThingAudioRecordChannelBt: return @"蓝牙耳机";
        case ThingAudioRecordChannelOpus: return @"设备 Opus";
        case ThingAudioRecordChannelMicro:
        default: return @"手机麦克风";
    }
}

- (void)handleCenterControlTap {
    if (self.recordState == ThingAudioRecordStateOngoing) {
        [self pauseRecording];
    } else if (self.recordState == ThingAudioRecordStatePaused) {
        [self resumeRecording];
    } else {
        [self startRecording];
    }
}

- (void)handleFinishTap {
    if (self.recordState == ThingAudioRecordStateOngoing || self.recordState == ThingAudioRecordStatePaused) {
        [self stopRecording];
    }
}

- (void)startRecording {
    NSString *effectiveDeviceId = [self effectiveDeviceId];
    BOOL isPhone = [effectiveDeviceId.uppercaseString isEqualToString:@"PHONE"];
    if (isPhone) {
        ThingAudioPermissionStatus micStatus = [[ThingAudioAuthorizationManager sharedInstance] queryPermissionStatusForType:ThingAudioPermissionTypeMicrophone];
        if (micStatus == ThingAudioPermissionStatusDenied || micStatus == ThingAudioPermissionStatusRestricted) {
            [self showMessage:@"麦克风权限未开启，请前往系统设置开启后重试"];
            return;
        }
        if (micStatus == ThingAudioPermissionStatusNotDetermined) {
            __weak typeof(self) weakSelf = self;
            [[ThingAudioAuthorizationManager sharedInstance] requestPermissionForType:ThingAudioPermissionTypeMicrophone completion:^(ThingAudioPermissionStatus status, NSError * _Nullable error) {
                if (status == ThingAudioPermissionStatusAuthorized) {
                    [weakSelf startRecording];
                } else {
                    [weakSelf showMessage:@"手机麦克风录音需要麦克风权限"];
                }
            }];
            return;
        }
    } else if (![self deviceSupportsRecording:effectiveDeviceId]) {
        [self showMessage:@"所选设备不支持录音（DeviceError 10061），已为你切换至手机麦克风"];
        [self applyChannel:ThingAudioRecordChannelMicro];
        return;
    }

    [self bindRecordListenerForDeviceId:effectiveDeviceId];
    [self.utterances removeAllObjects];
    self.amplitudeEventCount = 0;
    self.processEventCount = 0;
    self.lastProcessErrorText = nil;
    self.lastProcessStageText = nil;
    [self.transcriptTableView reloadData];
    self.elapsedMs = 0;
    self.timerLabel.text = @"00:00:00";
    self.inlineTimerLabel.text = @"00:00:00";
    [self.waveformView reset];
    [self refreshEmptyTranscriptLabel];
    [self updateCardTabUI];
    self.isStarting = YES;
    [self updateControlsForState];

    ThingAudioRecordConfig *config = [self buildRealtimeConfigForDeviceId:effectiveDeviceId];

    NSLog(@"[AINoteRecording] start dev=%@ src=%lu type=%ld biz=%ld asr=%d trans=%d tts=%d orig=%@ target=%@ ownerId=%@",
          effectiveDeviceId, (unsigned long)config.audioSource, (long)config.recordType, (long)config.businessType,
          config.needAsr, config.needTranslate, config.needTTS, config.originalLanguage, config.targetLanguage ?: @"(nil)", self.ownerId ?: @"(nil)");
    if (self.ownerId.length > 0) {
        id<ThingFamilyProtocol> familyImpl = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
        long long currentId = (familyImpl && [familyImpl respondsToSelector:@selector(currentFamilyId)]) ? [familyImpl currentFamilyId] : 0;
        NSLog(@"[AINoteRecording] ThingFamilyProtocol currentFamilyId=%lld", currentId);
        if (currentId <= 0 && familyImpl && [familyImpl respondsToSelector:@selector(updateCurrentFamilyId:)]) {
            [familyImpl updateCurrentFamilyId:self.ownerId.longLongValue];
        }
    }

    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] startAudioRecordingWithDeviceId:effectiveDeviceId
                                                                             config:config
                                                                            success:^(ThingAudioRecordObject * _Nonnull task) {
        NSLog(@"[AINoteRecording] start success recordId=%@ dev=%@", task.recordId ?: @"-", task.deviceId ?: effectiveDeviceId);
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.isStarting = NO;
            weakSelf.recordState = ThingAudioRecordStateOngoing;
            [weakSelf updateCardTabUI];
            [weakSelf updateControlsForState];
            [weakSelf startTimer];
        });
    } failure:^(NSError * _Nonnull error) {
        NSLog(@"[AINoteRecording] start failure code=%ld desc=%@", (long)error.code, error.localizedDescription);
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.isStarting = NO;
            [weakSelf updateControlsForState];
            NSString *msg = error.localizedDescription ?: @"开始录音失败";
            if (error.code == ThingAudioRecordDeviceError) {
                msg = @"设备不支持录音或未就绪（DeviceError 10061），请点击左下角切换为「手机」录音";
            }
            [weakSelf showMessage:msg];
        });
    }];
}

- (void)pauseRecording {
    NSString *effectiveDeviceId = [self effectiveDeviceId];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] pauseRecordTransferWithDeviceId:effectiveDeviceId success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.recordState = ThingAudioRecordStatePaused;
            [weakSelf stopTimer];
            [weakSelf updateControlsForState];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showMessage:error.localizedDescription ?: @"暂停失败"];
        });
    }];
}

- (void)resumeRecording {
    NSString *effectiveDeviceId = [self effectiveDeviceId];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] resumeRecordTransferWithDeviceId:effectiveDeviceId success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.recordState = ThingAudioRecordStateOngoing;
            [weakSelf startTimer];
            [weakSelf updateControlsForState];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showMessage:error.localizedDescription ?: @"继续录音失败"];
        });
    }];
}

- (void)stopRecording {
    NSString *effectiveDeviceId = [self effectiveDeviceId];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] stopRecordTransferWithDeviceId:effectiveDeviceId success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.recordState = ThingAudioRecordStateFinish;
            [weakSelf stopTimer];
            [weakSelf updateControlsForState];
            [weakSelf.navigationController popViewControllerAnimated:YES];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showMessage:error.localizedDescription ?: @"结束录音失败"];
        });
    }];
}

- (void)updateControlsForState {
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *pauseRed = [UIColor colorWithRed:0xF0/255.0 green:0x4A/255.0 blue:0x4A/255.0 alpha:1.0];
    UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightBold];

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
        self.inlineStateBadge.hidden = NO;
        self.inlineStateBadge.text = @"  启动中  ";
        self.inlineStateBadge.textColor = brandBlue;
        self.inlineStateBadge.backgroundColor = [UIColor colorWithRed:0xEA/255.0 green:0xF1/255.0 blue:0xFF/255.0 alpha:1.0];
        [self.miniEqualizerView setAnimating:NO];
    } else if (self.recordState == ThingAudioRecordStateOngoing) {
        self.centerControlButton.enabled = YES;
        self.centerControlButton.backgroundColor = [UIColor colorWithRed:0xEA/255.0 green:0xF1/255.0 blue:0xFF/255.0 alpha:1.0];
        self.centerControlButton.layer.borderWidth = 2.0;
        self.centerControlButton.layer.borderColor = brandBlue.CGColor;
        [self.centerControlButton setImage:[UIImage systemImageNamed:@"pause.fill" withConfiguration:iconCfg] forState:UIControlStateNormal];
        [self.centerControlButton setTitle:nil forState:UIControlStateNormal];
        self.centerControlButton.tintColor = brandBlue;
        self.finishButton.enabled = YES;
        self.finishButton.alpha = 1.0;
        self.inlineStateBadge.hidden = YES;
        [self.miniEqualizerView setAnimating:self.transcriptMode];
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
        self.inlineStateBadge.hidden = NO;
        self.inlineStateBadge.text = @"  已暂停  ";
        self.inlineStateBadge.textColor = pauseRed;
        self.inlineStateBadge.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF0/255.0 blue:0xF0/255.0 alpha:1.0];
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
        self.inlineStateBadge.hidden = NO;
        self.inlineStateBadge.text = @"  未开始  ";
        self.inlineStateBadge.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
        self.inlineStateBadge.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
        [self.miniEqualizerView setAnimating:NO];
    }
}

- (NSString *)formatFullTimerMs:(long long)durationMs {
    if (durationMs < 0) { durationMs = 0; }
    long long totalSeconds = durationMs / 1000;
    long long hours = totalSeconds / 3600;
    long long minutes = (totalSeconds % 3600) / 60;
    long long seconds = totalSeconds % 60;
    return [NSString stringWithFormat:@"%02lld:%02lld:%02lld", hours, minutes, seconds];
}

- (void)startTimer {
    if (self.elapsedTimer) { return; }
    __weak typeof(self) weakSelf = self;
    self.elapsedTimer = [NSTimer scheduledTimerWithTimeInterval:0.125 repeats:YES block:^(NSTimer * _Nonnull timer) {
        if (!weakSelf || weakSelf.recordState != ThingAudioRecordStateOngoing) { return; }
        weakSelf.elapsedMs += 125;
        NSString *timerText = [weakSelf formatFullTimerMs:weakSelf.elapsedMs];
        weakSelf.timerLabel.text = timerText;
        weakSelf.inlineTimerLabel.text = timerText;
        weakSelf.waveformView.elapsedSeconds = weakSelf.elapsedMs / 1000.0;
        if (weakSelf.utterances.count == 0 && (weakSelf.elapsedMs == 4000 || (weakSelf.elapsedMs > 4000 && weakSelf.elapsedMs % 2000 == 0))) {
            [weakSelf refreshEmptyTranscriptLabel];
        }
    }];
}

- (void)refreshEmptyTranscriptLabel {
    self.emptyTranscriptLabel.hidden = (self.utterances.count > 0);
    if (self.utterances.count > 0) {
        return;
    }
    if (self.lastProcessErrorText.length > 0) {
        self.emptyTranscriptLabel.textColor = [UIColor colorWithRed:0xDC/255.0 green:0x26/255.0 blue:0x26/255.0 alpha:1.0];
        self.emptyTranscriptLabel.text = self.lastProcessErrorText;
        return;
    }
    self.emptyTranscriptLabel.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
    if (self.recordState == ThingAudioRecordStateOngoing && self.elapsedMs >= 4000) {
        NSString *stage = self.lastProcessStageText.length > 0 ? self.lastProcessStageText : @"无";
        if (self.amplitudeEventCount == 0) {
            self.emptyTranscriptLabel.text = [NSString stringWithFormat:@"已启动录音，但暂未收到麦克风音频流\n（amp=0, proc=%lu, stage=%@）\n请检查麦克风占用/蓝牙路由或灌流开关",
                                              (unsigned long)self.processEventCount, stage];
        } else {
            self.emptyTranscriptLabel.text = [NSString stringWithFormat:@"已收到音频流，等待实时转写返回…\n（amp=%lu, proc=%lu, stage=%@）",
                                              (unsigned long)self.amplitudeEventCount, (unsigned long)self.processEventCount, stage];
        }
    } else {
        self.emptyTranscriptLabel.text = @"准确选择语言，音频将实时转写为文本。";
    }
}

- (void)stopTimer {
    [self.elapsedTimer invalidate];
    self.elapsedTimer = nil;
}

#pragma mark - ThingAudioRecordManagerDelegate

- (void)record:(NSString *)deviceId didUpdateAmplitude:(double)amplitude channel:(NSInteger)channel {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        weakSelf.amplitudeEventCount += 1;
        [weakSelf.waveformView appendAmplitude:amplitude];
    });
}

- (void)record:(NSString *)deviceId didUpdateStatus:(ThingAudioRecordStatus *)status {
    NSLog(@"[AINoteRecording] status dev=%@ state=%lu starting=%d pausing=%d resuming=%d stopping=%d",
          deviceId ?: @"-", (unsigned long)status.state, status.isStarting, status.isPausing, status.isResuming, status.isStoping);
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        weakSelf.recordState = status.state;
        weakSelf.isStarting = status.isStarting;
        [weakSelf updateControlsForState];
        if (status.state == ThingAudioRecordStateOngoing) {
            [weakSelf startTimer];
        } else {
            [weakSelf stopTimer];
        }
    });
}

- (void)record:(NSString *)deviceId onProcessResult:(ThingAudioRecordProcessResult *)result {
    NSLog(@"[AINoteRecording] process dev=%@ phase=%ld status=%ld asrId=%lld req=%@ text=%@ trans=%@ err=%@",
          deviceId ?: @"-", (long)result.phase, (long)result.status, result.asrId,
          result.requestId ?: @"-", result.text ?: @"-", result.translateText ?: @"-",
          result.error.localizedDescription ?: @"none");

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!weakSelf) { return; }
        weakSelf.processEventCount += 1;
        weakSelf.lastProcessStageText = [NSString stringWithFormat:@"p%ld/s%ld", (long)result.phase, (long)result.status];

        if (result.error) {
            NSString *errMsg = [NSString stringWithFormat:@"实时转写异常（%ld）：%@",
                                (long)result.error.code,
                                result.error.localizedDescription ?: @"请检查网络、家庭或账户权益"];
            weakSelf.lastProcessErrorText = errMsg;
            [weakSelf refreshEmptyTranscriptLabel];
            [weakSelf showMessage:errMsg];
            return;
        }

        if (result.text.length == 0 && result.translateText.length == 0) {
            if (weakSelf.utterances.count == 0) {
                [weakSelf refreshEmptyTranscriptLabel];
            }
            return;
        }

        weakSelf.lastProcessErrorText = nil;
        NSString *key = (result.asrId != 0)
            ? [NSString stringWithFormat:@"%lld-%d", result.asrId, result.channel]
            : (result.requestId.length > 0 ? result.requestId : [NSString stringWithFormat:@"utt-%lu", (unsigned long)weakSelf.utterances.count]);

        AINoteLiveUtterance *existing = nil;
        for (AINoteLiveUtterance *u in weakSelf.utterances) {
            if ([u.requestId isEqualToString:key]) {
                existing = u;
                break;
            }
        }
        if (!existing) {
            existing = [[AINoteLiveUtterance alloc] init];
            existing.requestId = key;
            existing.channel = result.channel;
            existing.beginTime = result.beginTime;
            [weakSelf.utterances addObject:existing];
        }
        if (result.text.length > 0) { existing.text = result.text; }
        if (result.translateText.length > 0) { existing.translateText = result.translateText; }
        existing.isFinal = (result.status == ThingAudioRecordProcessStatusEnd);

        [weakSelf refreshEmptyTranscriptLabel];
        [weakSelf.transcriptTableView reloadData];
        if (weakSelf.utterances.count > 0) {
            NSIndexPath *last = [NSIndexPath indexPathForRow:(NSInteger)weakSelf.utterances.count - 1 inSection:0];
            [weakSelf.transcriptTableView scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:YES];
        }
    });
}

- (void)record:(NSString *)deviceId didFinishWithError:(nullable NSError *)error {
    NSLog(@"[AINoteRecording] finish dev=%@ err=%@", deviceId ?: @"-", error.localizedDescription ?: @"none");
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        weakSelf.recordState = ThingAudioRecordStateFinish;
        [weakSelf stopTimer];
        [weakSelf updateControlsForState];
        if (error) {
            NSString *msg = [NSString stringWithFormat:@"录音异常结束（%ld）：%@", (long)error.code, error.localizedDescription ?: @""];
            weakSelf.lastProcessErrorText = msg;
            [weakSelf refreshEmptyTranscriptLabel];
            [weakSelf showMessage:msg];
        }
    });
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.utterances.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"LiveUtteranceCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"LiveUtteranceCell"];
        cell.backgroundColor = UIColor.clearColor;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
        cell.textLabel.font = [UIFont systemFontOfSize:14.5];
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13];
        cell.detailTextLabel.textColor = [AINoteTheme primaryColor];
    }
    AINoteLiveUtterance *u = self.utterances[indexPath.row];
    NSString *header = [NSString stringWithFormat:@"[%@] ", [AINoteTheme formatDurationMs:u.beginTime]];
    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc]
        initWithString:[NSString stringWithFormat:@"%@%@", header, u.text ?: @""]
            attributes:@{NSForegroundColorAttributeName: [AINoteTheme textPrimaryColor]}];
    [attr addAttribute:NSForegroundColorAttributeName
                 value:[AINoteTheme speakerColorForIndex:u.channel]
                 range:NSMakeRange(0, header.length)];
    cell.textLabel.attributedText = attr;
    cell.detailTextLabel.text = u.translateText;
    return cell;
}

- (void)showMessage:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:alert animated:YES completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [alert dismissViewControllerAnimated:YES completion:nil];
    });
}

@end

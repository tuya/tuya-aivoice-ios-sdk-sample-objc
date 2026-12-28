//
//  AITranslateHistoryDetailViewController.m
//  AIVoiceDemo
//
//  High-fidelity translation history detail screen matching the AI Translate mini-app:
//  - Clean off-white canvas with custom top bar (< back + centered compact audio player pill).
//  - Tapping the pill waveform expands a floating player panel (waveform, scrubber, -15s/+15s, rate).
//  - Conversation records (FaceToFace / FaceToFacePro / PhoneEar) keep left/right speaker bubbles
//    with per-sentence TTS replay buttons.
//  - Non-conversation records render the clean mini-app dot + timestamp + text layout (+ TTS button).
//  - Floating centered blue pill CTA ("发送到note总结") at the bottom.
//

#import "AITranslateHistoryDetailViewController.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "NativeAudioWaveformView.h"
#import <AVFAudio/AVFAudio.h>

#pragma mark - Compact Pill Waveform View

@interface AITHistoryMiniWaveformView : UIView
@property (nonatomic, copy) NSArray<NSNumber *> *amplitudes;
@property (nonatomic, assign) CGFloat progress; // 0.0 .. 1.0
@end

@implementation AITHistoryMiniWaveformView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        _amplitudes = @[];
    }
    return self;
}

- (void)setAmplitudes:(NSArray<NSNumber *> *)amplitudes {
    _amplitudes = [amplitudes copy] ?: @[];
    [self setNeedsDisplay];
}

- (void)setProgress:(CGFloat)progress {
    CGFloat clamped = MAX(0.0, MIN(1.0, progress));
    if (fabs(_progress - clamped) > 0.005) {
        _progress = clamped;
        [self setNeedsDisplay];
    }
}

- (void)drawRect:(CGRect)rect {
    CGFloat w = CGRectGetWidth(rect);
    CGFloat h = CGRectGetHeight(rect);
    if (w <= 0 || h <= 0) { return; }

    const NSInteger barCount = 42;
    const CGFloat barW = 1.6;
    const CGFloat spacing = MAX(1.2, (w - barCount * barW) / MAX(1, barCount - 1));
    const CGFloat midY = h / 2.0;
    const CGFloat maxH = MAX(4.0, h - 6.0);
    const CGFloat minH = 2.0;

    NSInteger activeBars = (NSInteger)floor(barCount * self.progress);
    UIColor *inactiveColor = [UIColor colorWithRed:0xD1/255.0 green:0xD5/255.0 blue:0xDB/255.0 alpha:1.0];
    UIColor *c1 = [UIColor colorWithRed:0x3D/255.0 green:0xCA/255.0 blue:0xD4/255.0 alpha:1.0];
    UIColor *c2 = [UIColor colorWithRed:0x3C/255.0 green:0x56/255.0 blue:0xFF/255.0 alpha:1.0];
    UIColor *c3 = [UIColor colorWithRed:0xB8/255.0 green:0x5A/255.0 blue:0xFF/255.0 alpha:1.0];

    for (NSInteger i = 0; i < barCount; i++) {
        double amp = 0.08;
        if (self.amplitudes.count > 0) {
            NSUInteger start = (NSUInteger)((double)i / barCount * self.amplitudes.count);
            NSUInteger end = (NSUInteger)((double)(i + 1) / barCount * self.amplitudes.count);
            if (end <= start) { end = MIN(self.amplitudes.count, start + 1); }
            double peak = 0;
            for (NSUInteger k = start; k < end; k++) {
                peak = MAX(peak, fabs(self.amplitudes[k].doubleValue));
            }
            amp = peak;
        }
        if (amp > 1.0) { amp = MIN(1.0, amp / 32768.0); }
        CGFloat barH = MAX(minH, MIN(maxH, (CGFloat)(amp * maxH)));
        CGFloat x = i * (barW + spacing);
        CGRect r = CGRectMake(x, midY - barH / 2.0, barW, barH);

        if (i < activeBars) {
            CGFloat t = (activeBars > 0) ? (CGFloat)i / (CGFloat)activeBars : 0;
            if (t < 0.33) {
                [c1 setFill];
            } else if (t < 0.66) {
                [c2 setFill];
            } else {
                [c3 setFill];
            }
        } else {
            [inactiveColor setFill];
        }
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:barW / 2.0] fill];
    }
}

@end

#pragma mark - AITranslateHistoryDetailViewController

@interface AITranslateHistoryDetailViewController () <AVAudioPlayerDelegate, UIScrollViewDelegate>

@property (nonatomic, strong) UIView *navBar;
@property (nonatomic, strong) UILabel *navTitleLabel;
@property (nonatomic, strong) UIView *miniPlayerPill;
@property (nonatomic, strong) UIButton *miniPlayButton;
@property (nonatomic, strong) AITHistoryMiniWaveformView *miniWaveformView;
@property (nonatomic, strong) UIButton *transcriptCopyButton;

// Expandable floating player panel (toggled by tapping waveform pill)
@property (nonatomic, strong) UIView *expandedPlayerPanel;
@property (nonatomic, strong) NativeAudioWaveformView *expandedWaveformView;
@property (nonatomic, strong) UISlider *scrubber;
@property (nonatomic, strong) UILabel *elapsedTimeLabel;
@property (nonatomic, strong) UILabel *totalTimeLabel;
@property (nonatomic, strong) UIButton *expandedPlayButton;
@property (nonatomic, strong) UIButton *rateButton;
@property (nonatomic, assign) BOOL playerExpanded;
@property (nonatomic, assign) float playbackRate;

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *transcriptStack;
@property (nonatomic, strong) UIButton *sendToNoteButton;

@property (nonatomic, strong, nullable) ThingAudioRecordTranslateFile *detailFile;
@property (nonatomic, copy) NSArray<ThingAudioRecordAsrResult *> *sentences;
@property (nonatomic, strong, nullable) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong, nullable) NSTimer *progressTimer;
@property (nonatomic, assign) BOOL isPlayingMainAudio;
@property (nonatomic, copy, nullable) NSString *playingTTSPath;
@property (nonatomic, assign) NSTimeInterval mainAudioPosition;

@end

@implementation AITranslateHistoryDetailViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];
    self.detailFile = self.translateFile;
    self.sentences = @[];
    self.playbackRate = 1.0f;

    [self setupUI];
    [self loadDetail];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self stopAudio];
}

- (void)dealloc {
    [self stopAudio];
}

#pragma mark - Helpers

- (BOOL)isTextTranslationRecord {
    return (self.translateFile.recordType == (int)AITranslateRecordTypeText);
}

- (BOOL)isConversationRecord {
    int type = self.translateFile.recordType;
    return (type == (int)ThingAudioRecordTypeFaceToFace ||
            type == (int)ThingAudioRecordTypeSimultaneousInterpretation ||
            type == (int)ThingAudioRecordTypePhoneAndBluetoothBudsMode);
}

- (NSString *)formatClockMs:(long long)ms {
    if (ms < 0) { ms = 0; }
    long long totalSec = ms / 1000;
    long long hours = totalSec / 3600;
    long long minutes = (totalSec % 3600) / 60;
    long long seconds = totalSec % 60;
    return [NSString stringWithFormat:@"%02lld:%02lld:%02lld", hours, minutes, seconds];
}

- (NSArray<NSNumber *> *)parseAmplitudes:(nullable NSString *)raw {
    if (raw.length == 0) { return @[]; }
    NSArray<NSString *> *parts = [raw componentsSeparatedByString:@","];
    NSMutableArray<NSNumber *> *nums = [NSMutableArray arrayWithCapacity:parts.count];
    for (NSString *p in parts) {
        NSString *t = [p stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (t.length > 0) {
            [nums addObject:@(t.doubleValue)];
        }
    }
    return [nums copy];
}

#pragma mark - UI

- (void)setupUI {
    UIColor *inkColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    // 1. Custom Top Bar matching AITranslate mini-app screenshot
    self.navBar = [[UIView alloc] init];
    self.navBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.navBar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = inkColor;
    [backBtn addTarget:self action:@selector(backTapped) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.navBar addSubview:backBtn];

    // Centered compact audio player pill (non-text records)
    self.miniPlayerPill = [[UIView alloc] init];
    self.miniPlayerPill.backgroundColor = UIColor.whiteColor;
    self.miniPlayerPill.layer.cornerRadius = 20;
    self.miniPlayerPill.layer.shadowColor = UIColor.blackColor.CGColor;
    self.miniPlayerPill.layer.shadowOpacity = 0.05;
    self.miniPlayerPill.layer.shadowOffset = CGSizeMake(0, 2);
    self.miniPlayerPill.layer.shadowRadius = 8;
    self.miniPlayerPill.hidden = [self isTextTranslationRecord];
    self.miniPlayerPill.translatesAutoresizingMaskIntoConstraints = NO;
    [self.navBar addSubview:self.miniPlayerPill];

    self.miniPlayButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.miniPlayButton.backgroundColor = [UIColor colorWithRed:0xEA/255.0 green:0xF1/255.0 blue:0xFF/255.0 alpha:1.0];
    self.miniPlayButton.layer.cornerRadius = 16;
    self.miniPlayButton.tintColor = brandBlue;
    [self.miniPlayButton addTarget:self action:@selector(playPauseMainTapped) forControlEvents:UIControlEventTouchUpInside];
    self.miniPlayButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.miniPlayerPill addSubview:self.miniPlayButton];

    self.miniWaveformView = [[AITHistoryMiniWaveformView alloc] init];
    self.miniWaveformView.translatesAutoresizingMaskIntoConstraints = NO;
    self.miniWaveformView.userInteractionEnabled = YES;
    [self.miniWaveformView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleExpandedPlayer)]];
    [self.miniPlayerPill addSubview:self.miniWaveformView];

    // Title label (shown only for text translation records)
    self.navTitleLabel = [[UILabel alloc] init];
    self.navTitleLabel.text = [AITranslateStyle recordTypeDisplayName:self.translateFile.recordType];
    self.navTitleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    self.navTitleLabel.textColor = inkColor;
    self.navTitleLabel.hidden = ![self isTextTranslationRecord];
    self.navTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.navBar addSubview:self.navTitleLabel];

    // Subtle right copy button (no bulky circle chrome)
    self.transcriptCopyButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *copyCfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightRegular];
    [self.transcriptCopyButton setImage:[UIImage systemImageNamed:@"doc.on.doc" withConfiguration:copyCfg] forState:UIControlStateNormal];
    self.transcriptCopyButton.tintColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    [self.transcriptCopyButton addTarget:self action:@selector(copyAllTapped) forControlEvents:UIControlEventTouchUpInside];
    self.transcriptCopyButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.navBar addSubview:self.transcriptCopyButton];

    // 2. Scroll area (clean full-height canvas matching mini-app)
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.delegate = self;
    self.scrollView.contentInset = UIEdgeInsetsMake(6, 0, 96, 0);
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scrollView];

    self.transcriptStack = [[UIStackView alloc] init];
    self.transcriptStack.axis = UILayoutConstraintAxisVertical;
    self.transcriptStack.spacing = [self isConversationRecord] ? 14 : 22;
    self.transcriptStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.transcriptStack];

    // 3. Expandable floating audio player card (hidden initially, toggled via top pill waveform)
    self.expandedPlayerPanel = [self buildExpandedPlayerPanel];
    self.expandedPlayerPanel.hidden = YES;
    self.expandedPlayerPanel.alpha = 0.0;
    self.expandedPlayerPanel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.expandedPlayerPanel];

    // 4. Floating centered blue pill CTA ("发送到note总结") matching screenshot
    self.sendToNoteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sendToNoteButton.backgroundColor = brandBlue;
    self.sendToNoteButton.layer.cornerRadius = 25;
    self.sendToNoteButton.layer.shadowColor = brandBlue.CGColor;
    self.sendToNoteButton.layer.shadowOpacity = 0.28;
    self.sendToNoteButton.layer.shadowOffset = CGSizeMake(0, 6);
    self.sendToNoteButton.layer.shadowRadius = 14;
    [self.sendToNoteButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.sendToNoteButton.tintColor = UIColor.whiteColor;
    self.sendToNoteButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.sendToNoteButton.contentEdgeInsets = UIEdgeInsetsMake(0, 28, 0, 28);
    UIImageSymbolConfiguration *noteCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
    [self.sendToNoteButton setImage:[UIImage systemImageNamed:@"doc.text.magnifyingglass" withConfiguration:noteCfg] forState:UIControlStateNormal];
    self.sendToNoteButton.imageEdgeInsets = UIEdgeInsetsMake(0, -6, 0, 6);
    [self.sendToNoteButton addTarget:self action:@selector(sendToNoteTapped) forControlEvents:UIControlEventTouchUpInside];
    self.sendToNoteButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.sendToNoteButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.navBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.navBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.navBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.navBar.heightAnchor constraintEqualToConstant:48],

        [backBtn.leadingAnchor constraintEqualToAnchor:self.navBar.leadingAnchor constant:12],
        [backBtn.centerYAnchor constraintEqualToAnchor:self.navBar.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:44],
        [backBtn.heightAnchor constraintEqualToConstant:44],

        [self.miniPlayerPill.centerXAnchor constraintEqualToAnchor:self.navBar.centerXAnchor],
        [self.miniPlayerPill.centerYAnchor constraintEqualToAnchor:self.navBar.centerYAnchor],
        [self.miniPlayerPill.widthAnchor constraintEqualToConstant:196],
        [self.miniPlayerPill.heightAnchor constraintEqualToConstant:40],

        [self.miniPlayButton.leadingAnchor constraintEqualToAnchor:self.miniPlayerPill.leadingAnchor constant:4],
        [self.miniPlayButton.centerYAnchor constraintEqualToAnchor:self.miniPlayerPill.centerYAnchor],
        [self.miniPlayButton.widthAnchor constraintEqualToConstant:32],
        [self.miniPlayButton.heightAnchor constraintEqualToConstant:32],

        [self.miniWaveformView.leadingAnchor constraintEqualToAnchor:self.miniPlayButton.trailingAnchor constant:8],
        [self.miniWaveformView.trailingAnchor constraintEqualToAnchor:self.miniPlayerPill.trailingAnchor constant:-12],
        [self.miniWaveformView.topAnchor constraintEqualToAnchor:self.miniPlayerPill.topAnchor constant:4],
        [self.miniWaveformView.bottomAnchor constraintEqualToAnchor:self.miniPlayerPill.bottomAnchor constant:-4],

        [self.navTitleLabel.centerXAnchor constraintEqualToAnchor:self.navBar.centerXAnchor],
        [self.navTitleLabel.centerYAnchor constraintEqualToAnchor:self.navBar.centerYAnchor],

        [self.transcriptCopyButton.trailingAnchor constraintEqualToAnchor:self.navBar.trailingAnchor constant:-14],
        [self.transcriptCopyButton.centerYAnchor constraintEqualToAnchor:self.navBar.centerYAnchor],
        [self.transcriptCopyButton.widthAnchor constraintEqualToConstant:40],
        [self.transcriptCopyButton.heightAnchor constraintEqualToConstant:40],

        [self.scrollView.topAnchor constraintEqualToAnchor:self.navBar.bottomAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.transcriptStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:10],
        [self.transcriptStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.transcriptStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.transcriptStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-16],

        [self.expandedPlayerPanel.topAnchor constraintEqualToAnchor:self.navBar.bottomAnchor constant:6],
        [self.expandedPlayerPanel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.expandedPlayerPanel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.sendToNoteButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.sendToNoteButton.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-16],
        [self.sendToNoteButton.heightAnchor constraintEqualToConstant:50],
        [self.sendToNoteButton.widthAnchor constraintGreaterThanOrEqualToConstant:236],
    ]];

    [self updatePlayButtonIcons:NO];
    [self updateSendToNoteState];
}

- (UIView *)buildExpandedPlayerPanel {
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 18;
    card.layer.shadowColor = UIColor.blackColor.CGColor;
    card.layer.shadowOpacity = 0.12;
    card.layer.shadowOffset = CGSizeMake(0, 8);
    card.layer.shadowRadius = 20;

    UIView *waveBg = [[UIView alloc] init];
    waveBg.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];
    waveBg.layer.cornerRadius = 12;
    waveBg.translatesAutoresizingMaskIntoConstraints = NO;

    self.expandedWaveformView = [[NativeAudioWaveformView alloc] init];
    self.expandedWaveformView.barColor = brandBlue;
    self.expandedWaveformView.rightAligned = NO;
    self.expandedWaveformView.translatesAutoresizingMaskIntoConstraints = NO;
    [waveBg addSubview:self.expandedWaveformView];

    self.scrubber = [[UISlider alloc] init];
    self.scrubber.minimumTrackTintColor = UIColor.clearColor;
    self.scrubber.maximumTrackTintColor = UIColor.clearColor;
    self.scrubber.thumbTintColor = [UIColor colorWithRed:0xFF/255.0 green:0x46/255.0 blue:0x46/255.0 alpha:1.0];
    [self.scrubber addTarget:self action:@selector(scrubberChanged:) forControlEvents:UIControlEventValueChanged];
    self.scrubber.translatesAutoresizingMaskIntoConstraints = NO;
    [waveBg addSubview:self.scrubber];

    self.elapsedTimeLabel = [[UILabel alloc] init];
    self.elapsedTimeLabel.text = @"00:00";
    self.elapsedTimeLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];
    self.elapsedTimeLabel.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];

    self.totalTimeLabel = [[UILabel alloc] init];
    self.totalTimeLabel.text = [AITranslateStyle formatDurationMilliseconds:self.translateFile.duration];
    self.totalTimeLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];
    self.totalTimeLabel.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];

    UIStackView *timeRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.elapsedTimeLabel, [UIView new], self.totalTimeLabel]];
    timeRow.axis = UILayoutConstraintAxisHorizontal;

    self.rateButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.rateButton setTitle:@"1.0x" forState:UIControlStateNormal];
    self.rateButton.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
    [self.rateButton setTitleColor:[UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0] forState:UIControlStateNormal];
    [self.rateButton addTarget:self action:@selector(cyclePlaybackRate) forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *seekCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    UIButton *back15 = [UIButton buttonWithType:UIButtonTypeSystem];
    [back15 setImage:[UIImage systemImageNamed:@"gobackward.15" withConfiguration:seekCfg] forState:UIControlStateNormal];
    back15.tintColor = [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
    [back15 addTarget:self action:@selector(seekBackwardTapped) forControlEvents:UIControlEventTouchUpInside];

    self.expandedPlayButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.expandedPlayButton.backgroundColor = brandBlue;
    self.expandedPlayButton.tintColor = UIColor.whiteColor;
    self.expandedPlayButton.layer.cornerRadius = 21;
    [self.expandedPlayButton.widthAnchor constraintEqualToConstant:42].active = YES;
    [self.expandedPlayButton.heightAnchor constraintEqualToConstant:42].active = YES;
    [self.expandedPlayButton addTarget:self action:@selector(playPauseMainTapped) forControlEvents:UIControlEventTouchUpInside];

    UIButton *fwd15 = [UIButton buttonWithType:UIButtonTypeSystem];
    [fwd15 setImage:[UIImage systemImageNamed:@"goforward.15" withConfiguration:seekCfg] forState:UIControlStateNormal];
    fwd15.tintColor = [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
    [fwd15 addTarget:self action:@selector(seekForwardTapped) forControlEvents:UIControlEventTouchUpInside];

    UIButton *collapseBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *upCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    [collapseBtn setImage:[UIImage systemImageNamed:@"chevron.up" withConfiguration:upCfg] forState:UIControlStateNormal];
    collapseBtn.tintColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    [collapseBtn addTarget:self action:@selector(collapseExpandedPlayer) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *ctrlRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.rateButton, back15, self.expandedPlayButton, fwd15, collapseBtn]];
    ctrlRow.axis = UILayoutConstraintAxisHorizontal;
    ctrlRow.alignment = UIStackViewAlignmentCenter;
    ctrlRow.distribution = UIStackViewDistributionEqualSpacing;

    UIStackView *outer = [[UIStackView alloc] initWithArrangedSubviews:@[waveBg, timeRow, ctrlRow]];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [NSLayoutConstraint activateConstraints:@[
        [waveBg.heightAnchor constraintEqualToConstant:64],
        [self.expandedWaveformView.topAnchor constraintEqualToAnchor:waveBg.topAnchor constant:8],
        [self.expandedWaveformView.bottomAnchor constraintEqualToAnchor:waveBg.bottomAnchor constant:-8],
        [self.expandedWaveformView.leadingAnchor constraintEqualToAnchor:waveBg.leadingAnchor constant:10],
        [self.expandedWaveformView.trailingAnchor constraintEqualToAnchor:waveBg.trailingAnchor constant:-10],
        [self.scrubber.leadingAnchor constraintEqualToAnchor:waveBg.leadingAnchor constant:8],
        [self.scrubber.trailingAnchor constraintEqualToAnchor:waveBg.trailingAnchor constant:-8],
        [self.scrubber.centerYAnchor constraintEqualToAnchor:waveBg.centerYAnchor],

        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
    ]];
    return card;
}

#pragma mark - Loading

- (void)loadDetail {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchHistoryDetailWithFileId:self.translateFile.fileId
                                                    amplitudeMaxCount:100
                                                              success:^(ThingAudioRecordTranslateFile *file) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.detailFile = file ?: self.translateFile;
        if (file.amplitudes.length > 0) {
            self.miniWaveformView.amplitudes = [self parseAmplitudes:file.amplitudes];
            [self.expandedWaveformView setStaticAmplitudesString:file.amplitudes];
        }
        self.totalTimeLabel.text = [AITranslateStyle formatDurationMilliseconds:self.detailFile.duration];
        [self updateSendToNoteState];
        [self renderContent];
    } failure:^(NSError *error) {
        (void)error;
        [weakSelf renderContent];
    }];

    if (self.translateFile.recordId.length > 0) {
        [[AITranslateService sharedInstance] fetchRealTimeSentencesWithRecordId:self.translateFile.recordId success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.sentences = list ?: @[];
            [self renderContent];
        } failure:^(NSError *error) {
            (void)error;
        }];
    }
}

#pragma mark - Content Rendering

- (void)renderContent {
    for (UIView *sub in self.transcriptStack.arrangedSubviews) {
        [self.transcriptStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    if (self.sentences.count > 0) {
        BOOL conv = [self isConversationRecord];
        for (ThingAudioRecordAsrResult *s in self.sentences) {
            NSString *origin = s.asr.length > 0 ? s.asr : (s.text ?: @"");
            if (origin.length == 0 && s.translate.length == 0) { continue; }
            if (conv) {
                [self.transcriptStack addArrangedSubview:[self buildConversationBubbleWithOrigin:origin
                                                                                     translation:s.translate ?: @""
                                                                                         channel:s.channel
                                                                                       beginTime:s.beginTime
                                                                                         ttsPath:s.ttsPath]];
            } else {
                [self.transcriptStack addArrangedSubview:[self buildLinearSentenceItemWithOrigin:origin
                                                                                     translation:s.translate ?: @""
                                                                                       beginTime:s.beginTime
                                                                                         ttsPath:s.ttsPath]];
            }
        }
    } else {
        NSString *origin = self.detailFile.originalText ?: @"";
        NSString *trans = self.detailFile.targetText ?: @"";
        if (origin.length > 0 || trans.length > 0) {
            if ([self isConversationRecord]) {
                [self.transcriptStack addArrangedSubview:[self buildConversationBubbleWithOrigin:origin
                                                                                     translation:trans
                                                                                         channel:0
                                                                                       beginTime:0
                                                                                         ttsPath:nil]];
            } else {
                [self.transcriptStack addArrangedSubview:[self buildLinearSentenceItemWithOrigin:origin
                                                                                     translation:trans
                                                                                       beginTime:0
                                                                                         ttsPath:nil]];
            }
        } else {
            UILabel *empty = [[UILabel alloc] init];
            empty.text = @"暂无详细译文内容";
            empty.font = [UIFont systemFontOfSize:14];
            empty.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
            empty.textAlignment = NSTextAlignmentCenter;
            [self.transcriptStack addArrangedSubview:empty];
        }
    }
}

/// Conversation record: left/right speaker bubbles with preserved TTS replay.
- (UIView *)buildConversationBubbleWithOrigin:(NSString *)origin
                                  translation:(NSString *)translation
                                      channel:(int)channel
                                    beginTime:(long long)beginTime
                                      ttsPath:(nullable NSString *)ttsPath {
    BOOL isSelf = (channel == 1);
    UIColor *accent = isSelf
        ? [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
        : [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];

    UIView *bubble = [[UIView alloc] init];
    bubble.backgroundColor = [accent colorWithAlphaComponent:0.10];
    bubble.layer.cornerRadius = 14;
    bubble.layer.cornerCurve = kCACornerCurveContinuous;

    // Subtle dot + timestamp header inside bubble
    UIView *dot = [[UIView alloc] init];
    dot.backgroundColor = accent;
    dot.layer.cornerRadius = 2.5;
    [dot.widthAnchor constraintEqualToConstant:5].active = YES;
    [dot.heightAnchor constraintEqualToConstant:5].active = YES;

    UILabel *timeLbl = [[UILabel alloc] init];
    timeLbl.text = [self formatClockMs:beginTime];
    timeLbl.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    timeLbl.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];

    UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[dot, timeLbl, [UIView new]]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 6;

    UILabel *originLabel = [[UILabel alloc] init];
    originLabel.text = origin;
    originLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    originLabel.textColor = inkColor;
    originLabel.numberOfLines = 0;

    NSMutableArray<UIView *> *arranged = [NSMutableArray arrayWithObjects:metaRow, originLabel, nil];

    if (translation.length > 0) {
        UILabel *transLabel = [[UILabel alloc] init];
        transLabel.text = translation;
        transLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        transLabel.textColor = accent;
        transLabel.numberOfLines = 0;

        if (ttsPath.length > 0) {
            UIButton *ttsBtn = [self buildTTSIconButtonForPath:ttsPath tintColor:accent];
            UIStackView *transRow = [[UIStackView alloc] initWithArrangedSubviews:@[transLabel, ttsBtn]];
            transRow.axis = UILayoutConstraintAxisHorizontal;
            transRow.alignment = UIStackViewAlignmentTop;
            transRow.spacing = 6;
            [arranged addObject:transRow];
        } else {
            [arranged addObject:transLabel];
        }
    } else if (ttsPath.length > 0) {
        UIButton *ttsBtn = [self buildTTSIconButtonForPath:ttsPath tintColor:accent];
        UIStackView *ttsRow = [[UIStackView alloc] initWithArrangedSubviews:@[ttsBtn, [UIView new]]];
        ttsRow.axis = UILayoutConstraintAxisHorizontal;
        [arranged addObject:ttsRow];
    }

    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:arranged];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 5;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [bubble addSubview:content];

    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:bubble.topAnchor constant:10],
        [content.leadingAnchor constraintEqualToAnchor:bubble.leadingAnchor constant:12],
        [content.trailingAnchor constraintEqualToAnchor:bubble.trailingAnchor constant:-10],
        [content.bottomAnchor constraintEqualToAnchor:bubble.bottomAnchor constant:-10],
    ]];

    UIView *spacer = [[UIView alloc] init];
    [spacer setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    [spacer setContentCompressionResistancePriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    [bubble setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *row = isSelf
        ? [[UIStackView alloc] initWithArrangedSubviews:@[spacer, bubble]]
        : [[UIStackView alloc] initWithArrangedSubviews:@[bubble, spacer]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 36;
    [bubble.widthAnchor constraintLessThanOrEqualToAnchor:row.widthAnchor multiplier:0.84].active = YES;
    return row;
}

/// Non-conversation record: clean borderless mini-app style (blue dot + 00:00:01 + origin + gray translation).
- (UIView *)buildLinearSentenceItemWithOrigin:(NSString *)origin
                                  translation:(NSString *)translation
                                    beginTime:(long long)beginTime
                                      ttsPath:(nullable NSString *)ttsPath {
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *mutedColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];

    UIView *dot = [[UIView alloc] init];
    dot.backgroundColor = brandBlue;
    dot.layer.cornerRadius = 2.5;
    [dot.widthAnchor constraintEqualToConstant:5].active = YES;
    [dot.heightAnchor constraintEqualToConstant:5].active = YES;

    UILabel *timeLbl = [[UILabel alloc] init];
    timeLbl.text = [self formatClockMs:beginTime];
    timeLbl.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
    timeLbl.textColor = mutedColor;

    NSMutableArray<UIView *> *headerViews = [NSMutableArray arrayWithObjects:dot, timeLbl, [UIView new], nil];
    if (ttsPath.length > 0) {
        [headerViews addObject:[self buildTTSIconButtonForPath:ttsPath tintColor:brandBlue]];
    }
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:headerViews];
    header.axis = UILayoutConstraintAxisHorizontal;
    header.alignment = UIStackViewAlignmentCenter;
    header.spacing = 6;

    UILabel *originLabel = [[UILabel alloc] init];
    originLabel.text = origin;
    originLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    originLabel.textColor = inkColor;
    originLabel.numberOfLines = 0;

    NSMutableArray<UIView *> *rows = [NSMutableArray arrayWithObjects:header, originLabel, nil];
    if (translation.length > 0) {
        UILabel *transLabel = [[UILabel alloc] init];
        transLabel.text = translation;
        transLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        transLabel.textColor = mutedColor;
        transLabel.numberOfLines = 0;
        [rows addObject:transLabel];
    }

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 6;
    return stack;
}

- (UIButton *)buildTTSIconButtonForPath:(NSString *)ttsPath tintColor:(UIColor *)tintColor {
    BOOL playing = (self.playingTTSPath.length > 0 && [self.playingTTSPath isEqualToString:ttsPath]);
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
    [btn setImage:[UIImage systemImageNamed:(playing ? @"stop.fill" : @"speaker.wave.2.fill") withConfiguration:symCfg] forState:UIControlStateNormal];
    btn.tintColor = tintColor;
    [btn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [btn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [btn.widthAnchor constraintEqualToConstant:28].active = YES;
    [btn.heightAnchor constraintEqualToConstant:28].active = YES;
    __weak typeof(self) weakSelf = self;
    [btn addAction:[UIAction actionWithHandler:^(__kindof UIAction * _Nonnull action) {
        (void)action;
        [weakSelf toggleTTSPlaybackAtPath:ttsPath];
    }] forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

#pragma mark - Audio Playback

- (void)toggleExpandedPlayer {
    self.playerExpanded = !self.playerExpanded;
    if (self.playerExpanded) {
        self.expandedPlayerPanel.hidden = NO;
        [UIView animateWithDuration:0.20 animations:^{
            self.expandedPlayerPanel.alpha = 1.0;
        }];
    } else {
        [self collapseExpandedPlayer];
    }
}

- (void)collapseExpandedPlayer {
    if (!self.playerExpanded && self.expandedPlayerPanel.hidden) { return; }
    self.playerExpanded = NO;
    [UIView animateWithDuration:0.18 animations:^{
        self.expandedPlayerPanel.alpha = 0.0;
    } completion:^(BOOL finished) {
        (void)finished;
        if (!self.playerExpanded) {
            self.expandedPlayerPanel.hidden = YES;
        }
    }];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    (void)scrollView;
    [self collapseExpandedPlayer];
}

- (void)playPauseMainTapped {
    if (self.isPlayingMainAudio && self.audioPlayer.isPlaying) {
        self.mainAudioPosition = self.audioPlayer.currentTime;
        [self.audioPlayer pause];
        [self updatePlayButtonIcons:NO];
        return;
    }
    if (self.isPlayingMainAudio && self.audioPlayer) {
        self.audioPlayer.rate = self.playbackRate;
        [self.audioPlayer play];
        [self updatePlayButtonIcons:YES];
        return;
    }
    NSString *path = self.detailFile.filePath;
    if (path.length == 0 || ![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
        [AITranslateStyle showToastInView:self.view message:@"本地音频文件不可用"];
        return;
    }
    [self startAudioAtPath:path isMain:YES resumeFrom:self.mainAudioPosition];
}

- (void)toggleTTSPlaybackAtPath:(NSString *)ttsPath {
    if (self.playingTTSPath.length > 0 && [self.playingTTSPath isEqualToString:ttsPath]) {
        [self stopAudio];
        [self renderContent];
        return;
    }
    [self startAudioAtPath:ttsPath isMain:NO resumeFrom:0];
}

- (void)startAudioAtPath:(NSString *)path isMain:(BOOL)isMain resumeFrom:(NSTimeInterval)startTime {
    [self stopAudio];
    if (![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
        [AITranslateStyle showToastInView:self.view message:@"音频文件不可读取"];
        return;
    }
    NSError *err = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:&err];
    if (!player) {
        [AITranslateStyle showToastInView:self.view message:err.localizedDescription ?: @"音频加载失败"];
        return;
    }
    player.enableRate = YES;
    player.rate = isMain ? self.playbackRate : 1.0f;
    player.delegate = self;
    if (isMain && startTime > 0 && startTime < player.duration) {
        player.currentTime = startTime;
    }
    self.audioPlayer = player;
    self.isPlayingMainAudio = isMain;
    self.playingTTSPath = isMain ? nil : [path copy];

    if ([player play]) {
        [self updatePlayButtonIcons:isMain];
        if (isMain) {
            __weak typeof(self) weakSelf = self;
            self.progressTimer = [NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer * _Nonnull timer) {
                (void)timer;
                [weakSelf updateProgress];
            }];
        } else {
            [self renderContent];
        }
    }
}

- (void)stopAudio {
    [self.progressTimer invalidate];
    self.progressTimer = nil;
    BOOL hadTTS = (self.playingTTSPath.length > 0);
    if (self.audioPlayer) {
        self.audioPlayer.delegate = nil;
        [self.audioPlayer stop];
        self.audioPlayer = nil;
    }
    self.isPlayingMainAudio = NO;
    self.playingTTSPath = nil;
    [self updatePlayButtonIcons:NO];
    if (hadTTS && self.sentences.count > 0) {
        [self renderContent];
    }
}

- (void)updatePlayButtonIcons:(BOOL)playing {
    UIImageSymbolConfiguration *miniCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightBold];
    [self.miniPlayButton setImage:[UIImage systemImageNamed:(playing ? @"pause.fill" : @"play.fill") withConfiguration:miniCfg]
                         forState:UIControlStateNormal];

    UIImageSymbolConfiguration *expCfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightBold];
    [self.expandedPlayButton setImage:[UIImage systemImageNamed:(playing ? @"pause.fill" : @"play.fill") withConfiguration:expCfg]
                             forState:UIControlStateNormal];
}

- (void)updateProgress {
    if (!self.audioPlayer || !self.isPlayingMainAudio) { return; }
    NSTimeInterval duration = MAX(0.01, self.audioPlayer.duration);
    NSTimeInterval current = self.audioPlayer.currentTime;
    self.mainAudioPosition = current;
    CGFloat ratio = (CGFloat)(current / duration);
    self.scrubber.value = (float)ratio;
    self.miniWaveformView.progress = ratio;
    self.elapsedTimeLabel.text = [AITranslateStyle formatDurationMilliseconds:(long)(current * 1000)];
    self.totalTimeLabel.text = [AITranslateStyle formatDurationMilliseconds:(long)(duration * 1000)];
}

- (void)scrubberChanged:(UISlider *)sender {
    if (!self.audioPlayer || !self.isPlayingMainAudio) { return; }
    self.audioPlayer.currentTime = self.audioPlayer.duration * sender.value;
    [self updateProgress];
}

- (void)seekBackwardTapped {
    if (!self.audioPlayer || !self.isPlayingMainAudio) { return; }
    self.audioPlayer.currentTime = MAX(0, self.audioPlayer.currentTime - 15.0);
    [self updateProgress];
}

- (void)seekForwardTapped {
    if (!self.audioPlayer || !self.isPlayingMainAudio) { return; }
    self.audioPlayer.currentTime = MIN(self.audioPlayer.duration, self.audioPlayer.currentTime + 15.0);
    [self updateProgress];
}

- (void)cyclePlaybackRate {
    if (self.playbackRate < 1.1f) {
        self.playbackRate = 1.25f;
    } else if (self.playbackRate < 1.4f) {
        self.playbackRate = 1.5f;
    } else if (self.playbackRate < 1.9f) {
        self.playbackRate = 2.0f;
    } else {
        self.playbackRate = 1.0f;
    }
    [self.rateButton setTitle:[NSString stringWithFormat:@"%.2gx", self.playbackRate] forState:UIControlStateNormal];
    if (self.audioPlayer && self.isPlayingMainAudio) {
        self.audioPlayer.rate = self.playbackRate;
    }
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)flag;
    if (player == self.audioPlayer) {
        BOOL wasMain = self.isPlayingMainAudio;
        if (wasMain) {
            self.mainAudioPosition = 0;
            self.scrubber.value = 0;
            self.miniWaveformView.progress = 0;
            self.elapsedTimeLabel.text = @"00:00";
        }
        [self stopAudio];
    }
}

#pragma mark - Actions

- (void)backTapped {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)copyAllTapped {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    if (self.sentences.count > 0) {
        for (ThingAudioRecordAsrResult *s in self.sentences) {
            if (s.asr.length > 0) { [lines addObject:s.asr]; }
            if (s.translate.length > 0) { [lines addObject:s.translate]; }
        }
    } else {
        if (self.detailFile.originalText.length > 0) { [lines addObject:self.detailFile.originalText]; }
        if (self.detailFile.targetText.length > 0) { [lines addObject:self.detailFile.targetText]; }
    }
    if (lines.count == 0) { return; }
    [UIPasteboard generalPasteboard].string = [lines componentsJoinedByString:@"\n"];
    [AITranslateStyle triggerLightHaptic];
    [AITranslateStyle showToastInView:self.view message:@"已复制全部内容"];
}

- (void)updateSendToNoteState {
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    BOOL alreadySent = (self.detailFile.noteFileId > 0);
    self.sendToNoteButton.enabled = !alreadySent;
    self.sendToNoteButton.backgroundColor = alreadySent ? [AITranslateStyle successColor] : brandBlue;
    [self.sendToNoteButton setTitle:(alreadySent ? @"已发送到note总结" : @"发送到note总结") forState:UIControlStateNormal];
}

- (void)sendToNoteTapped {
    if (self.detailFile.noteFileId > 0) { return; }
    self.sendToNoteButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] sendTranslationToNoteWithFileId:self.detailFile.fileId success:^(ThingAudioRecordTranslateFileMoveToNoteResult *result) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.detailFile.noteFileId = result.fileId;
        self.translateFile.noteFileId = result.fileId;
        [self updateSendToNoteState];
        [AITranslateStyle showToastInView:self.view message:@"已成功发送到note总结"];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        [self updateSendToNoteState];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"发送失败"];
    }];
}

@end

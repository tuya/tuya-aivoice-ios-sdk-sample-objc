//
//  AINoteRecordingBannerView.m
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Full-width blue gradient recording status hero card shown on AI Note Home
//  matching the mini-app: status title ("正在录音" / "录音暂停"), white mini
//  waveform with red vertical playhead line, and crisp white timer.
//

#import "AINoteRecordingBannerView.h"
#import "AINoteTheme.h"

@interface AINoteRecordingBannerView ()
@property (nonatomic, strong) UIControl *containerView;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *waveContainer;
@property (nonatomic, strong) NSArray<UIView *> *activeBars;
@property (nonatomic, strong) NSArray<UIView *> *futureBars;
@property (nonatomic, strong) UIView *playheadLine;
@property (nonatomic, strong) UILabel *timerLabel;
@property (nonatomic, strong, nullable) NSTimer *waveTimer;
@property (nonatomic, assign) BOOL isPausedState;
@end

@implementation AINoteRecordingBannerView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupUI];
    }
    return self;
}

- (void)dealloc {
    [self stopAnimating];
}

- (void)setupUI {
    self.containerView = [[UIControl alloc] init];
    self.containerView.layer.cornerRadius = 20;
    self.containerView.layer.masksToBounds = YES;
    [self.containerView addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
    [self.containerView addTarget:self action:@selector(handleTouchDown) forControlEvents:UIControlEventTouchDown];
    [self.containerView addTarget:self action:@selector(handleTouchUp) forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchUpInside];
    self.containerView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.containerView];

    self.layer.shadowColor = [UIColor colorWithRed:0x22/255.0 green:0x76/255.0 blue:0xFF/255.0 alpha:1.0].CGColor;
    self.layer.shadowOpacity = 0.22;
    self.layer.shadowOffset = CGSizeMake(0, 8);
    self.layer.shadowRadius = 16;

    self.gradientLayer = [CAGradientLayer layer];
    self.gradientLayer.colors = @[
        (id)[UIColor colorWithRed:0x2B/255.0 green:0x7A/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0x42/255.0 green:0x93/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
    ];
    self.gradientLayer.startPoint = CGPointMake(0, 0.5);
    self.gradientLayer.endPoint = CGPointMake(1, 0.5);
    [self.containerView.layer insertSublayer:self.gradientLayer atIndex:0];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = UIColor.whiteColor;
    self.titleLabel.text = @"正在录音";
    self.titleLabel.userInteractionEnabled = NO;
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    // Stylized waveform with vertical red playhead (matches mini-app hero card)
    self.waveContainer = [[UIView alloc] init];
    self.waveContainer.userInteractionEnabled = NO;
    self.waveContainer.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *leftStack = [[UIStackView alloc] init];
    leftStack.axis = UILayoutConstraintAxisHorizontal;
    leftStack.alignment = UIStackViewAlignmentCenter;
    leftStack.spacing = 4;
    leftStack.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableArray<UIView *> *activeBars = [NSMutableArray array];
    NSArray<NSNumber *> *leftHeights = @[@16, @32, @44, @24, @36];
    for (NSNumber *h in leftHeights) {
        UIView *bar = [[UIView alloc] init];
        bar.backgroundColor = UIColor.whiteColor;
        bar.layer.cornerRadius = 2;
        bar.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [bar.widthAnchor constraintEqualToConstant:4],
            [bar.heightAnchor constraintEqualToConstant:h.doubleValue],
        ]];
        [leftStack addArrangedSubview:bar];
        [activeBars addObject:bar];
    }
    self.activeBars = activeBars;

    self.playheadLine = [[UIView alloc] init];
    self.playheadLine.backgroundColor = [UIColor colorWithRed:0xF4/255.0 green:0x3F/255.0 blue:0x36/255.0 alpha:1.0];
    self.playheadLine.layer.cornerRadius = 1.5;
    self.playheadLine.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *rightStack = [[UIStackView alloc] init];
    rightStack.axis = UILayoutConstraintAxisHorizontal;
    rightStack.alignment = UIStackViewAlignmentCenter;
    rightStack.spacing = 4;
    rightStack.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableArray<UIView *> *futureBars = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIView *bar = [[UIView alloc] init];
        bar.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.65];
        bar.layer.cornerRadius = 2;
        bar.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [bar.widthAnchor constraintEqualToConstant:4],
            [bar.heightAnchor constraintEqualToConstant:10],
        ]];
        [rightStack addArrangedSubview:bar];
        [futureBars addObject:bar];
    }
    self.futureBars = futureBars;

    [self.waveContainer addSubview:leftStack];
    [self.waveContainer addSubview:self.playheadLine];
    [self.waveContainer addSubview:rightStack];

    self.timerLabel = [[UILabel alloc] init];
    self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:22 weight:UIFontWeightSemibold];
    self.timerLabel.textColor = UIColor.whiteColor;
    self.timerLabel.text = @"00:00";
    self.timerLabel.textAlignment = NSTextAlignmentRight;
    self.timerLabel.userInteractionEnabled = NO;
    self.timerLabel.translatesAutoresizingMaskIntoConstraints = NO;

    [self.containerView addSubview:self.titleLabel];
    [self.containerView addSubview:self.waveContainer];
    [self.containerView addSubview:self.timerLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.containerView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.containerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.containerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.containerView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.containerView.leadingAnchor constant:24],
        [self.titleLabel.centerYAnchor constraintEqualToAnchor:self.containerView.centerYAnchor],
        [self.titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.waveContainer.leadingAnchor constant:-12],

        [self.waveContainer.centerYAnchor constraintEqualToAnchor:self.containerView.centerYAnchor],
        [self.waveContainer.trailingAnchor constraintEqualToAnchor:self.timerLabel.leadingAnchor constant:-18],
        [self.waveContainer.heightAnchor constraintEqualToConstant:52],

        [leftStack.leadingAnchor constraintEqualToAnchor:self.waveContainer.leadingAnchor],
        [leftStack.centerYAnchor constraintEqualToAnchor:self.waveContainer.centerYAnchor],

        [self.playheadLine.leadingAnchor constraintEqualToAnchor:leftStack.trailingAnchor constant:4],
        [self.playheadLine.centerYAnchor constraintEqualToAnchor:self.waveContainer.centerYAnchor],
        [self.playheadLine.widthAnchor constraintEqualToConstant:3],
        [self.playheadLine.heightAnchor constraintEqualToConstant:50],

        [rightStack.leadingAnchor constraintEqualToAnchor:self.playheadLine.trailingAnchor constant:4],
        [rightStack.trailingAnchor constraintEqualToAnchor:self.waveContainer.trailingAnchor],
        [rightStack.centerYAnchor constraintEqualToAnchor:self.waveContainer.centerYAnchor],

        [self.timerLabel.centerYAnchor constraintEqualToAnchor:self.containerView.centerYAnchor],
        [self.timerLabel.trailingAnchor constraintEqualToAnchor:self.containerView.trailingAnchor constant:-22],
        [self.timerLabel.widthAnchor constraintGreaterThanOrEqualToConstant:68],
    ]];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.gradientLayer.frame = self.containerView.bounds;
    self.gradientLayer.cornerRadius = self.containerView.layer.cornerRadius;
}

- (void)handleTouchDown {
    [UIView animateWithDuration:0.12 animations:^{
        self.containerView.transform = CGAffineTransformMakeScale(0.98, 0.98);
        self.containerView.alpha = 0.92;
    }];
}

- (void)handleTouchUp {
    [UIView animateWithDuration:0.15 animations:^{
        self.containerView.transform = CGAffineTransformIdentity;
        self.containerView.alpha = 1.0;
    }];
}

- (void)handleTap {
    if (self.onTap) {
        self.onTap();
    }
}

- (void)updateWithRecording:(BOOL)isRecording
                     paused:(BOOL)isPaused
                 durationMs:(long long)durationMs
                 deviceName:(nullable NSString *)deviceName {
    self.hidden = !isRecording;
    self.isPausedState = isPaused;
    if (!isRecording) {
        [self stopAnimating];
        return;
    }

    self.titleLabel.text = isPaused ? @"录音暂停" : @"正在录音";
    self.timerLabel.text = [AINoteTheme formatDurationMs:durationMs];

    if (isPaused) {
        self.gradientLayer.colors = @[
            (id)[UIColor colorWithRed:0x2B/255.0 green:0x7A/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0x3C/255.0 green:0x8E/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
        ];
        [self stopAnimating];
    } else {
        self.gradientLayer.colors = @[
            (id)[UIColor colorWithRed:0x1E/255.0 green:0x6F/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0x3B/255.0 green:0x91/255.0 blue:0xFF/255.0 alpha:1.0].CGColor,
        ];
        [self startAnimating];
    }
}

- (void)startAnimating {
    if (!self.waveTimer) {
        __weak typeof(self) weakSelf = self;
        self.waveTimer = [NSTimer scheduledTimerWithTimeInterval:0.22 repeats:YES block:^(NSTimer * _Nonnull timer) {
            [weakSelf animateBars];
        }];
    }
}

- (void)stopAnimating {
    [self.waveTimer invalidate];
    self.waveTimer = nil;
    for (UIView *bar in self.activeBars) {
        bar.transform = CGAffineTransformIdentity;
    }
}

- (void)animateBars {
    if (self.isPausedState || self.hidden) { return; }
    [UIView animateWithDuration:0.20 animations:^{
        for (UIView *bar in self.activeBars) {
            CGFloat scale = 0.42 + (arc4random_uniform(68) / 100.0);
            bar.transform = CGAffineTransformMakeScale(1.0, scale);
        }
    }];
}

@end

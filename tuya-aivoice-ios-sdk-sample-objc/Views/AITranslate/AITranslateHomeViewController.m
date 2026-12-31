//
//  AITranslateHomeViewController.m
//  AIVoiceDemo
//
//  High-fidelity Native AI Translate Home matching the latest mini-app UI:
//  clean off-white canvas, "AI 翻译" header + gift benefits icon, minimal
//  device avatar row, signature notched folder-tab translation card,
//  2-column "同声传译" / "对话翻译" cards, and "历史记录" with 3D folder empty state.
//

#import "AITranslateHomeViewController.h"
#import "AINativeSelectionPopup.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "DeviceService.h"
#import "AITranslateComponents.h"
#import "AITranslateFaceToFaceViewController.h"
#import "AITranslateSimultaneousViewController.h"
#import "AITranslateCallViewController.h"
#import "AITranslateHistoryViewController.h"
#import "AITranslateHistoryDetailViewController.h"
#import "MineBenefitsViewController.h"
#import <AVFAudio/AVFAudio.h>

static NSInteger const kMaxTextTranslateLength = 1500;

#pragma mark - Notched Folder-Tab Translation Card

@interface AITranslateNotchedCardView : UIView
@property (nonatomic, strong) CAShapeLayer *bgLayer;
@property (nonatomic, assign) CGFloat tabWidthRatio;
@property (nonatomic, assign) CGFloat tabHeight;
@end

@implementation AITranslateNotchedCardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        _tabWidthRatio = 0.76;
        _tabHeight = 48.0;
        _bgLayer = [CAShapeLayer layer];
        _bgLayer.fillColor = UIColor.whiteColor.CGColor;
        _bgLayer.shadowColor = UIColor.blackColor.CGColor;
        _bgLayer.shadowOpacity = 0.03;
        _bgLayer.shadowOffset = CGSizeMake(0, 4);
        _bgLayer.shadowRadius = 12;
        [self.layer insertSublayer:_bgLayer atIndex:0];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);
    if (w <= 40 || h <= self.tabHeight + 20) { return; }

    CGFloat r = 20.0;
    CGFloat th = self.tabHeight;
    CGFloat tw = floor(w * self.tabWidthRatio);
    CGFloat curveW = 24.0;

    UIBezierPath *path = [UIBezierPath bezierPath];
    // Start bottom-left edge moving clockwise
    [path moveToPoint:CGPointMake(0, r)];
    // Top-left corner of raised tab
    [path addArcWithCenter:CGPointMake(r, r) radius:r startAngle:M_PI endAngle:M_PI * 1.5 clockwise:YES];
    // Top edge of raised tab
    [path addLineToPoint:CGPointMake(tw - r, 0)];
    // Top-right corner of raised tab
    [path addArcWithCenter:CGPointMake(tw - r, r) radius:r startAngle:M_PI * 1.5 endAngle:0 clockwise:YES];
    // Smooth concave S-shoulder down to main body top edge (y = th)
    [path addCurveToPoint:CGPointMake(tw + curveW, th)
            controlPoint1:CGPointMake(tw, th - 6)
            controlPoint2:CGPointMake(tw + 6, th)];
    // Top edge of lower right step
    [path addLineToPoint:CGPointMake(w - r, th)];
    // Top-right corner of main body
    [path addArcWithCenter:CGPointMake(w - r, th + r) radius:r startAngle:M_PI * 1.5 endAngle:0 clockwise:YES];
    // Right edge
    [path addLineToPoint:CGPointMake(w, h - r)];
    // Bottom-right corner
    [path addArcWithCenter:CGPointMake(w - r, h - r) radius:r startAngle:0 endAngle:M_PI * 0.5 clockwise:YES];
    // Bottom edge
    [path addLineToPoint:CGPointMake(r, h)];
    // Bottom-left corner
    [path addArcWithCenter:CGPointMake(r, h - r) radius:r startAngle:M_PI * 0.5 endAngle:M_PI clockwise:YES];
    [path closePath];

    self.bgLayer.frame = self.bounds;
    self.bgLayer.path = path.CGPath;
    self.bgLayer.shadowPath = path.CGPath;
}

@end

#pragma mark - Minimal Soft 3D Folder Empty Illustration

@interface AITranslateEmptyFolderView : UIView
@end

@implementation AITranslateEmptyFolderView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
    }
    return self;
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) { return; }

    CGFloat w = CGRectGetWidth(rect);
    CGFloat h = CGRectGetHeight(rect);
    CGFloat fw = MIN(w, 108.0);
    CGFloat fh = MIN(h, 88.0);
    CGFloat ox = (w - fw) / 2.0;
    CGFloat oy = (h - fh) / 2.0;

    // Back folder body with top-left tab
    UIBezierPath *back = [UIBezierPath bezierPath];
    CGFloat r = 10.0;
    [back moveToPoint:CGPointMake(ox, oy + 14 + r)];
    [back addArcWithCenter:CGPointMake(ox + r, oy + 14 + r) radius:r startAngle:M_PI endAngle:M_PI * 1.5 clockwise:YES];
    [back addLineToPoint:CGPointMake(ox + 34, oy + 14)];
    [back addQuadCurveToPoint:CGPointMake(ox + 44, oy + 6) controlPoint:CGPointMake(ox + 39, oy + 14)];
    [back addLineToPoint:CGPointMake(ox + fw - r, oy + 6)];
    [back addArcWithCenter:CGPointMake(ox + fw - r, oy + 6 + r) radius:r startAngle:M_PI * 1.5 endAngle:0 clockwise:YES];
    [back addLineToPoint:CGPointMake(ox + fw, oy + fh - r)];
    [back addArcWithCenter:CGPointMake(ox + fw - r, oy + fh - r) radius:r startAngle:0 endAngle:M_PI * 0.5 clockwise:YES];
    [back addLineToPoint:CGPointMake(ox + r, oy + fh)];
    [back addArcWithCenter:CGPointMake(ox + r, oy + fh - r) radius:r startAngle:M_PI * 0.5 endAngle:M_PI clockwise:YES];
    [back closePath];

    [[UIColor colorWithRed:0xE4/255.0 green:0xE7/255.0 blue:0xEC/255.0 alpha:1.0] setFill];
    [back fill];

    // Inner white sheet peeking out
    UIBezierPath *sheet = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(ox + 8, oy + 16, fw - 16, fh - 26) cornerRadius:6];
    [[UIColor colorWithWhite:1.0 alpha:0.92] setFill];
    [sheet fill];

    // Soft translucent front flap
    UIBezierPath *front = [UIBezierPath bezierPath];
    [front moveToPoint:CGPointMake(ox, oy + 32)];
    [front addQuadCurveToPoint:CGPointMake(ox + 10, oy + 24) controlPoint:CGPointMake(ox + 1, oy + 24)];
    [front addLineToPoint:CGPointMake(ox + fw - 10, oy + 24)];
    [front addQuadCurveToPoint:CGPointMake(ox + fw, oy + 34) controlPoint:CGPointMake(ox + fw, oy + 24)];
    [front addLineToPoint:CGPointMake(ox + fw - 4, oy + fh - 8)];
    [front addQuadCurveToPoint:CGPointMake(ox + fw - 14, oy + fh) controlPoint:CGPointMake(ox + fw - 5, oy + fh)];
    [front addLineToPoint:CGPointMake(ox + 14, oy + fh)];
    [front addQuadCurveToPoint:CGPointMake(ox + 4, oy + fh - 8) controlPoint:CGPointMake(ox + 5, oy + fh)];
    [front closePath];

    CGContextSaveGState(ctx);
    [front addClip];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[
        (__bridge id)[UIColor colorWithWhite:1.0 alpha:0.96].CGColor,
        (__bridge id)[UIColor colorWithRed:0xEB/255.0 green:0xED/255.0 blue:0xF2/255.0 alpha:0.96].CGColor,
    ];
    CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, oy + 24), CGPointMake(0, oy + fh), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    [[UIColor colorWithRed:0xDD/255.0 green:0xE1/255.0 blue:0xE8/255.0 alpha:0.8] setStroke];
    front.lineWidth = 0.8;
    [front stroke];
}

@end

#pragma mark - Minimal Device Avatar Icon View

@interface AITranslateDeviceAvatarView : UIView
@property (nonatomic, strong) UIImageView *iconView;
@end

@implementation AITranslateDeviceAvatarView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:0xE5/255.0 green:0xE7/255.0 blue:0xEB/255.0 alpha:1.0];
        self.layer.cornerRadius = 20;
        self.userInteractionEnabled = NO;

        UIView *inner = [[UIView alloc] init];
        inner.backgroundColor = [UIColor colorWithRed:0xD1/255.0 green:0xD5/255.0 blue:0xDB/255.0 alpha:1.0];
        inner.layer.cornerRadius = 11;
        inner.layer.borderWidth = 2.0;
        inner.layer.borderColor = UIColor.whiteColor.CGColor;
        inner.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:inner];

        _iconView = [[UIImageView alloc] init];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightMedium];
        _iconView.image = [UIImage systemImageNamed:@"headphones" withConfiguration:cfg];
        _iconView.tintColor = UIColor.whiteColor;
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [inner addSubview:_iconView];

        [NSLayoutConstraint activateConstraints:@[
            [inner.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [inner.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [inner.widthAnchor constraintEqualToConstant:28],
            [inner.heightAnchor constraintEqualToConstant:28],
            [_iconView.centerXAnchor constraintEqualToAnchor:inner.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:inner.centerYAnchor],
        ]];
    }
    return self;
}

- (void)updateForDevice:(nullable ThingSmartDeviceModel *)device {
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightMedium];
    if (device) {
        BOOL online = [[DeviceService sharedInstance] isDeviceCurrentlyOnline:device];
        self.backgroundColor = online
            ? [UIColor colorWithRed:0xDC/255.0 green:0xEA/255.0 blue:0xFF/255.0 alpha:1.0]
            : [UIColor colorWithRed:0xE5/255.0 green:0xE7/255.0 blue:0xEB/255.0 alpha:1.0];
        self.iconView.image = [UIImage systemImageNamed:@"headphones" withConfiguration:cfg];
        self.iconView.tintColor = online ? [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0] : UIColor.whiteColor;
    } else {
        self.backgroundColor = [UIColor colorWithRed:0xE5/255.0 green:0xE7/255.0 blue:0xEB/255.0 alpha:1.0];
        self.iconView.image = [UIImage systemImageNamed:@"iphone" withConfiguration:cfg];
        self.iconView.tintColor = UIColor.whiteColor;
    }
}

@end

#pragma mark - AITranslateHomeViewController

@interface AITranslateHomeViewController () <UITextViewDelegate, AITranslateTTSReadyListener, AVAudioPlayerDelegate>

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;

// Device row
@property (nonatomic, strong) AITranslateDeviceAvatarView *deviceAvatarView;
@property (nonatomic, strong) UILabel *deviceNameLabel;

// Notched Folder-Tab Translation Card
@property (nonatomic, strong) AITranslateNotchedCardView *translateCard;
@property (nonatomic, strong) UIButton *sourceLangButton;
@property (nonatomic, strong) UIButton *swapLangButton;
@property (nonatomic, strong) UIButton *targetLangButton;
@property (nonatomic, strong) UITextView *inputTextView;
@property (nonatomic, strong) UILabel *placeholderLabel;
@property (nonatomic, strong) UIButton *quickTTSButton;
@property (nonatomic, strong) UIView *inputActionRow;
@property (nonatomic, strong) UILabel *charCountLabel;
@property (nonatomic, strong) UIButton *clearButton;
@property (nonatomic, strong) UIButton *translateButton;
@property (nonatomic, strong) UIView *resultContainer;
@property (nonatomic, strong) UIActivityIndicatorView *loadingSpinner;
@property (nonatomic, strong) UILabel *resultTextLabel;
@property (nonatomic, strong) UIButton *ttsPlayButton;
@property (nonatomic, strong) UIButton *resultCopyButton;
@property (nonatomic, strong) UILabel *ttsStatusLabel;

// Recent History
@property (nonatomic, strong) UIStackView *callTranslateRow;
@property (nonatomic, strong) UIStackView *historyListStack;
@property (nonatomic, copy) NSArray<ThingAudioRecordTranslateFile *> *recentHistory;

// Data & State
@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *languages;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;
@property (nonatomic, strong, nullable) ThingSmartDeviceModel *selectedDevice;
@property (nonatomic, copy, nullable) NSString *currentTaskId;
@property (nonatomic, copy, nullable) NSString *currentTTSPath;
@property (nonatomic, assign) BOOL translating;
@property (nonatomic, strong, nullable) AVAudioPlayer *audioPlayer;

@end

@implementation AITranslateHomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];
    self.languages = [[AITranslateService sharedInstance] fallbackLanguages];
    self.recentHistory = @[];

    [self setupUI];
    [[AITranslateService sharedInstance] addTTSListener:self];

    UITapGestureRecognizer *tapDismiss = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tapDismiss.cancelsTouchesInView = NO;
    [self.scrollView addGestureRecognizer:tapDismiss];

    [self loadLanguages];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    [self loadDevices];
    [self loadRecentHistory];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopTTSPlayback];
    if (self.isMovingFromParentViewController || self.navigationController.topViewController != self) {
        [self.navigationController setNavigationBarHidden:NO animated:animated];
    }
}

- (void)dealloc {
    [[AITranslateService sharedInstance] removeTTSListener:self];
    [self stopTTSPlayback];
}

#pragma mark - UI Setup

- (void)setupUI {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    UIRefreshControl *refresh = [[UIRefreshControl alloc] init];
    [refresh addTarget:self action:@selector(handleRefresh:) forControlEvents:UIControlEventValueChanged];
    self.scrollView.refreshControl = refresh;
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 16;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:8],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-28],
    ]];

    [self.contentStack addArrangedSubview:[self buildHeaderView]];
    [self.contentStack addArrangedSubview:[self buildDeviceRow]];
    [self.contentStack addArrangedSubview:[self buildTextTranslateCard]];
    [self.contentStack addArrangedSubview:[self buildModesRow]];
    [self.contentStack setCustomSpacing:26 afterView:self.contentStack.arrangedSubviews.lastObject];
    [self.contentStack addArrangedSubview:[self buildHistorySection]];
}

- (UIView *)buildHeaderView {
    UIView *container = [[UIView alloc] init];
    UIColor *ink = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = @"AI 翻译";
    titleLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightBold];
    titleLabel.textColor = ink;
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:titleLabel];

    UIButton *giftBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *giftCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightRegular];
    [giftBtn setImage:[UIImage systemImageNamed:@"gift" withConfiguration:giftCfg] forState:UIControlStateNormal];
    giftBtn.tintColor = ink;
    [giftBtn addTarget:self action:@selector(openBenefits) forControlEvents:UIControlEventTouchUpInside];
    giftBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:giftBtn];

    [NSLayoutConstraint activateConstraints:@[
        [container.heightAnchor constraintEqualToConstant:42],
        [titleLabel.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [titleLabel.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
        [giftBtn.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-2],
        [giftBtn.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
        [giftBtn.widthAnchor constraintEqualToConstant:40],
        [giftBtn.heightAnchor constraintEqualToConstant:40],
    ]];
    return container;
}

- (UIView *)buildDeviceRow {
    UIControl *row = [[UIControl alloc] init];
    [row addTarget:self action:@selector(deviceBadgeTapped) forControlEvents:UIControlEventTouchUpInside];

    self.deviceAvatarView = [[AITranslateDeviceAvatarView alloc] init];
    self.deviceAvatarView.translatesAutoresizingMaskIntoConstraints = NO;

    self.deviceNameLabel = [[UILabel alloc] init];
    self.deviceNameLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    self.deviceNameLabel.textColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    self.deviceNameLabel.hidden = YES;
    self.deviceNameLabel.userInteractionEnabled = NO;
    self.deviceNameLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chevCfg]];
    chev.tintColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    chev.userInteractionEnabled = NO;
    chev.translatesAutoresizingMaskIntoConstraints = NO;

    [row addSubview:self.deviceAvatarView];
    [row addSubview:self.deviceNameLabel];
    [row addSubview:chev];

    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:44],
        [self.deviceAvatarView.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [self.deviceAvatarView.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [self.deviceAvatarView.widthAnchor constraintEqualToConstant:40],
        [self.deviceAvatarView.heightAnchor constraintEqualToConstant:40],

        [self.deviceNameLabel.leadingAnchor constraintEqualToAnchor:self.deviceAvatarView.trailingAnchor constant:12],
        [self.deviceNameLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [self.deviceNameLabel.trailingAnchor constraintLessThanOrEqualToAnchor:chev.leadingAnchor constant:-12],

        [chev.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-4],
        [chev.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];
    return row;
}

- (UIView *)buildTextTranslateCard {
    self.translateCard = [[AITranslateNotchedCardView alloc] init];

    UIColor *ink = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    // Raised folder-tab language selector row
    UIView *tabRow = [[UIView alloc] init];
    tabRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *triCfg = [UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightBold];
    UIImage *triImg = [UIImage systemImageNamed:@"arrowtriangle.down.fill" withConfiguration:triCfg];

    self.sourceLangButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sourceLangButton.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    [self.sourceLangButton setTitleColor:ink forState:UIControlStateNormal];
    [self.sourceLangButton setImage:triImg forState:UIControlStateNormal];
    self.sourceLangButton.tintColor = ink;
    self.sourceLangButton.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.sourceLangButton.imageEdgeInsets = UIEdgeInsetsMake(1, 6, 0, -6);
    [self.sourceLangButton addTarget:self action:@selector(sourceLangTapped) forControlEvents:UIControlEventTouchUpInside];
    self.sourceLangButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.swapLangButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.swapLangButton.backgroundColor = [UIColor colorWithRed:0xEC/255.0 green:0xF1/255.0 blue:0xFF/255.0 alpha:1.0];
    self.swapLangButton.layer.cornerRadius = 11;
    UIImageSymbolConfiguration *swapCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
    [self.swapLangButton setImage:[UIImage systemImageNamed:@"arrow.left.arrow.right" withConfiguration:swapCfg] forState:UIControlStateNormal];
    self.swapLangButton.tintColor = brandBlue;
    [self.swapLangButton addTarget:self action:@selector(swapLangTapped) forControlEvents:UIControlEventTouchUpInside];
    self.swapLangButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.targetLangButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.targetLangButton.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    [self.targetLangButton setTitleColor:ink forState:UIControlStateNormal];
    [self.targetLangButton setImage:triImg forState:UIControlStateNormal];
    self.targetLangButton.tintColor = ink;
    self.targetLangButton.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.targetLangButton.imageEdgeInsets = UIEdgeInsetsMake(1, 6, 0, -6);
    [self.targetLangButton addTarget:self action:@selector(targetLangTapped) forControlEvents:UIControlEventTouchUpInside];
    self.targetLangButton.translatesAutoresizingMaskIntoConstraints = NO;

    [tabRow addSubview:self.sourceLangButton];
    [tabRow addSubview:self.swapLangButton];
    [tabRow addSubview:self.targetLangButton];

    // Main input body
    UIView *inputRow = [[UIView alloc] init];
    inputRow.translatesAutoresizingMaskIntoConstraints = NO;

    self.inputTextView = [[UITextView alloc] init];
    self.inputTextView.backgroundColor = UIColor.clearColor;
    self.inputTextView.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    self.inputTextView.textColor = ink;
    self.inputTextView.delegate = self;
    self.inputTextView.scrollEnabled = NO;
    self.inputTextView.returnKeyType = UIReturnKeyDone;
    self.inputTextView.textContainerInset = UIEdgeInsetsMake(6, 0, 6, 0);
    self.inputTextView.textContainer.lineFragmentPadding = 0;
    self.inputTextView.translatesAutoresizingMaskIntoConstraints = NO;

    self.placeholderLabel = [[UILabel alloc] init];
    self.placeholderLabel.text = @"请输入需要翻译的内容";
    self.placeholderLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    self.placeholderLabel.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    self.placeholderLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.quickTTSButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.quickTTSButton.backgroundColor = [UIColor colorWithRed:0xEF/255.0 green:0xF4/255.0 blue:0xFF/255.0 alpha:1.0];
    self.quickTTSButton.layer.cornerRadius = 17;
    UIImageSymbolConfiguration *waveCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    [self.quickTTSButton setImage:[UIImage systemImageNamed:@"wave.3.right" withConfiguration:waveCfg] forState:UIControlStateNormal];
    self.quickTTSButton.tintColor = brandBlue;
    [self.quickTTSButton addTarget:self action:@selector(quickActionTapped) forControlEvents:UIControlEventTouchUpInside];
    self.quickTTSButton.translatesAutoresizingMaskIntoConstraints = NO;

    [inputRow addSubview:self.inputTextView];
    [inputRow addSubview:self.placeholderLabel];
    [inputRow addSubview:self.quickTTSButton];

    // Conditional action row (appears once user enters text)
    self.inputActionRow = [[UIView alloc] init];
    self.inputActionRow.hidden = YES;

    self.charCountLabel = [[UILabel alloc] init];
    self.charCountLabel.text = @"0/1500";
    self.charCountLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    self.charCountLabel.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];

    self.clearButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.clearButton setTitle:@"清空" forState:UIControlStateNormal];
    [self.clearButton setTitleColor:[UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0] forState:UIControlStateNormal];
    self.clearButton.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [self.clearButton addTarget:self action:@selector(clearInputTapped) forControlEvents:UIControlEventTouchUpInside];

    self.translateButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.translateButton setTitle:@"翻译" forState:UIControlStateNormal];
    [self.translateButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.translateButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    self.translateButton.backgroundColor = brandBlue;
    self.translateButton.layer.cornerRadius = 16;
    self.translateButton.contentEdgeInsets = UIEdgeInsetsMake(0, 18, 0, 18);
    [self.translateButton.heightAnchor constraintEqualToConstant:32].active = YES;
    [self.translateButton addTarget:self action:@selector(translateTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *actStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.charCountLabel, [UIView new], self.clearButton, self.translateButton]];
    actStack.axis = UILayoutConstraintAxisHorizontal;
    actStack.alignment = UIStackViewAlignmentCenter;
    actStack.spacing = 12;
    actStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.inputActionRow addSubview:actStack];
    [NSLayoutConstraint activateConstraints:@[
        [actStack.topAnchor constraintEqualToAnchor:self.inputActionRow.topAnchor],
        [actStack.leadingAnchor constraintEqualToAnchor:self.inputActionRow.leadingAnchor],
        [actStack.trailingAnchor constraintEqualToAnchor:self.inputActionRow.trailingAnchor],
        [actStack.bottomAnchor constraintEqualToAnchor:self.inputActionRow.bottomAnchor],
    ]];

    // Inline result panel
    self.resultContainer = [[UIView alloc] init];
    self.resultContainer.hidden = YES;

    UIView *divider = [[UIView alloc] init];
    divider.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF5/255.0 alpha:1.0];
    [divider.heightAnchor constraintEqualToConstant:1.0].active = YES;

    UILabel *resultHeaderTitle = [[UILabel alloc] init];
    resultHeaderTitle.text = @"译文结果";
    resultHeaderTitle.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    resultHeaderTitle.textColor = brandBlue;

    self.ttsStatusLabel = [[UILabel alloc] init];
    self.ttsStatusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
    self.ttsStatusLabel.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];

    UIImageSymbolConfiguration *playCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    self.ttsPlayButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.ttsPlayButton setImage:[UIImage systemImageNamed:@"speaker.wave.2.fill" withConfiguration:playCfg] forState:UIControlStateNormal];
    self.ttsPlayButton.tintColor = brandBlue;
    self.ttsPlayButton.backgroundColor = [UIColor colorWithRed:0xEF/255.0 green:0xF4/255.0 blue:0xFF/255.0 alpha:1.0];
    self.ttsPlayButton.layer.cornerRadius = 15;
    self.ttsPlayButton.enabled = NO;
    [self.ttsPlayButton.widthAnchor constraintEqualToConstant:30].active = YES;
    [self.ttsPlayButton.heightAnchor constraintEqualToConstant:30].active = YES;
    [self.ttsPlayButton addTarget:self action:@selector(ttsPlayTapped) forControlEvents:UIControlEventTouchUpInside];

    self.resultCopyButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.resultCopyButton setImage:[UIImage systemImageNamed:@"doc.on.doc" withConfiguration:playCfg] forState:UIControlStateNormal];
    self.resultCopyButton.tintColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
    self.resultCopyButton.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
    self.resultCopyButton.layer.cornerRadius = 15;
    [self.resultCopyButton.widthAnchor constraintEqualToConstant:30].active = YES;
    [self.resultCopyButton.heightAnchor constraintEqualToConstant:30].active = YES;
    [self.resultCopyButton addTarget:self action:@selector(copyResultTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *resultHeader = [[UIStackView alloc] initWithArrangedSubviews:@[resultHeaderTitle, self.ttsStatusLabel, [UIView new], self.ttsPlayButton, self.resultCopyButton]];
    resultHeader.axis = UILayoutConstraintAxisHorizontal;
    resultHeader.alignment = UIStackViewAlignmentCenter;
    resultHeader.spacing = 8;

    self.loadingSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.loadingSpinner.color = brandBlue;
    self.loadingSpinner.hidesWhenStopped = YES;

    self.resultTextLabel = [[UILabel alloc] init];
    self.resultTextLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightMedium];
    self.resultTextLabel.textColor = ink;
    self.resultTextLabel.numberOfLines = 0;

    UIStackView *resultStack = [[UIStackView alloc] initWithArrangedSubviews:@[divider, resultHeader, self.loadingSpinner, self.resultTextLabel]];
    resultStack.axis = UILayoutConstraintAxisVertical;
    resultStack.spacing = 10;
    resultStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.resultContainer addSubview:resultStack];
    [NSLayoutConstraint activateConstraints:@[
        [resultStack.topAnchor constraintEqualToAnchor:self.resultContainer.topAnchor constant:2],
        [resultStack.leadingAnchor constraintEqualToAnchor:self.resultContainer.leadingAnchor],
        [resultStack.trailingAnchor constraintEqualToAnchor:self.resultContainer.trailingAnchor],
        [resultStack.bottomAnchor constraintEqualToAnchor:self.resultContainer.bottomAnchor],
    ]];

    UIStackView *bodyStack = [[UIStackView alloc] initWithArrangedSubviews:@[inputRow, self.inputActionRow, self.resultContainer]];
    bodyStack.axis = UILayoutConstraintAxisVertical;
    bodyStack.spacing = 12;
    bodyStack.translatesAutoresizingMaskIntoConstraints = NO;

    [self.translateCard addSubview:tabRow];
    [self.translateCard addSubview:bodyStack];

    [NSLayoutConstraint activateConstraints:@[
        [tabRow.topAnchor constraintEqualToAnchor:self.translateCard.topAnchor],
        [tabRow.leadingAnchor constraintEqualToAnchor:self.translateCard.leadingAnchor],
        [tabRow.widthAnchor constraintEqualToAnchor:self.translateCard.widthAnchor multiplier:0.76],
        [tabRow.heightAnchor constraintEqualToConstant:48],

        [self.swapLangButton.centerXAnchor constraintEqualToAnchor:tabRow.centerXAnchor constant:12],
        [self.swapLangButton.centerYAnchor constraintEqualToAnchor:tabRow.centerYAnchor constant:2],
        [self.swapLangButton.widthAnchor constraintEqualToConstant:34],
        [self.swapLangButton.heightAnchor constraintEqualToConstant:22],

        [self.sourceLangButton.centerYAnchor constraintEqualToAnchor:self.swapLangButton.centerYAnchor],
        [self.sourceLangButton.leadingAnchor constraintEqualToAnchor:tabRow.leadingAnchor constant:18],
        [self.sourceLangButton.trailingAnchor constraintLessThanOrEqualToAnchor:self.swapLangButton.leadingAnchor constant:-8],

        [self.targetLangButton.centerYAnchor constraintEqualToAnchor:self.swapLangButton.centerYAnchor],
        [self.targetLangButton.leadingAnchor constraintEqualToAnchor:self.swapLangButton.trailingAnchor constant:14],
        [self.targetLangButton.trailingAnchor constraintLessThanOrEqualToAnchor:tabRow.trailingAnchor constant:-10],

        [bodyStack.topAnchor constraintEqualToAnchor:tabRow.bottomAnchor constant:14],
        [bodyStack.leadingAnchor constraintEqualToAnchor:self.translateCard.leadingAnchor constant:18],
        [bodyStack.trailingAnchor constraintEqualToAnchor:self.translateCard.trailingAnchor constant:-18],
        [bodyStack.bottomAnchor constraintEqualToAnchor:self.translateCard.bottomAnchor constant:-20],

        [inputRow.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [self.inputTextView.topAnchor constraintEqualToAnchor:inputRow.topAnchor],
        [self.inputTextView.bottomAnchor constraintEqualToAnchor:inputRow.bottomAnchor],
        [self.inputTextView.leadingAnchor constraintEqualToAnchor:inputRow.leadingAnchor],
        [self.inputTextView.trailingAnchor constraintEqualToAnchor:self.quickTTSButton.leadingAnchor constant:-10],

        [self.placeholderLabel.topAnchor constraintEqualToAnchor:inputRow.topAnchor constant:6],
        [self.placeholderLabel.leadingAnchor constraintEqualToAnchor:inputRow.leadingAnchor],
        [self.placeholderLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.quickTTSButton.leadingAnchor constant:-10],

        [self.quickTTSButton.trailingAnchor constraintEqualToAnchor:inputRow.trailingAnchor],
        [self.quickTTSButton.topAnchor constraintEqualToAnchor:inputRow.topAnchor constant:2],
        [self.quickTTSButton.widthAnchor constraintEqualToConstant:34],
        [self.quickTTSButton.heightAnchor constraintEqualToConstant:34],
    ]];

    [self updateLanguageButtonsUI];
    return self.translateCard;
}

- (UIView *)buildModesRow {
    UIControl *simCard = [self buildCompactModeCardWithTitle:@"同声传译"
                                                  symbolName:@"waveform.badge.mic"
                                                 accentColor:[UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
                                                      action:@selector(openSimultaneous)];

    UIControl *dialogCard = [self buildCompactModeCardWithTitle:@"对话翻译"
                                                     symbolName:@"text.bubble"
                                                    accentColor:[UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0]
                                                         action:@selector(openFaceToFace)];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[simCard, dialogCard]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 12;
    row.distribution = UIStackViewDistributionFillEqually;

    // Row 2: "通话翻译" card (shown only when a Pro earphone exists, matching mini-app screenshot)
    UIControl *callCard = [self buildCompactModeCardWithTitle:@"通话翻译"
                                                   symbolName:@"phone.badge.waveform"
                                                  accentColor:[UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
                                                       action:@selector(openCallTranslation)];
    UIView *placeholder = [[UIView alloc] init];
    placeholder.userInteractionEnabled = NO;

    self.callTranslateRow = [[UIStackView alloc] initWithArrangedSubviews:@[callCard, placeholder]];
    self.callTranslateRow.axis = UILayoutConstraintAxisHorizontal;
    self.callTranslateRow.spacing = 12;
    self.callTranslateRow.distribution = UIStackViewDistributionFillEqually;
    self.callTranslateRow.hidden = YES;

    UIStackView *grid = [[UIStackView alloc] initWithArrangedSubviews:@[row, self.callTranslateRow]];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 12;
    return grid;
}

- (UIControl *)buildCompactModeCardWithTitle:(NSString *)title
                                  symbolName:(NSString *)symbolName
                                 accentColor:(UIColor *)accentColor
                                      action:(SEL)action {
    UIControl *card = [[UIControl alloc] init];
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 18;
    card.layer.shadowColor = UIColor.blackColor.CGColor;
    card.layer.shadowOpacity = 0.025;
    card.layer.shadowOffset = CGSizeMake(0, 3);
    card.layer.shadowRadius = 10;
    [card addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbolName withConfiguration:symCfg]];
    icon.tintColor = accentColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.userInteractionEnabled = NO;
    icon.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *label = [[UILabel alloc] init];
    label.text = title;
    label.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    label.textColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
    label.userInteractionEnabled = NO;
    label.translatesAutoresizingMaskIntoConstraints = NO;

    [card addSubview:icon];
    [card addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [card.heightAnchor constraintEqualToConstant:72],
        [icon.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:22],
        [icon.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:26],
        [icon.heightAnchor constraintEqualToConstant:26],
        [label.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:12],
        [label.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:card.trailingAnchor constant:-14],
    ]];
    return card;
}

- (UIView *)buildHistorySection {
    UIStackView *section = [[UIStackView alloc] init];
    section.axis = UILayoutConstraintAxisVertical;
    section.spacing = 14;

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = @"历史记录";
    titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    titleLabel.textColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];

    UIButton *allBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [allBtn setTitle:@"全部" forState:UIControlStateNormal];
    allBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    [allBtn setTitleColor:[UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0] forState:UIControlStateNormal];
    allBtn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
    [allBtn setImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chevCfg] forState:UIControlStateNormal];
    allBtn.tintColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    allBtn.imageEdgeInsets = UIEdgeInsetsMake(0, 4, 0, -2);
    [allBtn addTarget:self action:@selector(openHistory) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, [UIView new], allBtn]];
    header.axis = UILayoutConstraintAxisHorizontal;
    header.alignment = UIStackViewAlignmentCenter;
    [section addArrangedSubview:header];

    self.historyListStack = [[UIStackView alloc] init];
    self.historyListStack.axis = UILayoutConstraintAxisVertical;
    self.historyListStack.spacing = 10;
    [section addArrangedSubview:self.historyListStack];

    [self renderHistoryPreview];
    return section;
}

#pragma mark - Data Loading

- (void)handleRefresh:(UIRefreshControl *)sender {
    [self loadDevices];
    [self loadRecentHistory];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [sender endRefreshing];
    });
}

- (void)loadLanguages {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchTranslationLanguagesWithCompletion:^(NSArray<AITranslateLanguageOption *> *languages) {
        weakSelf.languages = languages;
        [weakSelf updateLanguageButtonsUI];
    }];
}

- (void)updateLanguageButtonsUI {
    AITranslateService *svc = [AITranslateService sharedInstance];
    NSString *srcName = [svc languageNameForCode:svc.textSourceLang];
    NSString *dstName = [svc languageNameForCode:svc.textTargetLang];
    if ([srcName isEqualToString:@"中文"]) { srcName = @"中文（简体）"; }
    if ([dstName isEqualToString:@"中文"]) { dstName = @"中文（简体）"; }
    [self.sourceLangButton setTitle:srcName forState:UIControlStateNormal];
    [self.targetLangButton setTitle:dstName forState:UIControlStateNormal];
}

- (void)loadDevices {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchDevicesWithCompletion:^(NSArray<ThingSmartDeviceModel *> *devices) {
        weakSelf.devices = devices;
        if (!weakSelf.selectedDevice) {
            for (ThingSmartDeviceModel *d in devices) {
                if (d.isOnline) {
                    weakSelf.selectedDevice = d;
                    break;
                }
            }
        } else {
            BOOL stillPresent = NO;
            for (ThingSmartDeviceModel *d in devices) {
                if ([d.devId isEqualToString:weakSelf.selectedDevice.devId]) {
                    weakSelf.selectedDevice = d;
                    stillPresent = YES;
                    break;
                }
            }
            if (!stillPresent) { weakSelf.selectedDevice = nil; }
        }
        [weakSelf updateDeviceBadge];
    }];
}

- (BOOL)hasProEarphone {
    DeviceService *svc = [DeviceService sharedInstance];
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([[svc productTypeForDevice:d] isEqualToString:@"pro_version"]) {
            return YES;
        }
    }
    return NO;
}

- (void)updateDeviceBadge {
    [self.deviceAvatarView updateForDevice:self.selectedDevice];
    self.callTranslateRow.hidden = ![self hasProEarphone];
    DeviceService *svc = [DeviceService sharedInstance];
    if (self.selectedDevice) {
        BOOL online = [svc isDeviceCurrentlyOnline:self.selectedDevice];
        NSString *name = self.selectedDevice.name.length > 0 ? self.selectedDevice.name : @"耳机";
        self.deviceNameLabel.text = online ? name : [NSString stringWithFormat:@"%@ · 点击回连", name];
        self.deviceNameLabel.hidden = NO;
    } else {
        BOOL hasEarphone = NO;
        for (ThingSmartDeviceModel *d in self.devices) {
            if ([svc isEarphoneDevice:d]) {
                hasEarphone = YES;
                break;
            }
        }
        self.deviceNameLabel.text = hasEarphone ? @"回连耳机" : @"";
        self.deviceNameLabel.hidden = !hasEarphone;
    }
}

- (void)loadRecentHistory {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchHistoryWithRecordType:0
                                                         lastFileId:0
                                                           pageSize:5
                                                            success:^(NSArray<ThingAudioRecordTranslateFile *> *list) {
        weakSelf.recentHistory = list;
        [weakSelf renderHistoryPreview];
    } failure:^(NSError *error) {
        (void)error;
        [weakSelf renderHistoryPreview];
    }];
}

- (void)renderHistoryPreview {
    for (UIView *sub in self.historyListStack.arrangedSubviews) {
        [self.historyListStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    if (self.recentHistory.count == 0) {
        UIView *emptyWrap = [[UIView alloc] init];
        AITranslateEmptyFolderView *folder = [[AITranslateEmptyFolderView alloc] init];
        folder.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *emptyLabel = [[UILabel alloc] init];
        emptyLabel.text = @"暂无数据";
        emptyLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        emptyLabel.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
        emptyLabel.textAlignment = NSTextAlignmentCenter;
        emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;

        [emptyWrap addSubview:folder];
        [emptyWrap addSubview:emptyLabel];
        [NSLayoutConstraint activateConstraints:@[
            [folder.topAnchor constraintEqualToAnchor:emptyWrap.topAnchor constant:22],
            [folder.centerXAnchor constraintEqualToAnchor:emptyWrap.centerXAnchor],
            [folder.widthAnchor constraintEqualToConstant:112],
            [folder.heightAnchor constraintEqualToConstant:92],
            [emptyLabel.topAnchor constraintEqualToAnchor:folder.bottomAnchor constant:10],
            [emptyLabel.centerXAnchor constraintEqualToAnchor:emptyWrap.centerXAnchor],
            [emptyLabel.bottomAnchor constraintEqualToAnchor:emptyWrap.bottomAnchor constant:-24],
        ]];
        [self.historyListStack addArrangedSubview:emptyWrap];
        return;
    }

    for (NSUInteger i = 0; i < self.recentHistory.count; i++) {
        ThingAudioRecordTranslateFile *file = self.recentHistory[i];
        UIControl *card = [self buildHistoryPreviewCard:file index:i];
        [self.historyListStack addArrangedSubview:card];
    }
}

- (UIControl *)buildHistoryPreviewCard:(ThingAudioRecordTranslateFile *)file index:(NSUInteger)index {
    UIControl *card = [[UIControl alloc] init];
    card.tag = (NSInteger)index;
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 16;
    card.layer.shadowColor = UIColor.blackColor.CGColor;
    card.layer.shadowOpacity = 0.025;
    card.layer.shadowOffset = CGSizeMake(0, 2);
    card.layer.shadowRadius = 8;
    [card addTarget:self action:@selector(historyPreviewCardTapped:) forControlEvents:UIControlEventTouchUpInside];

    UIColor *tint = [AITranslateStyle recordTypeTintColor:file.recordType];
    UIView *iconWrap = [[UIView alloc] init];
    iconWrap.backgroundColor = [tint colorWithAlphaComponent:0.10];
    iconWrap.layer.cornerRadius = 11;
    iconWrap.translatesAutoresizingMaskIntoConstraints = NO;
    iconWrap.userInteractionEnabled = NO;

    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:[AITranslateStyle recordTypeSymbolName:file.recordType] withConfiguration:symCfg]];
    icon.tintColor = tint;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [iconWrap addSubview:icon];

    NSString *title = file.originalText.length > 0 ? file.originalText : (file.name.length > 0 ? file.name : [AITranslateStyle recordTypeDisplayName:file.recordType]);
    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    titleLabel.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    titleLabel.userInteractionEnabled = NO;

    NSString *subText = file.targetText.length > 0 ? file.targetText : [AITranslateStyle recordTypeDisplayName:file.recordType];
    UILabel *subLabel = [[UILabel alloc] init];
    subLabel.text = subText;
    subLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    subLabel.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
    subLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    subLabel.userInteractionEnabled = NO;

    NSString *meta = [NSString stringWithFormat:@"%@ · %@ → %@",
                      [AITranslateStyle formatTimestampSeconds:file.recordTime],
                      [[AITranslateService sharedInstance] languageNameForCode:file.originalLanguage],
                      [[AITranslateService sharedInstance] languageNameForCode:file.targetLanguage]];
    UILabel *metaLabel = [[UILabel alloc] init];
    metaLabel.text = meta;
    metaLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    metaLabel.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    metaLabel.userInteractionEnabled = NO;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLabel, subLabel, metaLabel]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 3;
    textStack.userInteractionEnabled = NO;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconWrap, textStack]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.userInteractionEnabled = NO;
    [card addSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [iconWrap.widthAnchor constraintEqualToConstant:36],
        [iconWrap.heightAnchor constraintEqualToConstant:36],
        [icon.centerXAnchor constraintEqualToAnchor:iconWrap.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:iconWrap.centerYAnchor],
        [row.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [row.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
    ]];
    return card;
}

#pragma mark - Language & Text Translation Actions

- (void)sourceLangTapped {
    [self presentLanguagePickerForTarget:NO];
}

- (void)targetLangTapped {
    [self presentLanguagePickerForTarget:YES];
}

- (void)swapLangTapped {
    [AITranslateStyle triggerLightHaptic];
    AITranslateService *svc = [AITranslateService sharedInstance];
    NSString *tmp = svc.textSourceLang;
    svc.textSourceLang = svc.textTargetLang;
    svc.textTargetLang = tmp;
    [self updateLanguageButtonsUI];
}

- (void)quickActionTapped {
    if (self.currentTTSPath.length > 0 && [[NSFileManager defaultManager] isReadableFileAtPath:self.currentTTSPath]) {
        [self ttsPlayTapped];
    } else if (self.inputTextView.text.length > 0) {
        [self translateTapped];
    } else {
        [self openSimultaneous];
    }
}

- (void)dismissKeyboard {
    [self.view endEditing:YES];
}

- (void)textViewDidChange:(UITextView *)textView {
    NSString *text = textView.text ?: @"";
    if ((NSInteger)text.length > kMaxTextTranslateLength) {
        textView.text = [text substringToIndex:kMaxTextTranslateLength];
        [AITranslateStyle showToastInView:self.view message:@"最多支持输入 1500 个字符"];
    }
    NSUInteger len = textView.text.length;
    self.placeholderLabel.hidden = (len > 0);
    self.inputActionRow.hidden = (len == 0);
    self.charCountLabel.text = [NSString stringWithFormat:@"%lu/%ld", (unsigned long)len, (long)kMaxTextTranslateLength];
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if ([text isEqualToString:@"\n"]) {
        [textView resignFirstResponder];
        if (textView.text.length > 0) {
            [self translateTapped];
        }
        return NO;
    }
    return YES;
}

- (void)clearInputTapped {
    [AITranslateStyle triggerLightHaptic];
    [self stopTTSPlayback];
    self.inputTextView.text = @"";
    self.placeholderLabel.hidden = NO;
    self.inputActionRow.hidden = YES;
    self.charCountLabel.text = @"0/1500";
    self.resultContainer.hidden = YES;
    self.resultTextLabel.text = @"";
    self.currentTaskId = nil;
    self.currentTTSPath = nil;
    self.ttsPlayButton.enabled = NO;
    self.ttsStatusLabel.text = @"";
}

- (void)translateTapped {
    if (self.translating) { return; }
    NSString *text = [self.inputTextView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0) {
        [AITranslateStyle showToastInView:self.view message:@"请输入待翻译文本"];
        return;
    }
    [self.view endEditing:YES];
    [self stopTTSPlayback];
    [AITranslateStyle triggerLightHaptic];

    self.translating = YES;
    self.resultContainer.hidden = NO;
    self.resultTextLabel.text = @"";
    self.currentTTSPath = nil;
    self.currentTaskId = nil;
    self.ttsPlayButton.enabled = NO;
    self.ttsStatusLabel.text = @"";
    self.translateButton.enabled = NO;
    [self.loadingSpinner startAnimating];

    AITranslateService *svc = [AITranslateService sharedInstance];
    __weak typeof(self) weakSelf = self;
    [svc startTextTranslate:text from:svc.textSourceLang to:svc.textTargetLang success:^(ThingTextTranslateResultParams *result) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.translating = NO;
        self.translateButton.enabled = YES;
        [self.loadingSpinner stopAnimating];
        if (result.errorCode != 0 && result.translation.length == 0) {
            self.resultTextLabel.text = [NSString stringWithFormat:@"翻译失败 (错误码 %ld)", (long)result.errorCode];
            self.resultTextLabel.textColor = [AITranslateStyle dangerColor];
            return;
        }
        self.currentTaskId = result.taskId;
        self.resultTextLabel.text = result.translation.length > 0 ? result.translation : @"未获取到译文";
        self.resultTextLabel.textColor = [UIColor colorWithRed:0x0B/255.0 green:0x0F/255.0 blue:0x19/255.0 alpha:1.0];
        self.ttsStatusLabel.text = self.currentTTSPath.length > 0 ? @"语音已就绪" : @"语音生成中…";
        [self loadRecentHistory];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.translating = NO;
        self.translateButton.enabled = YES;
        [self.loadingSpinner stopAnimating];
        self.resultTextLabel.text = error.localizedDescription ?: @"翻译请求失败，请重试";
        self.resultTextLabel.textColor = [AITranslateStyle dangerColor];
    }];
}

- (void)translateTTSDidComplete:(AITranslateTTSReadyEvent *)event {
    if (self.currentTaskId.length > 0 && event.taskId.length > 0 && ![event.taskId isEqualToString:self.currentTaskId]) {
        return;
    }
    if (event.ttsPath.length > 0) {
        self.currentTTSPath = event.ttsPath;
        self.ttsPlayButton.enabled = YES;
        self.ttsStatusLabel.text = @"语音已就绪";
    } else if (event.error) {
        self.ttsStatusLabel.text = @"语音生成失败";
    }
}

- (void)ttsPlayTapped {
    if (self.audioPlayer.isPlaying) {
        [self stopTTSPlayback];
        return;
    }
    if (self.currentTTSPath.length == 0 || ![[NSFileManager defaultManager] isReadableFileAtPath:self.currentTTSPath]) {
        [AITranslateStyle showToastInView:self.view message:@"语音文件尚未就绪"];
        return;
    }
    NSError *err = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:self.currentTTSPath] error:&err];
    if (!player) {
        [AITranslateStyle showToastInView:self.view message:err.localizedDescription ?: @"音频加载失败"];
        return;
    }
    player.delegate = self;
    self.audioPlayer = player;
    if ([player play]) {
        UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
        [self.ttsPlayButton setImage:[UIImage systemImageNamed:@"stop.fill" withConfiguration:symCfg] forState:UIControlStateNormal];
        self.ttsStatusLabel.text = @"播放中…";
    }
}

- (void)stopTTSPlayback {
    [self.audioPlayer stop];
    self.audioPlayer = nil;
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    [self.ttsPlayButton setImage:[UIImage systemImageNamed:@"speaker.wave.2.fill" withConfiguration:symCfg] forState:UIControlStateNormal];
    if (self.currentTTSPath.length > 0) {
        self.ttsStatusLabel.text = @"语音已就绪";
    }
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)flag;
    if (player == self.audioPlayer) {
        [self stopTTSPlayback];
    }
}

- (void)copyResultTapped {
    NSString *text = self.resultTextLabel.text;
    if (text.length == 0) { return; }
    [UIPasteboard generalPasteboard].string = text;
    [AITranslateStyle triggerLightHaptic];
    [AITranslateStyle showToastInView:self.view message:@"已复制译文"];
}

#pragma mark - Navigation & Pickers

- (void)openBenefits {
    [AITranslateStyle triggerLightHaptic];
    MineBenefitsViewController *vc = [[MineBenefitsViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)presentLanguagePickerForTarget:(BOOL)isTarget {
    AITranslateService *svc = [AITranslateService sharedInstance];
    NSString *current = isTarget ? svc.textTargetLang : svc.textSourceLang;
    NSString *title = isTarget ? @"选择目标语言" : @"选择源语言";
    __weak typeof(self) weakSelf = self;
    [AITranslateLanguagePickerViewController presentFrom:self
                                                   title:title
                                               languages:self.languages
                                            selectedCode:current
                                              completion:^(AITranslateLanguageOption *selected) {
        if (isTarget) {
            svc.textTargetLang = selected.code;
        } else {
            svc.textSourceLang = selected.code;
        }
        [weakSelf updateLanguageButtonsUI];
    }];
}

- (void)deviceBadgeTapped {
    __weak typeof(self) weakSelf = self;
    DeviceService *svc = [DeviceService sharedInstance];
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    [items addObject:[AINativeSelectionItem itemWithTitle:@"手机模式"
                                                 subtitle:@"使用手机麦克风翻译"
                                                 iconName:@"iphone"
                                                 selected:(self.selectedDevice == nil)
                                                  handler:^{
        weakSelf.selectedDevice = nil;
        [weakSelf updateDeviceBadge];
    }]];
    for (ThingSmartDeviceModel *d in self.devices) {
        BOOL sel = [d.devId isEqualToString:self.selectedDevice.devId];
        BOOL online = [svc isDeviceCurrentlyOnline:d];
        NSString *typeName = [svc displayTypeNameForDevice:d];
        [items addObject:[AINativeSelectionItem itemWithTitle:(d.name.length > 0 ? d.name : @"未命名设备")
                                                    subtitle:(online ? [NSString stringWithFormat:@"%@ · 在线", typeName] : [NSString stringWithFormat:@"%@ · 离线（点击主动回连）", typeName])
                                                    iconName:@"headphones"
                                                    selected:sel
                                                     handler:^{
            weakSelf.selectedDevice = d;
            [weakSelf updateDeviceBadge];
            if (!online) {
                [AITranslateStyle showToastInView:weakSelf.view message:[NSString stringWithFormat:@"正在回连 %@...", d.name ?: @"耳机"]];
                [svc reconnectDevice:d success:^{
                    [AITranslateStyle showToastInView:weakSelf.view message:[NSString stringWithFormat:@"%@ 已回连", d.name ?: @"耳机"]];
                    [weakSelf loadDevices];
                } failure:^(NSError *error) {
                    [AITranslateStyle showToastInView:weakSelf.view message:error.localizedDescription ?: @"回连失败"];
                }];
            }
        }]];
    }
    NSArray<AINativeSelectionItem *> *reconnectItems = @[
        [AINativeSelectionItem itemWithTitle:@"扫描并回连附近耳机"
                                    subtitle:@"自动搜索已绑定且处于开机/开盖状态的设备"
                                    iconName:@"dot.radiowaves.left.and.right"
                                    selected:NO
                                     handler:^{
            [AITranslateStyle showToastInView:weakSelf.view message:@"正在扫描附近耳机..."];
            [svc scanAndReconnectActiveDevicesWithTimeout:12.0 onDeviceFound:^(NSString *devId) {
                (void)devId;
                [weakSelf loadDevices];
            } completion:^(NSUInteger foundCount) {
                [weakSelf loadDevices];
                [AITranslateStyle showToastInView:weakSelf.view message:(foundCount > 0 ? [NSString stringWithFormat:@"已尝试回连 %lu 台设备", (unsigned long)foundCount] : @"未发现可回连的耳机")];
            }];
        }],
        [AINativeSelectionItem itemWithTitle:@"刷新设备状态"
                                    subtitle:@"从云端重新拉取设备在线状态"
                                    iconName:@"arrow.clockwise"
                                    selected:NO
                                     handler:^{
            [svc refreshDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
                weakSelf.devices = deviceList ?: @[];
                [weakSelf updateDeviceBadge];
                [AITranslateStyle showToastInView:weakSelf.view message:[NSString stringWithFormat:@"已刷新（%lu 台设备）", (unsigned long)weakSelf.devices.count]];
            } failure:^(NSError *error) {
                [AITranslateStyle showToastInView:weakSelf.view message:error.localizedDescription ?: @"刷新失败"];
            }];
        }],
    ];
    AINativeSelectionItem *callItem = [AINativeSelectionItem itemWithTitle:@"通话翻译"
                                                                  subtitle:@"使用蓝牙耳机进行通话实时传译"
                                                                  iconName:@"phone.badge.waveform"
                                                                  selected:NO
                                                                   handler:^{
        [weakSelf openCallTranslation];
    }];

    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"选择与回连设备"
                                                  subtitle:@"可切换音源、主动回连离线耳机或刷新状态"
                                                  sections:@[
        [AINativeSelectionSection sectionWithTitle:@"音源设备" items:items],
        [AINativeSelectionSection sectionWithTitle:@"蓝牙回连与同步" items:reconnectItems],
        [AINativeSelectionSection sectionWithTitle:@"更多模式" items:@[callItem]],
    ]];
}

- (void)openFaceToFace {
    [AITranslateStyle triggerLightHaptic];
    AITranslateFaceToFaceViewController *vc = [[AITranslateFaceToFaceViewController alloc] init];
    vc.preferredDevice = self.selectedDevice;
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openSimultaneous {
    [AITranslateStyle triggerLightHaptic];
    AITranslateSimultaneousViewController *vc = [[AITranslateSimultaneousViewController alloc] init];
    vc.preferredDevice = self.selectedDevice;
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openCallTranslation {
    [AITranslateStyle triggerLightHaptic];
    AITranslateCallViewController *vc = [[AITranslateCallViewController alloc] init];
    vc.preferredDevice = self.selectedDevice;
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openHistory {
    [AITranslateStyle triggerLightHaptic];
    AITranslateHistoryViewController *vc = [[AITranslateHistoryViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)historyPreviewCardTapped:(UIControl *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)self.recentHistory.count) { return; }
    ThingAudioRecordTranslateFile *file = self.recentHistory[idx];
    AITranslateHistoryDetailViewController *vc = [[AITranslateHistoryDetailViewController alloc] init];
    vc.translateFile = file;
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

@end

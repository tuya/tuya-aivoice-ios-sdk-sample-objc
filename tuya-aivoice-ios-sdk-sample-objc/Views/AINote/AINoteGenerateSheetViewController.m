//
//  AINoteGenerateSheetViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteGenerateSheetViewController.h"
#import "AINoteTheme.h"
#import "AINativeSelectionPopup.h"
#import <TUniAudioDetectManager/ThingAudioConfigurationManager.h>
#import <objc/runtime.h>

@implementation AINoteGenerateOptions
@end

#pragma mark - Gradient Border Helper

@interface AINoteSelectableCard : UIControl
@property (nonatomic, strong) CAGradientLayer *borderGradient;
@property (nonatomic, strong) CAShapeLayer *borderMask;
@property (nonatomic, strong) UIView *innerBg;
@property (nonatomic, assign) BOOL cardSelected;
@property (nonatomic, assign) CGFloat cardCornerRadius;
@end

@implementation AINoteSelectableCard

- (instancetype)initWithCornerRadius:(CGFloat)radius {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _cardCornerRadius = radius;
        self.backgroundColor = UIColor.clearColor;
        self.layer.cornerRadius = radius;

        _borderGradient = [CAGradientLayer layer];
        _borderGradient.colors = @[
            (__bridge id)[UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0].CGColor,
            (__bridge id)[UIColor colorWithRed:0x9B/255.0 green:0x51/255.0 blue:0xE0/255.0 alpha:1.0].CGColor,
        ];
        _borderGradient.startPoint = CGPointMake(0, 0.5);
        _borderGradient.endPoint = CGPointMake(1, 0.5);
        _borderGradient.hidden = YES;

        _borderMask = [CAShapeLayer layer];
        _borderMask.fillColor = UIColor.clearColor.CGColor;
        _borderMask.strokeColor = UIColor.blackColor.CGColor;
        _borderMask.lineWidth = 1.8;
        _borderGradient.mask = _borderMask;

        _innerBg = [[UIView alloc] init];
        _innerBg.backgroundColor = UIColor.whiteColor;
        _innerBg.layer.cornerRadius = radius;
        _innerBg.userInteractionEnabled = NO;
        _innerBg.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_innerBg];

        [self.layer addSublayer:_borderGradient];

        [NSLayoutConstraint activateConstraints:@[
            [_innerBg.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_innerBg.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_innerBg.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_innerBg.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        ]];
    }
    return self;
}

- (void)setCardSelected:(BOOL)cardSelected {
    _cardSelected = cardSelected;
    self.borderGradient.hidden = !cardSelected;
    if (cardSelected) {
        self.layer.shadowColor = [UIColor colorWithRed:0x6D/255.0 green:0x5E/255.0 blue:0xF8/255.0 alpha:1.0].CGColor;
        self.layer.shadowOpacity = 0.14;
        self.layer.shadowOffset = CGSizeMake(0, 4);
        self.layer.shadowRadius = 10;
    } else {
        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowOpacity = 0.03;
        self.layer.shadowOffset = CGSizeMake(0, 2);
        self.layer.shadowRadius = 6;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.borderGradient.frame = self.bounds;
    CGRect inset = CGRectInset(self.bounds, 0.9, 0.9);
    self.borderMask.path = [UIBezierPath bezierPathWithRoundedRect:inset cornerRadius:self.cardCornerRadius].CGPath;
}

@end

#pragma mark - Fallback Default Templates

static NSArray<ThingAudioSummaryTemplateCategory *> *AINoteBuildFallbackCategories(void) {
    ThingAudioSummaryTemplateInfo *tAuto = [ThingAudioSummaryTemplateInfo new];
    tAuto.templateCode = @"";
    tAuto.templateName = @"AI 智能匹配";
    tAuto.templateDesc = @"AI根据内容自动选择";
    tAuto.icon = @"sparkles";

    ThingAudioSummaryTemplateInfo *tDiscuss = [ThingAudioSummaryTemplateInfo new];
    tDiscuss.templateCode = @"discussion";
    tDiscuss.templateName = @"讨论";
    tDiscuss.templateDesc = @"汇总多方观点";
    tDiscuss.icon = @"bubble.left.and.bubble.right";

    ThingAudioSummaryTemplateInfo *tClass = [ThingAudioSummaryTemplateInfo new];
    tClass.templateCode = @"class_note";
    tClass.templateName = @"课堂笔记";
    tClass.templateDesc = @"梳理课程知识点";
    tClass.icon = @"book";

    ThingAudioSummaryTemplateInfo *tSpeech = [ThingAudioSummaryTemplateInfo new];
    tSpeech.templateCode = @"speech";
    tSpeech.templateName = @"演讲";
    tSpeech.templateDesc = @"提炼核心观点";
    tSpeech.icon = @"person.wave.2";

    ThingAudioSummaryTemplateInfo *tChapter = [ThingAudioSummaryTemplateInfo new];
    tChapter.templateCode = @"chapters";
    tChapter.templateName = @"分章节概览";
    tChapter.templateDesc = @"按章节梳理内容摘要";
    tChapter.icon = @"text.book.closed";

    ThingAudioSummaryTemplateInfo *tGeneral = [ThingAudioSummaryTemplateInfo new];
    tGeneral.templateCode = @"general";
    tGeneral.templateName = @"通用总结";
    tGeneral.templateDesc = @"自动生成最佳总结";
    tGeneral.icon = @"doc.text.magnifyingglass";

    ThingAudioSummaryTemplateInfo *tMeeting = [ThingAudioSummaryTemplateInfo new];
    tMeeting.templateCode = @"meeting";
    tMeeting.templateName = @"会议";
    tMeeting.templateDesc = @"提取纪要与待办";
    tMeeting.icon = @"person.3";

    ThingAudioSummaryTemplateInfo *tReport = [ThingAudioSummaryTemplateInfo new];
    tReport.templateCode = @"report";
    tReport.templateName = @"报告";
    tReport.templateDesc = @"总结进度与成果";
    tReport.icon = @"doc.text";

    ThingAudioSummaryTemplateCategory *rec = [ThingAudioSummaryTemplateCategory new];
    rec.nodeName = @"模板推荐";
    rec.nodeCode = @"recommend";
    rec.templates = @[tAuto, tDiscuss, tClass, tSpeech];

    ThingAudioSummaryTemplateCategory *common = [ThingAudioSummaryTemplateCategory new];
    common.nodeName = @"通用";
    common.nodeCode = @"common";
    common.templates = @[tChapter, tGeneral, tMeeting, tDiscuss];

    ThingAudioSummaryTemplateCategory *interview = [ThingAudioSummaryTemplateCategory new];
    interview.nodeName = @"内容与访谈";
    interview.nodeCode = @"content";
    interview.templates = @[tReport, tSpeech];

    return @[rec, common, interview];
}

static NSString *AINoteSymbolForTemplate(ThingAudioSummaryTemplateInfo *tpl) {
    NSString *name = tpl.templateName ?: @"";
    if ([name containsString:@"智能匹配"]) { return @"sparkles"; }
    if ([name containsString:@"讨论"]) { return @"bubble.left.and.bubble.right"; }
    if ([name containsString:@"课堂"] || [name containsString:@"章节"]) { return @"book"; }
    if ([name containsString:@"演讲"]) { return @"person.wave.2"; }
    if ([name containsString:@"会议"]) { return @"person.3"; }
    if ([name containsString:@"报告"]) { return @"doc.text"; }
    return @"doc.text.magnifyingglass";
}

#pragma mark - Step 3: More Templates VC ("更多模板")

@interface AINoteMoreTemplatesViewController : UIViewController
@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateCategory *> *categories;
@property (nonatomic, copy, nullable) NSString *selectedTemplateCode;
@property (nonatomic, copy, nullable) void (^onPickTemplate)(ThingAudioSummaryTemplateInfo *tpl);
@property (nonatomic, assign) NSInteger activeTabIndex; // 0: 模板推荐, 1: 我的模板
@property (nonatomic, strong) UIButton *recommendTabBtn;
@property (nonatomic, strong) UIButton *myTabBtn;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong, nullable) ThingAudioSummaryTemplateInfo *pendingSelection;
@end

@implementation AINoteMoreTemplatesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    [self setupUI];
    [self rebuildGrid];
}

- (void)setupUI {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    UIView *header = [[UIView alloc] init];
    header.backgroundColor = UIColor.whiteColor;
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = ink;
    [backBtn addTarget:self action:@selector(handleBack) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = @"更多模板";
    titleLbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    titleLbl.textColor = ink;
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;

    [header addSubview:backBtn];
    [header addSubview:titleLbl];

    UIView *tabRow = [[UIView alloc] init];
    tabRow.backgroundColor = UIColor.whiteColor;
    tabRow.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tabRow];

    self.recommendTabBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.recommendTabBtn setTitle:@"模板推荐" forState:UIControlStateNormal];
    self.recommendTabBtn.tag = 0;
    [self.recommendTabBtn addTarget:self action:@selector(handleSwitchTab:) forControlEvents:UIControlEventTouchUpInside];
    self.recommendTabBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.myTabBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.myTabBtn setTitle:@"我的模板" forState:UIControlStateNormal];
    self.myTabBtn.tag = 1;
    [self.myTabBtn addTarget:self action:@selector(handleSwitchTab:) forControlEvents:UIControlEventTouchUpInside];
    self.myTabBtn.translatesAutoresizingMaskIntoConstraints = NO;

    [tabRow addSubview:self.recommendTabBtn];
    [tabRow addSubview:self.myTabBtn];

    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 18;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    UIView *footer = [[UIView alloc] init];
    footer.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:0.96];
    footer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:footer];

    UIButton *useBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    useBtn.backgroundColor = brandBlue;
    useBtn.layer.cornerRadius = 25;
    [useBtn setTitle:@"使用此模板" forState:UIControlStateNormal];
    [useBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    useBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [useBtn addTarget:self action:@selector(handleUseTemplate) forControlEvents:UIControlEventTouchUpInside];
    useBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [footer addSubview:useBtn];

    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [header.heightAnchor constraintEqualToConstant:54],

        [backBtn.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:10],
        [backBtn.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:40],
        [backBtn.heightAnchor constraintEqualToConstant:40],

        [titleLbl.centerXAnchor constraintEqualToAnchor:header.centerXAnchor],
        [titleLbl.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],

        [tabRow.topAnchor constraintEqualToAnchor:header.bottomAnchor],
        [tabRow.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tabRow.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [tabRow.heightAnchor constraintEqualToConstant:42],

        [self.recommendTabBtn.leadingAnchor constraintEqualToAnchor:tabRow.leadingAnchor constant:16],
        [self.recommendTabBtn.centerYAnchor constraintEqualToAnchor:tabRow.centerYAnchor],
        [self.myTabBtn.leadingAnchor constraintEqualToAnchor:self.recommendTabBtn.trailingAnchor constant:20],
        [self.myTabBtn.centerYAnchor constraintEqualToAnchor:tabRow.centerYAnchor],

        [footer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [footer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [footer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [useBtn.topAnchor constraintEqualToAnchor:footer.topAnchor constant:10],
        [useBtn.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:18],
        [useBtn.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-18],
        [useBtn.heightAnchor constraintEqualToConstant:50],
        [useBtn.bottomAnchor constraintEqualToAnchor:footer.safeAreaLayoutGuide.bottomAnchor constant:-12],

        [self.scrollView.topAnchor constraintEqualToAnchor:tabRow.bottomAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:footer.topAnchor],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.topAnchor constant:14],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.bottomAnchor constant:-20],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.trailingAnchor constant:-16],
        [self.contentStack.widthAnchor constraintEqualToAnchor:self.scrollView.widthAnchor constant:-32],
    ]];

    [self updateTabStyles];
}

- (void)updateTabStyles {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *muted = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    self.recommendTabBtn.titleLabel.font = [UIFont systemFontOfSize:17 weight:(self.activeTabIndex == 0 ? UIFontWeightSemibold : UIFontWeightRegular)];
    [self.recommendTabBtn setTitleColor:(self.activeTabIndex == 0 ? ink : muted) forState:UIControlStateNormal];
    self.myTabBtn.titleLabel.font = [UIFont systemFontOfSize:17 weight:(self.activeTabIndex == 1 ? UIFontWeightSemibold : UIFontWeightRegular)];
    [self.myTabBtn setTitleColor:(self.activeTabIndex == 1 ? ink : muted) forState:UIControlStateNormal];
}

- (void)handleSwitchTab:(UIButton *)sender {
    self.activeTabIndex = sender.tag;
    [self updateTabStyles];
    [self rebuildGrid];
}

- (void)rebuildGrid {
    for (UIView *v in [self.contentStack.arrangedSubviews copy]) {
        [self.contentStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    NSArray<ThingAudioSummaryTemplateCategory *> *cats = self.categories.count > 0 ? self.categories : AINoteBuildFallbackCategories();
    if (self.activeTabIndex == 1) {
        NSMutableArray<ThingAudioSummaryTemplateInfo *> *customs = [NSMutableArray array];
        for (ThingAudioSummaryTemplateCategory *c in cats) {
            for (ThingAudioSummaryTemplateInfo *t in c.templates) {
                if (t.customize) { [customs addObject:t]; }
            }
        }
        if (customs.count == 0) {
            UILabel *empty = [[UILabel alloc] init];
            empty.text = @"暂无自定义模板，可在「我的 → 自定义总结模板」中创建。";
            empty.font = [UIFont systemFontOfSize:14];
            empty.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
            empty.textAlignment = NSTextAlignmentCenter;
            empty.numberOfLines = 0;
            [empty.heightAnchor constraintEqualToConstant:120].active = YES;
            [self.contentStack addArrangedSubview:empty];
            return;
        }
        [self appendSectionWithTitle:@"我的模板" templates:customs];
        return;
    }

    for (ThingAudioSummaryTemplateCategory *cat in cats) {
        if (cat.templates.count == 0) { continue; }
        [self appendSectionWithTitle:(cat.nodeName ?: @"推荐") templates:cat.templates];
    }
}

- (void)appendSectionWithTitle:(NSString *)title templates:(NSArray<ThingAudioSummaryTemplateInfo *> *)templates {
    UILabel *headerLbl = [[UILabel alloc] init];
    headerLbl.text = title;
    headerLbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    headerLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    [self.contentStack addArrangedSubview:headerLbl];

    UIStackView *sectionStack = [[UIStackView alloc] init];
    sectionStack.axis = UILayoutConstraintAxisVertical;
    sectionStack.spacing = 12;

    for (NSUInteger i = 0; i < templates.count; i += 2) {
        UIStackView *row = [[UIStackView alloc] init];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 12;
        row.distribution = UIStackViewDistributionFillEqually;

        [row addArrangedSubview:[self makeTemplateCard:templates[i]]];
        if (i + 1 < templates.count) {
            [row addArrangedSubview:[self makeTemplateCard:templates[i + 1]]];
        } else {
            UIView *spacer = [[UIView alloc] init];
            [row addArrangedSubview:spacer];
        }
        [sectionStack addArrangedSubview:row];
    }
    [self.contentStack addArrangedSubview:sectionStack];
}

- (UIView *)makeTemplateCard:(ThingAudioSummaryTemplateInfo *)tpl {
    AINoteSelectableCard *card = [[AINoteSelectableCard alloc] initWithCornerRadius:14];
    BOOL isSelected = [tpl.templateCode ?: @"" isEqualToString:(self.selectedTemplateCode ?: @"")];
    card.cardSelected = isSelected;
    if (isSelected && !self.pendingSelection) {
        self.pendingSelection = tpl;
    }

    UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:AINoteSymbolForTemplate(tpl) withConfiguration:icfg]];
    icon.tintColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.userInteractionEnabled = NO;
    icon.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *nameLbl = [[UILabel alloc] init];
    nameLbl.text = tpl.templateName ?: @"模板";
    nameLbl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    nameLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    nameLbl.numberOfLines = 1;
    nameLbl.userInteractionEnabled = NO;
    nameLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *descLbl = [[UILabel alloc] init];
    descLbl.text = tpl.templateDesc.length > 0 ? tpl.templateDesc : @"智能总结要点与结构";
    descLbl.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    descLbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    descLbl.numberOfLines = 1;
    descLbl.userInteractionEnabled = NO;
    descLbl.translatesAutoresizingMaskIntoConstraints = NO;

    [card addSubview:icon];
    [card addSubview:nameLbl];
    [card addSubview:descLbl];

    [NSLayoutConstraint activateConstraints:@[
        [card.heightAnchor constraintEqualToConstant:94],
        [icon.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [icon.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [icon.widthAnchor constraintEqualToConstant:22],
        [icon.heightAnchor constraintEqualToConstant:22],

        [nameLbl.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:8],
        [nameLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [nameLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],

        [descLbl.topAnchor constraintEqualToAnchor:nameLbl.bottomAnchor constant:3],
        [descLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [descLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
    ]];

    objc_setAssociatedObject(card, "tpl", tpl, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [card addTarget:self action:@selector(handleCardTap:) forControlEvents:UIControlEventTouchUpInside];
    return card;
}

- (void)handleCardTap:(AINoteSelectableCard *)sender {
    ThingAudioSummaryTemplateInfo *tpl = objc_getAssociatedObject(sender, "tpl");
    if (!tpl) { return; }
    self.selectedTemplateCode = tpl.templateCode ?: @"";
    self.pendingSelection = tpl;
    [self rebuildGrid];
}

- (void)handleBack {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)handleUseTemplate {
    if (self.pendingSelection && self.onPickTemplate) {
        self.onPickTemplate(self.pendingSelection);
    }
    [self.navigationController popViewControllerAnimated:YES];
}

@end

#pragma mark - Step 2: Select Template VC ("选择模板")

@interface AINoteSelectTemplateViewController : UIViewController
@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateCategory *> *categories;
@property (nonatomic, copy) NSString *selectedTemplateCode;
@property (nonatomic, copy, nullable) NSString *selectedTemplateName;
@property (nonatomic, copy) NSString *selectedLanguage;
@property (nonatomic, strong) UISwitch *speakerSwitch;
@property (nonatomic, strong) UISwitch *imageTextSwitch;
@property (nonatomic, strong) UIButton *langButton;
@property (nonatomic, strong) UIStackView *templateStripStack;
@property (nonatomic, copy, nullable) void (^onConfirmGenerate)(AINoteGenerateOptions *options);
@end

@implementation AINoteSelectTemplateViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    if (!self.selectedLanguage) {
        self.selectedLanguage = @"自动";
    }
    if (!self.selectedTemplateCode) {
        self.selectedTemplateCode = @"";
    }
    [self setupUI];
    [self rebuildTemplateStrip];
}

- (void)setupUI {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    UIView *header = [[UIView alloc] init];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = ink;
    [backBtn addTarget:self action:@selector(handleBack) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = @"选择模板";
    titleLbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    titleLbl.textColor = ink;
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;

    [header addSubview:backBtn];
    [header addSubview:titleLbl];

    // Section title: "模板" + "更多 >"
    UILabel *tplTitle = [[UILabel alloc] init];
    tplTitle.text = @"模板";
    tplTitle.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    tplTitle.textColor = ink;
    tplTitle.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tplTitle];

    UIButton *moreBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [moreBtn setTitle:@"更多 ›" forState:UIControlStateNormal];
    [moreBtn setTitleColor:[UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0] forState:UIControlStateNormal];
    moreBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    [moreBtn addTarget:self action:@selector(handleOpenMoreTemplates) forControlEvents:UIControlEventTouchUpInside];
    moreBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:moreBtn];

    // Horizontal strip of templates
    UIScrollView *stripScroll = [[UIScrollView alloc] init];
    stripScroll.showsHorizontalScrollIndicator = NO;
    stripScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stripScroll];

    self.templateStripStack = [[UIStackView alloc] init];
    self.templateStripStack.axis = UILayoutConstraintAxisHorizontal;
    self.templateStripStack.spacing = 12;
    self.templateStripStack.translatesAutoresizingMaskIntoConstraints = NO;
    [stripScroll addSubview:self.templateStripStack];

    // Summary Language card
    UIView *langCard = [self makeWhiteCard];
    UILabel *langTitle = [[UILabel alloc] init];
    langTitle.text = @"总结语言";
    langTitle.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    langTitle.textColor = ink;
    langTitle.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *langHint = [[UILabel alloc] init];
    langHint.text = @"总结语言将根据设置的语言输出";
    langHint.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    langHint.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    langHint.translatesAutoresizingMaskIntoConstraints = NO;

    self.langButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.langButton setTitle:@"自动 ›" forState:UIControlStateNormal];
    [self.langButton setTitleColor:brandBlue forState:UIControlStateNormal];
    self.langButton.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    [self.langButton addTarget:self action:@selector(handlePickLanguage) forControlEvents:UIControlEventTouchUpInside];
    self.langButton.translatesAutoresizingMaskIntoConstraints = NO;

    [langCard addSubview:langTitle];
    [langCard addSubview:langHint];
    [langCard addSubview:self.langButton];
    [self.view addSubview:langCard];

    // Speaker diarization card
    UIView *speakerCard = [self makeWhiteCard];
    UILabel *spkTitle = [[UILabel alloc] init];
    spkTitle.text = @"区分说话人";
    spkTitle.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    spkTitle.textColor = ink;
    spkTitle.translatesAutoresizingMaskIntoConstraints = NO;
    self.speakerSwitch = [[UISwitch alloc] init];
    self.speakerSwitch.onTintColor = brandBlue;
    self.speakerSwitch.on = YES;
    self.speakerSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [speakerCard addSubview:spkTitle];
    [speakerCard addSubview:self.speakerSwitch];
    [self.view addSubview:speakerCard];

    // Image-text summary card
    UIView *imgCard = [self makeWhiteCard];
    UILabel *imgTitle = [[UILabel alloc] init];
    imgTitle.text = @"图文总结";
    imgTitle.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    imgTitle.textColor = ink;
    imgTitle.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *betaLbl = [[UILabel alloc] init];
    betaLbl.text = @" Beta ";
    betaLbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    betaLbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    betaLbl.layer.cornerRadius = 4;
    betaLbl.layer.borderWidth = 0.7;
    betaLbl.layer.borderColor = [UIColor colorWithRed:0xD1/255.0 green:0xD5/255.0 blue:0xDB/255.0 alpha:1.0].CGColor;
    betaLbl.translatesAutoresizingMaskIntoConstraints = NO;

    self.imageTextSwitch = [[UISwitch alloc] init];
    self.imageTextSwitch.onTintColor = brandBlue;
    self.imageTextSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [imgCard addSubview:imgTitle];
    [imgCard addSubview:betaLbl];
    [imgCard addSubview:self.imageTextSwitch];
    [self.view addSubview:imgCard];

    // Generate button
    UIButton *genBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    genBtn.backgroundColor = brandBlue;
    genBtn.layer.cornerRadius = 25;
    [genBtn setTitle:@"生成" forState:UIControlStateNormal];
    [genBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    genBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [genBtn addTarget:self action:@selector(handleGenerate) forControlEvents:UIControlEventTouchUpInside];
    genBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:genBtn];

    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [header.heightAnchor constraintEqualToConstant:52],

        [backBtn.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:10],
        [backBtn.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:40],
        [backBtn.heightAnchor constraintEqualToConstant:40],

        [titleLbl.centerXAnchor constraintEqualToAnchor:header.centerXAnchor],
        [titleLbl.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],

        [tplTitle.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:8],
        [tplTitle.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [moreBtn.centerYAnchor constraintEqualToAnchor:tplTitle.centerYAnchor],
        [moreBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [stripScroll.topAnchor constraintEqualToAnchor:tplTitle.bottomAnchor constant:10],
        [stripScroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [stripScroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stripScroll.heightAnchor constraintEqualToConstant:102],

        [self.templateStripStack.topAnchor constraintEqualToAnchor:stripScroll.topAnchor constant:2],
        [self.templateStripStack.bottomAnchor constraintEqualToAnchor:stripScroll.bottomAnchor constant:-4],
        [self.templateStripStack.leadingAnchor constraintEqualToAnchor:stripScroll.leadingAnchor constant:16],
        [self.templateStripStack.trailingAnchor constraintEqualToAnchor:stripScroll.trailingAnchor constant:-16],
        [self.templateStripStack.heightAnchor constraintEqualToConstant:94],

        [langCard.topAnchor constraintEqualToAnchor:stripScroll.bottomAnchor constant:14],
        [langCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [langCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [langTitle.topAnchor constraintEqualToAnchor:langCard.topAnchor constant:16],
        [langTitle.leadingAnchor constraintEqualToAnchor:langCard.leadingAnchor constant:16],
        [langHint.topAnchor constraintEqualToAnchor:langTitle.bottomAnchor constant:6],
        [langHint.leadingAnchor constraintEqualToAnchor:langTitle.leadingAnchor],
        [langHint.bottomAnchor constraintEqualToAnchor:langCard.bottomAnchor constant:-16],
        [self.langButton.centerYAnchor constraintEqualToAnchor:langTitle.centerYAnchor],
        [self.langButton.trailingAnchor constraintEqualToAnchor:langCard.trailingAnchor constant:-16],

        [speakerCard.topAnchor constraintEqualToAnchor:langCard.bottomAnchor constant:12],
        [speakerCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [speakerCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [speakerCard.heightAnchor constraintEqualToConstant:58],
        [spkTitle.leadingAnchor constraintEqualToAnchor:speakerCard.leadingAnchor constant:16],
        [spkTitle.centerYAnchor constraintEqualToAnchor:speakerCard.centerYAnchor],
        [self.speakerSwitch.trailingAnchor constraintEqualToAnchor:speakerCard.trailingAnchor constant:-16],
        [self.speakerSwitch.centerYAnchor constraintEqualToAnchor:speakerCard.centerYAnchor],

        [imgCard.topAnchor constraintEqualToAnchor:speakerCard.bottomAnchor constant:12],
        [imgCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [imgCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [imgCard.heightAnchor constraintEqualToConstant:58],
        [imgTitle.leadingAnchor constraintEqualToAnchor:imgCard.leadingAnchor constant:16],
        [imgTitle.centerYAnchor constraintEqualToAnchor:imgCard.centerYAnchor],
        [betaLbl.leadingAnchor constraintEqualToAnchor:imgTitle.trailingAnchor constant:8],
        [betaLbl.centerYAnchor constraintEqualToAnchor:imgTitle.centerYAnchor],
        [self.imageTextSwitch.trailingAnchor constraintEqualToAnchor:imgCard.trailingAnchor constant:-16],
        [self.imageTextSwitch.centerYAnchor constraintEqualToAnchor:imgCard.centerYAnchor],

        [genBtn.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [genBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [genBtn.heightAnchor constraintEqualToConstant:50],
        [genBtn.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-14],
    ]];
}

- (UIView *)makeWhiteCard {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = UIColor.whiteColor;
    v.layer.cornerRadius = 16;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    return v;
}

- (void)rebuildTemplateStrip {
    for (UIView *v in [self.templateStripStack.arrangedSubviews copy]) {
        [self.templateStripStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    NSArray<ThingAudioSummaryTemplateCategory *> *cats = self.categories.count > 0 ? self.categories : AINoteBuildFallbackCategories();
    NSMutableArray<ThingAudioSummaryTemplateInfo *> *flat = [NSMutableArray array];
    for (ThingAudioSummaryTemplateCategory *c in cats) {
        [flat addObjectsFromArray:c.templates];
        if (flat.count >= 6) { break; }
    }

    for (ThingAudioSummaryTemplateInfo *tpl in flat) {
        AINoteSelectableCard *card = [[AINoteSelectableCard alloc] initWithCornerRadius:14];
        card.cardSelected = [tpl.templateCode ?: @"" isEqualToString:(self.selectedTemplateCode ?: @"")];

        UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:AINoteSymbolForTemplate(tpl) withConfiguration:icfg]];
        icon.tintColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
        icon.userInteractionEnabled = NO;
        icon.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *nameLbl = [[UILabel alloc] init];
        nameLbl.text = tpl.templateName ?: @"模板";
        nameLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        nameLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
        nameLbl.userInteractionEnabled = NO;
        nameLbl.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *descLbl = [[UILabel alloc] init];
        descLbl.text = tpl.templateDesc.length > 0 ? tpl.templateDesc : @"自动总结要点";
        descLbl.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        descLbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
        descLbl.userInteractionEnabled = NO;
        descLbl.translatesAutoresizingMaskIntoConstraints = NO;

        [card addSubview:icon];
        [card addSubview:nameLbl];
        [card addSubview:descLbl];
        [NSLayoutConstraint activateConstraints:@[
            [card.widthAnchor constraintEqualToConstant:156],
            [icon.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
            [icon.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
            [nameLbl.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:8],
            [nameLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
            [nameLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-10],
            [descLbl.topAnchor constraintEqualToAnchor:nameLbl.bottomAnchor constant:3],
            [descLbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
            [descLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-10],
        ]];

        objc_setAssociatedObject(card, "tpl", tpl, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [card addTarget:self action:@selector(handleTemplateCardTap:) forControlEvents:UIControlEventTouchUpInside];
        [self.templateStripStack addArrangedSubview:card];
    }
}

- (void)handleTemplateCardTap:(AINoteSelectableCard *)sender {
    ThingAudioSummaryTemplateInfo *tpl = objc_getAssociatedObject(sender, "tpl");
    if (!tpl) { return; }
    self.selectedTemplateCode = tpl.templateCode ?: @"";
    self.selectedTemplateName = tpl.templateName;
    [self rebuildTemplateStrip];
}

- (void)handleOpenMoreTemplates {
    AINoteMoreTemplatesViewController *vc = [[AINoteMoreTemplatesViewController alloc] init];
    vc.categories = self.categories;
    vc.selectedTemplateCode = self.selectedTemplateCode;
    __weak typeof(self) weakSelf = self;
    vc.onPickTemplate = ^(ThingAudioSummaryTemplateInfo *tpl) {
        weakSelf.selectedTemplateCode = tpl.templateCode ?: @"";
        weakSelf.selectedTemplateName = tpl.templateName;
        [weakSelf rebuildTemplateStrip];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)handlePickLanguage {
    NSArray *langs = @[@"自动", @"中文", @"English", @"日本語", @"한국어", @"Français", @"Deutsch", @"Español"];
    __weak typeof(self) weakSelf = self;
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    for (NSString *lang in langs) {
        [items addObject:[AINativeSelectionItem itemWithTitle:lang
                                                    countText:nil
                                                     selected:[lang isEqualToString:self.selectedLanguage]
                                                      handler:^{
            weakSelf.selectedLanguage = lang;
            [weakSelf.langButton setTitle:[NSString stringWithFormat:@"%@ ›", lang] forState:UIControlStateNormal];
        }]];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self title:@"选择总结语言" subtitle:nil items:items];
}

- (void)handleBack {
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)handleGenerate {
    AINoteGenerateOptions *opts = [[AINoteGenerateOptions alloc] init];
    opts.isSmartMatch = NO;
    opts.templateCode = self.selectedTemplateCode.length > 0 ? self.selectedTemplateCode : nil;
    opts.templateName = self.selectedTemplateName;
    opts.summaryLanguage = [self.selectedLanguage isEqualToString:@"自动"] ? nil : self.selectedLanguage;
    opts.distinguishSpeaker = self.speakerSwitch.isOn;
    opts.enableImageTextSummary = self.imageTextSwitch.isOn;
    void (^cb)(AINoteGenerateOptions *) = self.onConfirmGenerate;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) { cb(opts); }
    }];
}

@end

#pragma mark - Step 1: Root Sheet ("生成转写与总结")

@interface AINoteGenerateSheetViewController ()
@property (nonatomic, assign) BOOL isSmartSelected;
@property (nonatomic, strong) AINoteSelectableCard *smartCard;
@property (nonatomic, strong) AINoteSelectableCard *customCard;
@property (nonatomic, assign) BOOL openTemplateStep;
@end

@implementation AINoteGenerateSheetViewController

+ (void)presentFromViewController:(UIViewController *)host
              initialTemplateStep:(BOOL)openTemplateStep
               templateCategories:(NSArray<ThingAudioSummaryTemplateCategory *> *)categories
                        onConfirm:(void (^)(AINoteGenerateOptions *options))onConfirm {
    UIViewController *root = nil;
    if (openTemplateStep) {
        AINoteSelectTemplateViewController *tplVC = [[AINoteSelectTemplateViewController alloc] init];
        tplVC.categories = categories ?: @[];
        tplVC.onConfirmGenerate = onConfirm;
        root = tplVC;
    } else {
        AINoteGenerateSheetViewController *vc = [[AINoteGenerateSheetViewController alloc] initWithInitialTemplateStep:NO templateCategories:categories];
        vc.onConfirmGenerate = onConfirm;
        root = vc;
    }
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
    [nav setNavigationBarHidden:YES animated:NO];
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = nav.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[
                [UISheetPresentationControllerDetent mediumDetent],
                [UISheetPresentationControllerDetent largeDetent],
            ];
            sheet.prefersGrabberVisible = NO;
            sheet.preferredCornerRadius = 24;
        }
    }
    [host presentViewController:nav animated:YES completion:nil];
}

- (instancetype)initWithInitialTemplateStep:(BOOL)openTemplateStep
                         templateCategories:(NSArray<ThingAudioSummaryTemplateCategory *> *)categories {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _openTemplateStep = openTemplateStep;
        _templateCategories = categories ?: @[];
        _isSmartSelected = YES;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    [self setupUI];
}

- (void)setupUI {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = @"生成转写与总结";
    titleLbl.font = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
    titleLbl.textColor = ink;
    titleLbl.textAlignment = NSTextAlignmentCenter;
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:titleLbl];

    self.smartCard = [self makeOptionCardWithIcon:@"sparkles"
                                        iconColor:[UIColor colorWithRed:0x8B/255.0 green:0x5C/255.0 blue:0xF6/255.0 alpha:1.0]
                                            title:@"智能匹配"
                                         subtitle:@"自动选择适合当前录音的转写与总结设置"];
    self.smartCard.cardSelected = YES;
    [self.smartCard addTarget:self action:@selector(handleSelectSmart) forControlEvents:UIControlEventTouchUpInside];

    self.customCard = [self makeOptionCardWithIcon:@"square.grid.2x2.fill"
                                         iconColor:[UIColor colorWithRed:0xD1/255.0 green:0xD5/255.0 blue:0xDB/255.0 alpha:1.0]
                                             title:@"自定义"
                                          subtitle:@"手动设置说话人、模板、语言和图文总结"];
    self.customCard.cardSelected = NO;
    [self.customCard addTarget:self action:@selector(handleSelectCustom) forControlEvents:UIControlEventTouchUpInside];

    [self.view addSubview:self.smartCard];
    [self.view addSubview:self.customCard];

    UIButton *genBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    genBtn.backgroundColor = brandBlue;
    genBtn.layer.cornerRadius = 25;
    [genBtn setTitle:@"生成" forState:UIControlStateNormal];
    [genBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    genBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [genBtn addTarget:self action:@selector(handleConfirm) forControlEvents:UIControlEventTouchUpInside];
    genBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:genBtn];

    [NSLayoutConstraint activateConstraints:@[
        [titleLbl.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:24],
        [titleLbl.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],

        [self.smartCard.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:20],
        [self.smartCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.smartCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.smartCard.heightAnchor constraintEqualToConstant:78],

        [self.customCard.topAnchor constraintEqualToAnchor:self.smartCard.bottomAnchor constant:12],
        [self.customCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.customCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.customCard.heightAnchor constraintEqualToConstant:78],

        [genBtn.topAnchor constraintEqualToAnchor:self.customCard.bottomAnchor constant:24],
        [genBtn.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [genBtn.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [genBtn.heightAnchor constraintEqualToConstant:50],
    ]];
}

- (AINoteSelectableCard *)makeOptionCardWithIcon:(NSString *)iconName
                                       iconColor:(UIColor *)iconColor
                                           title:(NSString *)title
                                        subtitle:(NSString *)subtitle {
    AINoteSelectableCard *card = [[AINoteSelectableCard alloc] initWithCornerRadius:16];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:iconName withConfiguration:cfg]];
    icon.tintColor = iconColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.userInteractionEnabled = NO;
    icon.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *tLbl = [[UILabel alloc] init];
    tLbl.text = title;
    tLbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    tLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    tLbl.userInteractionEnabled = NO;
    tLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *sLbl = [[UILabel alloc] init];
    sLbl.text = subtitle;
    sLbl.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    sLbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    sLbl.userInteractionEnabled = NO;
    sLbl.translatesAutoresizingMaskIntoConstraints = NO;

    [card addSubview:icon];
    [card addSubview:tLbl];
    [card addSubview:sLbl];

    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [icon.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:26],
        [icon.heightAnchor constraintEqualToConstant:26],

        [tLbl.topAnchor constraintEqualToAnchor:card.topAnchor constant:17],
        [tLbl.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:14],
        [tLbl.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],

        [sLbl.topAnchor constraintEqualToAnchor:tLbl.bottomAnchor constant:4],
        [sLbl.leadingAnchor constraintEqualToAnchor:tLbl.leadingAnchor],
        [sLbl.trailingAnchor constraintEqualToAnchor:tLbl.trailingAnchor],
    ]];
    return card;
}

- (void)handleSelectSmart {
    self.isSmartSelected = YES;
    self.smartCard.cardSelected = YES;
    self.customCard.cardSelected = NO;
}

- (void)handleSelectCustom {
    self.isSmartSelected = NO;
    self.smartCard.cardSelected = NO;
    self.customCard.cardSelected = YES;

    AINoteSelectTemplateViewController *tplVC = [[AINoteSelectTemplateViewController alloc] init];
    tplVC.categories = self.templateCategories;
    tplVC.onConfirmGenerate = self.onConfirmGenerate;
    [self.navigationController pushViewController:tplVC animated:YES];
}

- (void)handleConfirm {
    if (!self.isSmartSelected) {
        [self handleSelectCustom];
        return;
    }
    AINoteGenerateOptions *opts = [[AINoteGenerateOptions alloc] init];
    opts.isSmartMatch = YES;
    opts.distinguishSpeaker = YES;
    void (^cb)(AINoteGenerateOptions *) = self.onConfirmGenerate;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) { cb(opts); }
    }];
}

@end

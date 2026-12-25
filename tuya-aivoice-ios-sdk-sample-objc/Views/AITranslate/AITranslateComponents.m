//
//  AITranslateComponents.m
//  AIVoiceDemo
//

#import "AITranslateComponents.h"
#import "AITranslateStyle.h"

#pragma mark - AITranslateLangBarView

@interface AITranslateLangBarView ()
@property (nonatomic, strong) UIButton *sourceButton;
@property (nonatomic, strong) UIButton *targetButton;
@property (nonatomic, strong) UIButton *swapButton;
@property (nonatomic, assign) BOOL compact;
@end

@implementation AITranslateLangBarView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _sourceCode = @"zh";
        _targetCode = @"en";
        [self setupUI];
    }
    return self;
}

- (void)setupUI {
    self.sourceButton = [self buildLangButtonWithAction:@selector(sourceTapped)];
    self.targetButton = [self buildLangButtonWithAction:@selector(targetTapped)];

    self.swapButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.swapButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    [self.swapButton setImage:[UIImage systemImageNamed:@"arrow.left.arrow.right" withConfiguration:symCfg] forState:UIControlStateNormal];
    self.swapButton.tintColor = [AITranslateStyle primaryColor];
    self.swapButton.backgroundColor = [AITranslateStyle primarySoftBgColor];
    self.swapButton.layer.cornerRadius = 17;
    [self.swapButton addTarget:self action:@selector(swapTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[self.sourceButton, self.swapButton, self.targetButton]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:self.topAnchor],
        [row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.swapButton.widthAnchor constraintEqualToConstant:34],
        [self.swapButton.heightAnchor constraintEqualToConstant:34],
        [self.sourceButton.widthAnchor constraintEqualToAnchor:self.targetButton.widthAnchor],
        [self.sourceButton.heightAnchor constraintEqualToConstant:40],
        [self.targetButton.heightAnchor constraintEqualToConstant:40],
    ]];

    [self refreshTitles];
}

- (UIButton *)buildLangButtonWithAction:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    btn.backgroundColor = [AITranslateStyle cardColor];
    btn.layer.cornerRadius = 20;
    btn.layer.cornerCurve = kCACornerCurveContinuous;
    btn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    [btn setTitleColor:[AITranslateStyle textPrimaryColor] forState:UIControlStateNormal];
    btn.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale;
    btn.layer.borderColor = [AITranslateStyle hairlineColor].CGColor;
    btn.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 12);
    btn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIImageSymbolWeightBold];
    [btn setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:chevCfg] forState:UIControlStateNormal];
    btn.tintColor = [AITranslateStyle textTertiaryColor];
    btn.imageEdgeInsets = UIEdgeInsetsMake(0, 6, 0, -4);
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)setCompactStyle:(BOOL)compact {
    _compact = compact;
    UIColor *bg = compact ? [AITranslateStyle secondaryCardColor] : [AITranslateStyle cardColor];
    self.sourceButton.backgroundColor = bg;
    self.targetButton.backgroundColor = bg;
    self.sourceButton.layer.borderWidth = compact ? 0 : (1.0 / UIScreen.mainScreen.scale);
    self.targetButton.layer.borderWidth = compact ? 0 : (1.0 / UIScreen.mainScreen.scale);
}

- (void)updateSourceCode:(NSString *)sourceCode targetCode:(NSString *)targetCode {
    _sourceCode = [sourceCode copy] ?: @"zh";
    _targetCode = [targetCode copy] ?: @"en";
    [self refreshTitles];
}

- (void)refreshTitles {
    NSString *srcName = [[AITranslateService sharedInstance] languageNameForCode:self.sourceCode];
    NSString *dstName = [[AITranslateService sharedInstance] languageNameForCode:self.targetCode];
    [self.sourceButton setTitle:srcName forState:UIControlStateNormal];
    [self.targetButton setTitle:dstName forState:UIControlStateNormal];
}

- (void)sourceTapped {
    [AITranslateStyle triggerLightHaptic];
    if (self.onTapSource) self.onTapSource();
}

- (void)targetTapped {
    [AITranslateStyle triggerLightHaptic];
    if (self.onTapTarget) self.onTapTarget();
}

- (void)swapTapped {
    [AITranslateStyle triggerLightHaptic];
    [UIView animateWithDuration:0.25 animations:^{
        self.swapButton.transform = CGAffineTransformRotate(self.swapButton.transform, M_PI);
    }];
    NSString *oldSrc = self.sourceCode;
    NSString *oldDst = self.targetCode;
    [self updateSourceCode:oldDst targetCode:oldSrc];
    if (self.onSwap) self.onSwap(self.sourceCode, self.targetCode);
}

@end

#pragma mark - AITranslateModeCard

@interface AITranslateModeCard ()
@property (nonatomic, strong) UIView *iconBadge;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *badgeLabel;
@end

@implementation AITranslateModeCard

- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                   symbolName:(NSString *)symbolName
                    tintColor:(UIColor *)tintColor
                    badgeText:(nullable NSString *)badgeText {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        [AITranslateStyle applyCardStyle:self cornerRadius:18];
        self.translatesAutoresizingMaskIntoConstraints = NO;

        _iconBadge = [[UIView alloc] init];
        _iconBadge.translatesAutoresizingMaskIntoConstraints = NO;
        _iconBadge.backgroundColor = [tintColor colorWithAlphaComponent:0.12];
        _iconBadge.layer.cornerRadius = 14;
        _iconBadge.layer.cornerCurve = kCACornerCurveContinuous;
        _iconBadge.userInteractionEnabled = NO;

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightSemibold];
        _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbolName withConfiguration:cfg]];
        _iconView.tintColor = tintColor;
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBadge addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.text = title;
        _titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        _titleLabel.textColor = [AITranslateStyle textPrimaryColor];
        _titleLabel.numberOfLines = 1;
        _titleLabel.userInteractionEnabled = NO;

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.text = subtitle;
        _subtitleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        _subtitleLabel.textColor = [AITranslateStyle textTertiaryColor];
        _subtitleLabel.numberOfLines = 2;
        _subtitleLabel.userInteractionEnabled = NO;

        UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel]];
        textStack.axis = UILayoutConstraintAxisVertical;
        textStack.spacing = 3;
        textStack.userInteractionEnabled = NO;

        UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[_iconBadge, textStack]];
        content.axis = UILayoutConstraintAxisHorizontal;
        content.alignment = UIStackViewAlignmentCenter;
        content.spacing = 12;
        content.translatesAutoresizingMaskIntoConstraints = NO;
        content.userInteractionEnabled = NO;
        [self addSubview:content];

        _badgeLabel = [[UILabel alloc] init];
        _badgeLabel.text = badgeText;
        _badgeLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
        _badgeLabel.textColor = tintColor;
        _badgeLabel.backgroundColor = [tintColor colorWithAlphaComponent:0.14];
        _badgeLabel.textAlignment = NSTextAlignmentCenter;
        _badgeLabel.layer.cornerRadius = 8;
        _badgeLabel.clipsToBounds = YES;
        _badgeLabel.hidden = (badgeText.length == 0);
        _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _badgeLabel.userInteractionEnabled = NO;
        [self addSubview:_badgeLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_iconBadge.widthAnchor constraintEqualToConstant:44],
            [_iconBadge.heightAnchor constraintEqualToConstant:44],
            [_iconView.centerXAnchor constraintEqualToAnchor:_iconBadge.centerXAnchor],
            [_iconView.centerYAnchor constraintEqualToAnchor:_iconBadge.centerYAnchor],
            [_iconView.widthAnchor constraintEqualToConstant:24],
            [_iconView.heightAnchor constraintEqualToConstant:24],

            [content.topAnchor constraintEqualToAnchor:self.topAnchor constant:16],
            [content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],
            [content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14],
            [content.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16],

            [_badgeLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
            [_badgeLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],
            [_badgeLabel.heightAnchor constraintEqualToConstant:17],
            [_badgeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:34],
        ]];
    }
    return self;
}

- (void)setBadgeText:(NSString *)badgeText {
    _badgeText = [badgeText copy];
    self.badgeLabel.text = badgeText;
    self.badgeLabel.hidden = (badgeText.length == 0);
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.97, 0.97) : CGAffineTransformIdentity;
        self.alpha = highlighted ? 0.90 : 1.0;
    } completion:nil];
}

@end

#pragma mark - AITranslatePulseIndicator

@interface AITranslatePulseIndicator ()
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UIView *ringView;
@end

@implementation AITranslatePulseIndicator

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _tintColorOverride = [AITranslateStyle primaryColor];
        _ringView = [[UIView alloc] init];
        _ringView.translatesAutoresizingMaskIntoConstraints = NO;
        _ringView.backgroundColor = [_tintColorOverride colorWithAlphaComponent:0.25];
        _ringView.layer.cornerRadius = 11;
        _ringView.alpha = 0.0;
        [self addSubview:_ringView];

        _dotView = [[UIView alloc] init];
        _dotView.translatesAutoresizingMaskIntoConstraints = NO;
        _dotView.backgroundColor = _tintColorOverride;
        _dotView.layer.cornerRadius = 5;
        [self addSubview:_dotView];

        [NSLayoutConstraint activateConstraints:@[
            [self.widthAnchor constraintEqualToConstant:22],
            [self.heightAnchor constraintEqualToConstant:22],
            [_ringView.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [_ringView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_ringView.widthAnchor constraintEqualToConstant:22],
            [_ringView.heightAnchor constraintEqualToConstant:22],
            [_dotView.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [_dotView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_dotView.widthAnchor constraintEqualToConstant:10],
            [_dotView.heightAnchor constraintEqualToConstant:10],
        ]];
    }
    return self;
}

- (void)setTintColorOverride:(UIColor *)tintColorOverride {
    _tintColorOverride = tintColorOverride;
    self.dotView.backgroundColor = tintColorOverride;
    self.ringView.backgroundColor = [tintColorOverride colorWithAlphaComponent:0.25];
}

- (void)startAnimating {
    if (self.animating) return;
    self.animating = YES;
    self.ringView.alpha = 1.0;

    CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    scale.fromValue = @(0.6);
    scale.toValue = @(1.35);

    CABasicAnimation *opacity = [CABasicAnimation animationWithKeyPath:@"opacity"];
    opacity.fromValue = @(0.85);
    opacity.toValue = @(0.0);

    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[scale, opacity];
    group.duration = 1.2;
    group.repeatCount = HUGE_VALF;
    group.removedOnCompletion = NO;
    [self.ringView.layer addAnimation:group forKey:@"pulse"];
}

- (void)stopAnimating {
    self.animating = NO;
    [self.ringView.layer removeAnimationForKey:@"pulse"];
    self.ringView.alpha = 0.0;
}

@end

#pragma mark - AITranslateLanguagePickerViewController

@interface AITranslateLanguagePickerViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property (nonatomic, copy) NSString *pickerTitle;
@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *allLanguages;
@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *filteredLanguages;
@property (nonatomic, copy) NSString *selectedCode;
@property (nonatomic, copy) void (^completion)(AITranslateLanguageOption *selected);
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISearchBar *searchBar;
@end

@implementation AITranslateLanguagePickerViewController

+ (void)presentFrom:(UIViewController *)presenter
              title:(NSString *)title
          languages:(NSArray<AITranslateLanguageOption *> *)languages
       selectedCode:(NSString *)selectedCode
         completion:(void (^)(AITranslateLanguageOption *selected))completion {
    AITranslateLanguagePickerViewController *vc = [[AITranslateLanguagePickerViewController alloc] init];
    vc.pickerTitle = title;
    vc.allLanguages = languages.count > 0 ? languages : [[AITranslateService sharedInstance] fallbackLanguages];
    vc.filteredLanguages = vc.allLanguages;
    vc.selectedCode = selectedCode ?: @"";
    vc.completion = completion;

    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = nav.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent];
            sheet.prefersGrabberVisible = YES;
            sheet.preferredCornerRadius = 24;
        }
    }
    [presenter presentViewController:nav animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.pickerTitle;
    self.view.backgroundColor = [AITranslateStyle backgroundColor];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(closeTapped)];

    self.searchBar = [[UISearchBar alloc] init];
    self.searchBar.placeholder = @"搜索语言名称或代码";
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.delegate = self;
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.searchBar];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.backgroundColor = [AITranslateStyle backgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.searchBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:8],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],

        [self.tableView.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    NSString *kw = [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
    if (kw.length == 0) {
        self.filteredLanguages = self.allLanguages;
    } else {
        NSMutableArray *matches = [NSMutableArray array];
        for (AITranslateLanguageOption *opt in self.allLanguages) {
            if ([opt.name.lowercaseString containsString:kw] ||
                [opt.code.lowercaseString containsString:kw] ||
                [opt.englishName.lowercaseString containsString:kw]) {
                [matches addObject:opt];
            }
        }
        self.filteredLanguages = [matches copy];
    }
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredLanguages.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"lang"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"lang"];
        cell.tintColor = [AITranslateStyle primaryColor];
    }
    AITranslateLanguageOption *opt = self.filteredLanguages[indexPath.row];
    cell.textLabel.text = opt.name;
    cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    cell.detailTextLabel.text = opt.englishName.length > 0 ? [NSString stringWithFormat:@"%@ · %@", opt.englishName, opt.code.uppercaseString] : opt.code.uppercaseString;
    cell.detailTextLabel.textColor = [AITranslateStyle textTertiaryColor];
    cell.accessoryType = [opt.code isEqualToString:self.selectedCode] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    AITranslateLanguageOption *opt = self.filteredLanguages[indexPath.row];
    [AITranslateStyle triggerLightHaptic];
    void (^cb)(AITranslateLanguageOption *) = self.completion;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb(opt);
    }];
}

@end

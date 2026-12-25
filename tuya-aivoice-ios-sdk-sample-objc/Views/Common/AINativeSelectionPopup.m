//
//  AINativeSelectionPopup.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINativeSelectionPopup.h"

@implementation AINativeSelectionItem

+ (instancetype)itemWithTitle:(NSString *)title
                     iconName:(nullable NSString *)iconName
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler {
    AINativeSelectionItem *item = [AINativeSelectionItem new];
    item.title = title ?: @"";
    item.iconName = iconName;
    item.selected = selected;
    item.handler = handler;
    return item;
}

+ (instancetype)itemWithTitle:(NSString *)title
                     subtitle:(nullable NSString *)subtitle
                     iconName:(nullable NSString *)iconName
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler {
    AINativeSelectionItem *item = [self itemWithTitle:title iconName:iconName selected:selected handler:handler];
    item.subtitle = subtitle;
    return item;
}

+ (instancetype)itemWithTitle:(NSString *)title
                    countText:(nullable NSString *)countText
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler {
    AINativeSelectionItem *item = [AINativeSelectionItem new];
    item.title = title ?: @"";
    item.countText = countText;
    item.selected = selected;
    item.handler = handler;
    return item;
}

+ (instancetype)accentActionWithTitle:(NSString *)title
                              handler:(nullable dispatch_block_t)handler {
    AINativeSelectionItem *item = [AINativeSelectionItem new];
    item.title = title ?: @"";
    item.centeredAccent = YES;
    item.handler = handler;
    return item;
}

@end

@implementation AINativeSelectionSection

+ (instancetype)sectionWithTitle:(nullable NSString *)title
                           items:(NSArray<AINativeSelectionItem *> *)items {
    AINativeSelectionSection *section = [AINativeSelectionSection new];
    section.title = title;
    section.items = items ?: @[];
    return section;
}

@end

#pragma mark - Grouped Bottom Sheet VC

@interface AINativeSheetViewController : UIViewController
@property (nonatomic, copy) NSString *sheetTitle;
@property (nonatomic, copy, nullable) NSString *sheetSubtitle;
@property (nonatomic, copy) NSArray<AINativeSelectionSection *> *sections;
@property (nonatomic, strong) UIView *dimView;
@property (nonatomic, strong) UIView *sheetView;
@property (nonatomic, strong) NSLayoutConstraint *sheetBottomConstraint;
@property (nonatomic, strong) NSLayoutConstraint *sheetHeightConstraint;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, assign) BOOL dismissed;
@end

@implementation AINativeSheetViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    self.dimView = [[UIView alloc] init];
    self.dimView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.32];
    self.dimView.alpha = 0.0;
    self.dimView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.dimView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissWithCompletion:)]];
    [self.view addSubview:self.dimView];

    self.sheetView = [[UIView alloc] init];
    self.sheetView.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    self.sheetView.layer.cornerRadius = 24;
    self.sheetView.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    self.sheetView.layer.masksToBounds = YES;
    self.sheetView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.sheetView];

    // Header
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = self.sheetTitle;
    titleLbl.font = [UIFont systemFontOfSize:17.5 weight:UIFontWeightBold];
    titleLbl.textColor = ink;
    titleLbl.textAlignment = NSTextAlignmentCenter;
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sheetView addSubview:titleLbl];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *xCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightMedium];
    [closeBtn setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:xCfg] forState:UIControlStateNormal];
    closeBtn.tintColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
    [closeBtn addTarget:self action:@selector(handleCloseTap) forControlEvents:UIControlEventTouchUpInside];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sheetView addSubview:closeBtn];

    UIView *headerAnchor = titleLbl;
    if (self.sheetSubtitle.length > 0) {
        UILabel *subLbl = [[UILabel alloc] init];
        subLbl.text = self.sheetSubtitle;
        subLbl.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        subLbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
        subLbl.textAlignment = NSTextAlignmentCenter;
        subLbl.numberOfLines = 2;
        subLbl.translatesAutoresizingMaskIntoConstraints = NO;
        [self.sheetView addSubview:subLbl];
        [NSLayoutConstraint activateConstraints:@[
            [subLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:4],
            [subLbl.leadingAnchor constraintEqualToAnchor:self.sheetView.leadingAnchor constant:24],
            [subLbl.trailingAnchor constraintEqualToAnchor:self.sheetView.trailingAnchor constant:-24],
        ]];
        headerAnchor = subLbl;
    }

    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.alwaysBounceVertical = NO;
    self.scrollView.showsVerticalScrollIndicator = YES;
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sheetView addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 12;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    [self buildSections];

    self.sheetBottomConstraint = [self.sheetView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:600];
    self.sheetHeightConstraint = [self.sheetView.heightAnchor constraintEqualToConstant:300];

    [NSLayoutConstraint activateConstraints:@[
        [self.dimView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.dimView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.dimView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.dimView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

        [self.sheetView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.sheetView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        self.sheetBottomConstraint,
        self.sheetHeightConstraint,

        [titleLbl.topAnchor constraintEqualToAnchor:self.sheetView.topAnchor constant:20],
        [titleLbl.centerXAnchor constraintEqualToAnchor:self.sheetView.centerXAnchor],
        [titleLbl.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.sheetView.leadingAnchor constant:52],
        [titleLbl.trailingAnchor constraintLessThanOrEqualToAnchor:closeBtn.leadingAnchor constant:-8],

        [closeBtn.centerYAnchor constraintEqualToAnchor:titleLbl.centerYAnchor],
        [closeBtn.trailingAnchor constraintEqualToAnchor:self.sheetView.trailingAnchor constant:-12],
        [closeBtn.widthAnchor constraintEqualToConstant:36],
        [closeBtn.heightAnchor constraintEqualToConstant:36],

        [self.scrollView.topAnchor constraintEqualToAnchor:headerAnchor.bottomAnchor constant:12],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.sheetView.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.sheetView.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.sheetView.safeAreaLayoutGuide.bottomAnchor constant:-12],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.topAnchor constant:4],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.bottomAnchor constant:-12],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.trailingAnchor constant:-16],
        [self.contentStack.widthAnchor constraintEqualToAnchor:self.scrollView.widthAnchor constant:-32],
    ]];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.view layoutIfNeeded];
    CGFloat maxSheetH = CGRectGetHeight(self.view.bounds) * 0.80;
    CGFloat headerH = self.sheetSubtitle.length > 0 ? 78 : 54;
    CGFloat safeBottom = self.view.safeAreaInsets.bottom;
    CGFloat contentH = [self.contentStack systemLayoutSizeFittingSize:CGSizeMake(CGRectGetWidth(self.view.bounds) - 32, UILayoutFittingCompressedSize.height)
                                        withHorizontalFittingPriority:UILayoutPriorityRequired
                                              verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height;
    CGFloat targetH = MIN(maxSheetH, headerH + contentH + 28 + safeBottom);
    self.sheetHeightConstraint.constant = targetH;
    self.sheetBottomConstraint.constant = targetH;
    [self.view layoutIfNeeded];

    self.sheetBottomConstraint.constant = 0;
    [UIView animateWithDuration:0.26 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0.3 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.dimView.alpha = 1.0;
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)buildSections {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *muted = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    UIColor *danger = [UIColor colorWithRed:0xE5/255.0 green:0x39/255.0 blue:0x35/255.0 alpha:1.0];

    NSInteger tagCounter = 0;
    for (AINativeSelectionSection *section in self.sections) {
        if (section.items.count == 0) { continue; }
        if (section.title.length > 0) {
            UILabel *secLbl = [[UILabel alloc] init];
            secLbl.text = section.title;
            secLbl.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
            secLbl.textColor = muted;
            [self.contentStack addArrangedSubview:secLbl];
        }

        UIView *card = [[UIView alloc] init];
        card.backgroundColor = UIColor.whiteColor;
        card.layer.cornerRadius = 16;
        card.layer.masksToBounds = YES;

        UIStackView *rows = [[UIStackView alloc] init];
        rows.axis = UILayoutConstraintAxisVertical;
        rows.translatesAutoresizingMaskIntoConstraints = NO;
        [card addSubview:rows];
        [NSLayoutConstraint activateConstraints:@[
            [rows.topAnchor constraintEqualToAnchor:card.topAnchor],
            [rows.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
            [rows.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
            [rows.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        ]];

        for (NSUInteger i = 0; i < section.items.count; i++) {
            AINativeSelectionItem *item = section.items[i];
            UIControl *row = [[UIControl alloc] init];
            row.tag = tagCounter++;
            row.enabled = !item.disabled;
            row.translatesAutoresizingMaskIntoConstraints = NO;
            CGFloat rowH = item.subtitle.length > 0 ? 64 : 52;
            [row.heightAnchor constraintEqualToConstant:rowH].active = YES;

            if (item.centeredAccent) {
                UILabel *lbl = [[UILabel alloc] init];
                lbl.text = item.title;
                lbl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
                lbl.textColor = brandBlue;
                lbl.textAlignment = NSTextAlignmentCenter;
                lbl.userInteractionEnabled = NO;
                lbl.translatesAutoresizingMaskIntoConstraints = NO;
                [row addSubview:lbl];
                [NSLayoutConstraint activateConstraints:@[
                    [lbl.centerXAnchor constraintEqualToAnchor:row.centerXAnchor],
                    [lbl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                ]];
            } else {
                // Check if any item in this section has icon or selection circle
                BOOL hasSelection = NO;
                for (AINativeSelectionItem *other in section.items) {
                    if (other.selected || other.countText.length > 0) { hasSelection = YES; break; }
                }

                UIView *leftAnchorView = nil;
                if (item.iconName.length > 0) {
                    UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightRegular];
                    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:item.iconName withConfiguration:icfg]];
                    icon.tintColor = item.disabled ? muted : (item.destructive ? danger : (item.iconColor ?: ink));
                    icon.contentMode = UIViewContentModeScaleAspectFit;
                    icon.userInteractionEnabled = NO;
                    icon.translatesAutoresizingMaskIntoConstraints = NO;
                    [row addSubview:icon];
                    [NSLayoutConstraint activateConstraints:@[
                        [icon.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
                        [icon.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                        [icon.widthAnchor constraintEqualToConstant:22],
                        [icon.heightAnchor constraintEqualToConstant:22],
                    ]];
                    leftAnchorView = icon;
                } else if (hasSelection) {
                    UIView *dotSlot = [[UIView alloc] init];
                    dotSlot.userInteractionEnabled = NO;
                    dotSlot.translatesAutoresizingMaskIntoConstraints = NO;
                    [row addSubview:dotSlot];
                    [NSLayoutConstraint activateConstraints:@[
                        [dotSlot.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
                        [dotSlot.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                        [dotSlot.widthAnchor constraintEqualToConstant:20],
                        [dotSlot.heightAnchor constraintEqualToConstant:20],
                    ]];
                    if (item.selected) {
                        UIImageSymbolConfiguration *chkCfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
                        UIImageView *chk = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill" withConfiguration:chkCfg]];
                        chk.tintColor = brandBlue;
                        chk.translatesAutoresizingMaskIntoConstraints = NO;
                        [dotSlot addSubview:chk];
                        [NSLayoutConstraint activateConstraints:@[
                            [chk.centerXAnchor constraintEqualToAnchor:dotSlot.centerXAnchor],
                            [chk.centerYAnchor constraintEqualToAnchor:dotSlot.centerYAnchor],
                        ]];
                    }
                    leftAnchorView = dotSlot;
                }

                UILabel *tLbl = [[UILabel alloc] init];
                tLbl.text = item.title;
                tLbl.font = [UIFont systemFontOfSize:16 weight:(item.selected ? UIFontWeightSemibold : UIFontWeightRegular)];
                tLbl.textColor = item.disabled ? muted : (item.destructive ? danger : ink);
                tLbl.userInteractionEnabled = NO;
                tLbl.translatesAutoresizingMaskIntoConstraints = NO;
                [row addSubview:tLbl];

                NSLayoutXAxisAnchor *leadingAnchor = leftAnchorView ? leftAnchorView.trailingAnchor : row.leadingAnchor;
                CGFloat leadingConst = leftAnchorView ? 12 : 16;

                if (item.subtitle.length > 0) {
                    UILabel *subLbl = [[UILabel alloc] init];
                    subLbl.text = item.subtitle;
                    subLbl.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
                    subLbl.textColor = muted;
                    subLbl.userInteractionEnabled = NO;
                    subLbl.translatesAutoresizingMaskIntoConstraints = NO;
                    [row addSubview:subLbl];
                    [NSLayoutConstraint activateConstraints:@[
                        [tLbl.leadingAnchor constraintEqualToAnchor:leadingAnchor constant:leadingConst],
                        [tLbl.topAnchor constraintEqualToAnchor:row.topAnchor constant:12],
                        [tLbl.trailingAnchor constraintLessThanOrEqualToAnchor:row.trailingAnchor constant:-42],
                        [subLbl.leadingAnchor constraintEqualToAnchor:tLbl.leadingAnchor],
                        [subLbl.topAnchor constraintEqualToAnchor:tLbl.bottomAnchor constant:3],
                        [subLbl.trailingAnchor constraintLessThanOrEqualToAnchor:row.trailingAnchor constant:-42],
                    ]];
                } else {
                    [NSLayoutConstraint activateConstraints:@[
                        [tLbl.leadingAnchor constraintEqualToAnchor:leadingAnchor constant:leadingConst],
                        [tLbl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                    ]];
                }

                if (item.countText.length > 0) {
                    UILabel *cntLbl = [[UILabel alloc] init];
                    cntLbl.text = item.countText;
                    cntLbl.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular];
                    cntLbl.textColor = muted;
                    cntLbl.userInteractionEnabled = NO;
                    cntLbl.translatesAutoresizingMaskIntoConstraints = NO;
                    [row addSubview:cntLbl];
                    [NSLayoutConstraint activateConstraints:@[
                        [cntLbl.leadingAnchor constraintEqualToAnchor:tLbl.trailingAnchor constant:6],
                        [cntLbl.centerYAnchor constraintEqualToAnchor:tLbl.centerYAnchor],
                    ]];
                } else if (item.iconName.length > 0 && item.selected) {
                    UIImageSymbolConfiguration *chkCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
                    UIImageView *chk = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:chkCfg]];
                    chk.tintColor = brandBlue;
                    chk.translatesAutoresizingMaskIntoConstraints = NO;
                    [row addSubview:chk];
                    [NSLayoutConstraint activateConstraints:@[
                        [chk.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16],
                        [chk.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                    ]];
                }
            }

            [row addTarget:self action:@selector(handleRowTap:) forControlEvents:UIControlEventTouchUpInside];
            [rows addArrangedSubview:row];

            if (i + 1 < section.items.count) {
                UIView *dividerWrap = [[UIView alloc] init];
                [dividerWrap.heightAnchor constraintEqualToConstant:0.5].active = YES;
                UIView *line = [[UIView alloc] init];
                line.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF5/255.0 alpha:1.0];
                line.translatesAutoresizingMaskIntoConstraints = NO;
                [dividerWrap addSubview:line];
                [NSLayoutConstraint activateConstraints:@[
                    [line.topAnchor constraintEqualToAnchor:dividerWrap.topAnchor],
                    [line.bottomAnchor constraintEqualToAnchor:dividerWrap.bottomAnchor],
                    [line.leadingAnchor constraintEqualToAnchor:dividerWrap.leadingAnchor constant:48],
                    [line.trailingAnchor constraintEqualToAnchor:dividerWrap.trailingAnchor constant:-16],
                ]];
                [rows addArrangedSubview:dividerWrap];
            }
        }

        [self.contentStack addArrangedSubview:card];
    }
}

- (AINativeSelectionItem *)itemForTag:(NSInteger)tag {
    NSInteger idx = 0;
    for (AINativeSelectionSection *sec in self.sections) {
        for (AINativeSelectionItem *it in sec.items) {
            if (idx == tag) { return it; }
            idx++;
        }
    }
    return nil;
}

- (void)handleRowTap:(UIControl *)sender {
    AINativeSelectionItem *item = [self itemForTag:sender.tag];
    dispatch_block_t handler = item.handler;
    [self dismissWithHandler:handler];
}

- (void)handleCloseTap {
    [self dismissWithHandler:nil];
}

- (void)dismissWithCompletion:(id)sender {
    [self dismissWithHandler:nil];
}

- (void)dismissWithHandler:(nullable dispatch_block_t)handler {
    if (self.dismissed) { return; }
    self.dismissed = YES;
    self.sheetBottomConstraint.constant = self.sheetHeightConstraint.constant + 40;
    [UIView animateWithDuration:0.20 animations:^{
        self.dimView.alpha = 0.0;
        [self.view layoutIfNeeded];
    } completion:^(BOOL finished) {
        [self dismissViewControllerAnimated:NO completion:^{
            if (handler) { handler(); }
        }];
    }];
}

@end

#pragma mark - Anchored Floating Popover VC (matches Screenshot 2)

@interface AINativePopoverViewController : UIViewController
@property (nonatomic, assign) CGRect anchorFrameInWindow;
@property (nonatomic, copy) NSArray<AINativeSelectionItem *> *items;
@property (nonatomic, strong) UIView *dimView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, assign) BOOL dismissed;
@end

@implementation AINativePopoverViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    self.dimView = [[UIView alloc] init];
    self.dimView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.06];
    self.dimView.alpha = 0.0;
    self.dimView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.dimView addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleDimTap)]];
    [self.view addSubview:self.dimView];
    [NSLayoutConstraint activateConstraints:@[
        [self.dimView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.dimView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.dimView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.dimView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    self.cardView = [[UIView alloc] init];
    self.cardView.backgroundColor = UIColor.whiteColor;
    self.cardView.layer.cornerRadius = 18;
    self.cardView.layer.shadowColor = UIColor.blackColor.CGColor;
    self.cardView.layer.shadowOpacity = 0.14;
    self.cardView.layer.shadowOffset = CGSizeMake(0, 8);
    self.cardView.layer.shadowRadius = 22;
    self.cardView.alpha = 0;
    self.cardView.transform = CGAffineTransformMakeScale(0.92, 0.92);
    [self.view addSubview:self.cardView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.cardView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:6],
        [stack.bottomAnchor constraintEqualToAnchor:self.cardView.bottomAnchor constant:-6],
        [stack.leadingAnchor constraintEqualToAnchor:self.cardView.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor],
    ]];

    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *muted = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *danger = [UIColor colorWithRed:0xEF/255.0 green:0x44/255.0 blue:0x44/255.0 alpha:1.0];

    BOOL anyIcon = NO;
    for (AINativeSelectionItem *it in self.items) {
        if (it.iconName.length > 0) { anyIcon = YES; break; }
    }

    for (NSUInteger i = 0; i < self.items.count; i++) {
        AINativeSelectionItem *item = self.items[i];
        UIControl *row = [[UIControl alloc] init];
        row.tag = (NSInteger)i;
        row.enabled = !item.disabled;
        [row.heightAnchor constraintEqualToConstant:52].active = YES;

        UIColor *textColor = item.disabled ? muted : (item.destructive ? danger : ink);

        UILabel *lbl = [[UILabel alloc] init];
        lbl.text = item.title;
        lbl.font = [UIFont systemFontOfSize:15.5 weight:(item.selected ? UIFontWeightSemibold : UIFontWeightRegular)];
        lbl.textColor = textColor;
        lbl.userInteractionEnabled = NO;
        lbl.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:lbl];

        if (anyIcon) {
            UIImageSymbolConfiguration *icfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightRegular];
            UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(item.iconName ?: @"circle") withConfiguration:icfg]];
            icon.tintColor = item.disabled ? muted : (item.destructive ? danger : (item.iconColor ?: ink));
            icon.contentMode = UIViewContentModeScaleAspectFit;
            icon.userInteractionEnabled = NO;
            icon.translatesAutoresizingMaskIntoConstraints = NO;
            [row addSubview:icon];

            [NSLayoutConstraint activateConstraints:@[
                [icon.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
                [icon.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                [icon.widthAnchor constraintEqualToConstant:22],
                [icon.heightAnchor constraintEqualToConstant:22],

                [lbl.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:10],
                [lbl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                [lbl.trailingAnchor constraintLessThanOrEqualToAnchor:row.trailingAnchor constant:-42],
            ]];
        } else {
            [NSLayoutConstraint activateConstraints:@[
                [lbl.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:20],
                [lbl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
                [lbl.trailingAnchor constraintLessThanOrEqualToAnchor:row.trailingAnchor constant:-20],
            ]];
        }

        if (item.selected) {
            UIImageSymbolConfiguration *chkCfg = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
            UIImageView *chk = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:chkCfg]];
            chk.tintColor = brandBlue;
            chk.userInteractionEnabled = NO;
            chk.translatesAutoresizingMaskIntoConstraints = NO;
            [row addSubview:chk];
            [NSLayoutConstraint activateConstraints:@[
                [chk.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16],
                [chk.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            ]];
        }

        [row addTarget:self action:@selector(handleRowTap:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:row];

        if (i + 1 < self.items.count) {
            UIView *div = [[UIView alloc] init];
            [div.heightAnchor constraintEqualToConstant:0.5].active = YES;
            UIView *line = [[UIView alloc] init];
            line.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF5/255.0 alpha:1.0];
            line.translatesAutoresizingMaskIntoConstraints = NO;
            [div addSubview:line];
            [NSLayoutConstraint activateConstraints:@[
                [line.topAnchor constraintEqualToAnchor:div.topAnchor],
                [line.bottomAnchor constraintEqualToAnchor:div.bottomAnchor],
                [line.leadingAnchor constraintEqualToAnchor:div.leadingAnchor constant:16],
                [line.trailingAnchor constraintEqualToAnchor:div.trailingAnchor constant:-16],
            ]];
            [stack addArrangedSubview:div];
        }
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    CGRect bounds = self.view.bounds;
    BOOL anyIcon = NO;
    for (AINativeSelectionItem *it in self.items) {
        if (it.iconName.length > 0) { anyIcon = YES; break; }
    }
    CGFloat cardW = anyIcon ? MIN(232, CGRectGetWidth(bounds) - 32) : 148;
    CGFloat cardH = self.items.count * 52.0 + MAX(0, (NSInteger)self.items.count - 1) * 0.5 + 12.0;

    CGFloat x = anyIcon
        ? CGRectGetMinX(self.anchorFrameInWindow)
        : (CGRectGetMidX(self.anchorFrameInWindow) - cardW / 2.0 + 18);
    if (x + cardW > CGRectGetWidth(bounds) - 16) {
        x = CGRectGetWidth(bounds) - cardW - 16;
    }
    x = MAX(16, x);

    CGFloat y;
    if (anyIcon) {
        y = CGRectGetMinY(self.anchorFrameInWindow) - cardH - 12;
        if (y < self.view.safeAreaInsets.top + 16) {
            y = CGRectGetMaxY(self.anchorFrameInWindow) + 10;
        }
    } else {
        // Context action popover floats right near the pressed file card
        y = CGRectGetMidY(self.anchorFrameInWindow) - 8;
        CGFloat maxY = CGRectGetHeight(bounds) - self.view.safeAreaInsets.bottom - cardH - 16;
        if (y > maxY) {
            y = CGRectGetMinY(self.anchorFrameInWindow) - cardH + 8;
        }
        y = MAX(self.view.safeAreaInsets.top + 16, y);
    }
    self.cardView.frame = CGRectMake(x, y, cardW, cardH);

    [UIView animateWithDuration:0.20 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0.4 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.dimView.alpha = 1.0;
        self.cardView.alpha = 1.0;
        self.cardView.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)handleDimTap {
    [self dismissWithHandler:nil];
}

- (void)handleRowTap:(UIControl *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)self.items.count) { return; }
    dispatch_block_t handler = self.items[sender.tag].handler;
    [self dismissWithHandler:handler];
}

- (void)dismissWithHandler:(nullable dispatch_block_t)handler {
    if (self.dismissed) { return; }
    self.dismissed = YES;
    [UIView animateWithDuration:0.15 animations:^{
        self.dimView.alpha = 0.0;
        self.cardView.alpha = 0.0;
        self.cardView.transform = CGAffineTransformMakeScale(0.95, 0.95);
    } completion:^(BOOL finished) {
        [self dismissViewControllerAnimated:NO completion:^{
            if (handler) { handler(); }
        }];
    }];
}

@end

#pragma mark - Public Presenter

@implementation AINativeSelectionPopup

+ (void)presentSheetFromViewController:(UIViewController *)host
                                 title:(NSString *)title
                              subtitle:(nullable NSString *)subtitle
                              sections:(NSArray<AINativeSelectionSection *> *)sections {
    AINativeSheetViewController *vc = [[AINativeSheetViewController alloc] init];
    vc.sheetTitle = title ?: @"请选择";
    vc.sheetSubtitle = subtitle;
    vc.sections = sections ?: @[];
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [host presentViewController:vc animated:NO completion:nil];
}

+ (void)presentSheetFromViewController:(UIViewController *)host
                                 title:(NSString *)title
                              subtitle:(nullable NSString *)subtitle
                                 items:(NSArray<AINativeSelectionItem *> *)items {
    AINativeSelectionSection *sec = [AINativeSelectionSection sectionWithTitle:nil items:items ?: @[]];
    [self presentSheetFromViewController:host title:title subtitle:subtitle sections:@[sec]];
}

+ (void)presentPopoverFromViewController:(UIViewController *)host
                              sourceView:(UIView *)sourceView
                                   items:(NSArray<AINativeSelectionItem *> *)items {
    AINativePopoverViewController *vc = [[AINativePopoverViewController alloc] init];
    vc.items = items ?: @[];
    vc.anchorFrameInWindow = [sourceView convertRect:sourceView.bounds toView:host.view.window];
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [host presentViewController:vc animated:NO completion:nil];
}

@end

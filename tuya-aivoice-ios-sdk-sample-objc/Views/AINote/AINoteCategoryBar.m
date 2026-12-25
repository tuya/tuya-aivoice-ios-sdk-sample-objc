//
//  AINoteCategoryBar.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteCategoryBar.h"
#import "AINoteTheme.h"

@implementation AINoteCategoryItem

+ (instancetype)itemWithType:(AINoteCategoryType)type
                  categoryId:(NSString *)categoryId
                       title:(NSString *)title
                       count:(NSInteger)count {
    AINoteCategoryItem *item = [[AINoteCategoryItem alloc] init];
    item.type = type;
    item.categoryId = [categoryId copy];
    item.title = [title copy];
    item.count = count;
    item.isUserFolder = (type == AINoteCategoryTypeFolder);
    return item;
}

@end

@interface AINoteCategoryBar ()
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *stackView;
@property (nonatomic, copy) NSArray<AINoteCategoryItem *> *items;
@property (nonatomic, copy) NSString *selectedId;
@end

@implementation AINoteCategoryBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupUI];
    }
    return self;
}

- (void)setupUI {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.showsHorizontalScrollIndicator = NO;
    self.scrollView.alwaysBounceHorizontal = YES;
    self.scrollView.contentInset = UIEdgeInsetsMake(0, 16, 0, 16);
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.scrollView];

    self.stackView = [[UIStackView alloc] init];
    self.stackView.axis = UILayoutConstraintAxisHorizontal;
    self.stackView.alignment = UIStackViewAlignmentCenter;
    self.stackView.spacing = 8;
    self.stackView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.stackView];

    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.heightAnchor constraintEqualToConstant:40],

        [self.stackView.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor],
        [self.stackView.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor],
        [self.stackView.leadingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.leadingAnchor],
        [self.stackView.trailingAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.trailingAnchor],
        [self.stackView.heightAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.heightAnchor],
    ]];
}

- (void)updateWithItems:(NSArray<AINoteCategoryItem *> *)items selectedId:(NSString *)selectedId {
    self.items = [items copy];
    self.selectedId = [selectedId copy];

    for (UIView *sub in [self.stackView.arrangedSubviews copy]) {
        [self.stackView removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    for (NSUInteger i = 0; i < items.count; i++) {
        AINoteCategoryItem *item = items[i];
        BOOL selected = (item.type != AINoteCategoryTypeCreateFolder) && [item.categoryId isEqualToString:selectedId];
        UIButton *pill = [self makePillButtonForItem:item index:i selected:selected];
        [self.stackView addArrangedSubview:pill];
    }
}

- (UIButton *)makePillButtonForItem:(AINoteCategoryItem *)item index:(NSUInteger)index selected:(BOOL)selected {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.tag = (NSInteger)index;
    btn.layer.cornerRadius = 16;
    btn.layer.masksToBounds = YES;
    btn.contentEdgeInsets = UIEdgeInsetsMake(6, 12, 6, 12);
    btn.titleLabel.font = [UIFont systemFontOfSize:13 weight:selected ? UIFontWeightSemibold : UIFontWeightMedium];

    NSString *title = item.title;
    if (item.type != AINoteCategoryTypeCreateFolder && item.count > 0) {
        title = [NSString stringWithFormat:@"%@ %ld", item.title, (long)item.count];
    }
    [btn setTitle:title forState:UIControlStateNormal];

    if (item.type == AINoteCategoryTypeCreateFolder) {
        btn.backgroundColor = [AINoteTheme subtleSurfaceColor];
        [btn setTitleColor:[AINoteTheme primaryColor] forState:UIControlStateNormal];
        btn.layer.borderWidth = 1;
        btn.layer.borderColor = [AINoteTheme primaryBorderColor].CGColor;
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightBold];
        [btn setImage:[UIImage systemImageNamed:@"plus" withConfiguration:cfg] forState:UIControlStateNormal];
        btn.tintColor = [AINoteTheme primaryColor];
        btn.imageEdgeInsets = UIEdgeInsetsMake(0, -3, 0, 3);
    } else if (selected) {
        btn.backgroundColor = item.type == AINoteCategoryTypeRecycleBin
            ? [AINoteTheme dangerColor]
            : [AINoteTheme primaryColor];
        [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        btn.layer.borderWidth = 0;
    } else {
        btn.backgroundColor = [AINoteTheme cardBackgroundColor];
        [btn setTitleColor:item.type == AINoteCategoryTypeRecycleBin
            ? [AINoteTheme dangerColor]
            : [AINoteTheme textSecondaryColor]
                  forState:UIControlStateNormal];
        btn.layer.borderWidth = 0.5;
        btn.layer.borderColor = [AINoteTheme borderColor].CGColor;
    }

    if (item.type == AINoteCategoryTypeRecycleBin && !selected) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightMedium];
        [btn setImage:[UIImage systemImageNamed:@"trash" withConfiguration:cfg] forState:UIControlStateNormal];
        btn.tintColor = [AINoteTheme dangerColor];
        btn.imageEdgeInsets = UIEdgeInsetsMake(0, -3, 0, 3);
    }

    [btn addTarget:self action:@selector(handlePillTap:) forControlEvents:UIControlEventTouchUpInside];

    if (item.isUserFolder) {
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
        [btn addGestureRecognizer:lp];
    }

    return btn;
}

- (void)handlePillTap:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)self.items.count) { return; }
    AINoteCategoryItem *item = self.items[(NSUInteger)idx];
    if (self.onSelectItem) {
        self.onSelectItem(item);
    }
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) { return; }
    NSInteger idx = gesture.view.tag;
    if (idx < 0 || idx >= (NSInteger)self.items.count) { return; }
    AINoteCategoryItem *item = self.items[(NSUInteger)idx];
    if (item.isUserFolder && self.onLongPressFolder) {
        self.onLongPressFolder(item);
    }
}

@end

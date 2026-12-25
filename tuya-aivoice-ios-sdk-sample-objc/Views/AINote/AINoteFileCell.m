//
//  AINoteFileCell.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteFileCell.h"
#import "AINoteTheme.h"

@interface AINoteTagFlowView : UIView
- (void)configureWithTags:(NSArray<NSString *> *)tags;
@property (nonatomic, copy) NSArray<NSString *> *tags;
@property (nonatomic, strong) NSMutableArray<UILabel *> *tagLabels;
@property (nonatomic, strong) NSLayoutConstraint *heightConstraint;
@property (nonatomic, assign) CGFloat lastLayoutWidth;
@end

@implementation AINoteTagFlowView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _tagLabels = [NSMutableArray array];
        _heightConstraint = [self.heightAnchor constraintEqualToConstant:0];
        _heightConstraint.active = YES;
    }
    return self;
}

- (void)configureWithTags:(NSArray<NSString *> *)tags {
    _tags = [tags copy];
    for (UILabel *label in self.tagLabels) {
        [label removeFromSuperview];
    }
    [self.tagLabels removeAllObjects];

    UIColor *bg = [UIColor colorWithRed:0xF2/255.0 green:0xF4/255.0 blue:0xF7/255.0 alpha:1.0];
    UIColor *fg = [UIColor colorWithRed:0x5B/255.0 green:0x64/255.0 blue:0x72/255.0 alpha:1.0];

    for (NSString *tag in tags) {
        UILabel *lbl = [[UILabel alloc] init];
        lbl.text = tag;
        lbl.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
        lbl.textColor = fg;
        lbl.backgroundColor = bg;
        lbl.textAlignment = NSTextAlignmentCenter;
        lbl.layer.cornerRadius = 6;
        lbl.layer.masksToBounds = YES;
        [self addSubview:lbl];
        [self.tagLabels addObject:lbl];
    }

    self.lastLayoutWidth = -1;
    [self setNeedsLayout];
    [self layoutIfNeeded];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat maxWidth = CGRectGetWidth(self.bounds);
    if (self.tagLabels.count == 0 || maxWidth <= 0) {
        if (fabs(self.heightConstraint.constant) > 0.5) {
            self.heightConstraint.constant = 0;
        }
        return;
    }

    CGFloat hPad = 8.0;
    CGFloat itemH = 22.0;
    CGFloat hGap = 7.0;
    CGFloat vGap = 6.0;
    CGFloat x = 0;
    CGFloat y = 0;

    for (UILabel *lbl in self.tagLabels) {
        CGSize textSize = [lbl.text sizeWithAttributes:@{NSFontAttributeName: lbl.font}];
        CGFloat w = MIN(maxWidth, ceil(textSize.width) + hPad * 2);
        if (x > 0 && x + w > maxWidth) {
            x = 0;
            y += itemH + vGap;
        }
        lbl.frame = CGRectMake(x, y, w, itemH);
        x += w + hGap;
    }

    CGFloat totalH = y + itemH;
    if (fabs(self.heightConstraint.constant - totalH) > 0.5) {
        self.heightConstraint.constant = totalH;
    }
    self.lastLayoutWidth = maxWidth;
}

@end

@interface AINoteFileCell ()
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIImageView *selectIconView;
@property (nonatomic, strong) NSLayoutConstraint *selectWidthConstraint;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *unreadDot;
@property (nonatomic, strong) UILabel *dateTimeLabel;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) UIImageView *sourceIconView;
@property (nonatomic, strong) UIImageView *cloudIconView;
@property (nonatomic, strong) UILabel *snippetLabel;
@property (nonatomic, strong) AINoteTagFlowView *tagFlowView;
@property (nonatomic, strong) UILabel *recycleBadgeLabel;
@end

@implementation AINoteFileCell

+ (NSString *)reuseIdentifier {
    return @"AINoteFileCell";
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        [self setupUI];
    }
    return self;
}

- (void)setupUI {
    self.backgroundColor = UIColor.clearColor;
    self.contentView.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;

    self.cardView = [[UIView alloc] init];
    self.cardView.backgroundColor = UIColor.whiteColor;
    self.cardView.layer.cornerRadius = 16;
    self.cardView.layer.shadowColor = UIColor.blackColor.CGColor;
    self.cardView.layer.shadowOpacity = 0.03;
    self.cardView.layer.shadowOffset = CGSizeMake(0, 2);
    self.cardView.layer.shadowRadius = 8;
    self.cardView.layer.masksToBounds = NO;
    self.cardView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:self.cardView];

    self.selectIconView = [[UIImageView alloc] init];
    self.selectIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.selectIconView.translatesAutoresizingMaskIntoConstraints = NO;

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    self.titleLabel.numberOfLines = 1;
    self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.unreadDot = [[UIView alloc] init];
    self.unreadDot.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0x3D/255.0 blue:0x2F/255.0 alpha:1.0];
    self.unreadDot.layer.cornerRadius = 4.0;
    self.unreadDot.translatesAutoresizingMaskIntoConstraints = NO;

    UIColor *metaColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];

    self.dateTimeLabel = [[UILabel alloc] init];
    self.dateTimeLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
    self.dateTimeLabel.textColor = metaColor;
    self.dateTimeLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.durationLabel = [[UILabel alloc] init];
    self.durationLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
    self.durationLabel.textColor = metaColor;
    self.durationLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.sourceIconView = [[UIImageView alloc] init];
    self.sourceIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.sourceIconView.tintColor = metaColor;
    self.sourceIconView.translatesAutoresizingMaskIntoConstraints = NO;

    self.cloudIconView = [[UIImageView alloc] init];
    self.cloudIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.cloudIconView.tintColor = metaColor;
    self.cloudIconView.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *metaStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.dateTimeLabel, self.durationLabel, self.sourceIconView, self.cloudIconView
    ]];
    metaStack.axis = UILayoutConstraintAxisHorizontal;
    metaStack.alignment = UIStackViewAlignmentCenter;
    metaStack.spacing = 10;
    metaStack.translatesAutoresizingMaskIntoConstraints = NO;

    self.snippetLabel = [[UILabel alloc] init];
    self.snippetLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    self.snippetLabel.textColor = [AINoteTheme textSecondaryColor];
    self.snippetLabel.numberOfLines = 2;
    self.snippetLabel.hidden = YES;
    self.snippetLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.tagFlowView = [[AINoteTagFlowView alloc] init];
    self.tagFlowView.hidden = YES;
    self.tagFlowView.translatesAutoresizingMaskIntoConstraints = NO;

    self.recycleBadgeLabel = [[UILabel alloc] init];
    self.recycleBadgeLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    self.recycleBadgeLabel.textColor = [AINoteTheme dangerColor];
    self.recycleBadgeLabel.backgroundColor = [AINoteTheme dangerSoftBgColor];
    self.recycleBadgeLabel.layer.cornerRadius = 6;
    self.recycleBadgeLabel.layer.masksToBounds = YES;
    self.recycleBadgeLabel.hidden = YES;
    self.recycleBadgeLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *bodyStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.titleLabel, metaStack, self.snippetLabel, self.tagFlowView, self.recycleBadgeLabel
    ]];
    bodyStack.axis = UILayoutConstraintAxisVertical;
    bodyStack.alignment = UIStackViewAlignmentLeading;
    bodyStack.spacing = 8;
    bodyStack.translatesAutoresizingMaskIntoConstraints = NO;
    [bodyStack setCustomSpacing:10 afterView:metaStack];

    [self.cardView addSubview:self.selectIconView];
    [self.cardView addSubview:bodyStack];
    [self.cardView addSubview:self.unreadDot];

    self.selectWidthConstraint = [self.selectIconView.widthAnchor constraintEqualToConstant:0];

    [NSLayoutConstraint activateConstraints:@[
        [self.cardView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5.5],
        [self.cardView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5.5],
        [self.cardView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
        [self.cardView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],

        [self.selectIconView.leadingAnchor constraintEqualToAnchor:self.cardView.leadingAnchor constant:14],
        [self.selectIconView.centerYAnchor constraintEqualToAnchor:self.cardView.centerYAnchor],
        self.selectWidthConstraint,
        [self.selectIconView.heightAnchor constraintEqualToConstant:22],

        [self.unreadDot.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:14],
        [self.unreadDot.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-14],
        [self.unreadDot.widthAnchor constraintEqualToConstant:8],
        [self.unreadDot.heightAnchor constraintEqualToConstant:8],

        [bodyStack.topAnchor constraintEqualToAnchor:self.cardView.topAnchor constant:16],
        [bodyStack.bottomAnchor constraintEqualToAnchor:self.cardView.bottomAnchor constant:-16],
        [bodyStack.leadingAnchor constraintEqualToAnchor:self.selectIconView.trailingAnchor constant:6],
        [bodyStack.trailingAnchor constraintEqualToAnchor:self.cardView.trailingAnchor constant:-16],

        [self.titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.unreadDot.leadingAnchor constant:-10],
        [self.tagFlowView.widthAnchor constraintEqualToAnchor:bodyStack.widthAnchor],
        [self.snippetLabel.widthAnchor constraintEqualToAnchor:bodyStack.widthAnchor],

        [self.sourceIconView.widthAnchor constraintEqualToConstant:15],
        [self.sourceIconView.heightAnchor constraintEqualToConstant:15],
        [self.cloudIconView.widthAnchor constraintEqualToConstant:16],
        [self.cloudIconView.heightAnchor constraintEqualToConstant:16],
    ]];
}

- (void)configureWithFile:(ThingAudioRecordFile *)file
             recycleMode:(BOOL)recycleMode
            selectionMode:(BOOL)selectionMode
                 selected:(BOOL)isSelected
            searchSnippet:(nullable NSString *)searchSnippet {
    self.selectWidthConstraint.constant = selectionMode ? 28 : 0;
    self.selectIconView.hidden = !selectionMode;
    if (selectionMode) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
        NSString *imgName = isSelected ? @"checkmark.circle.fill" : @"circle";
        self.selectIconView.image = [UIImage systemImageNamed:imgName withConfiguration:cfg];
        self.selectIconView.tintColor = isSelected ? [AINoteTheme primaryColor] : [AINoteTheme textDisabledColor];
    }

    self.cardView.layer.borderWidth = (selectionMode && isSelected) ? 1.5 : 0;
    self.cardView.layer.borderColor = (selectionMode && isSelected)
        ? [AINoteTheme primaryColor].CGColor
        : UIColor.clearColor.CGColor;

    self.titleLabel.text = file.name.length > 0 ? file.name : @"未命名录音";
    self.unreadDot.hidden = recycleMode || (file.visit != 0 && file.visit != 2);

    self.dateTimeLabel.text = [AINoteTheme formatFullDateTimeTimestamp:file.recordTime];
    self.durationLabel.text = [AINoteTheme formatCompactDurationMs:file.duration];

    // Minimal outline source icon matching latest mini-app card style
    UIColor *metaColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightRegular];
    NSString *srcTitle = [AINoteTheme sourceTitleForFile:file];
    NSString *srcSymbol = @"iphone";
    if ([srcTitle isEqualToString:@"耳机"]) {
        srcSymbol = @"headphones";
    } else if ([srcTitle isEqualToString:@"录音卡"]) {
        srcSymbol = @"rectangle.portrait";
    } else if ([srcTitle isEqualToString:@"导入"]) {
        srcSymbol = @"square.and.arrow.down";
    } else if ([srcTitle isEqualToString:@"PC"]) {
        srcSymbol = @"desktopcomputer";
    } else if ([srcTitle isEqualToString:@"通话"]) {
        srcSymbol = @"phone";
    } else if ([srcTitle isEqualToString:@"合并"]) {
        srcSymbol = @"rectangle.stack";
    }
    self.sourceIconView.image = [UIImage systemImageNamed:srcSymbol withConfiguration:iconCfg];
    self.sourceIconView.tintColor = metaColor;

    // Cloud status icon (outline style for synced, colored for uploading/error)
    NSString *cloudSymbol = @"cloud";
    UIColor *cloudTint = metaColor;
    if (file.cloudSyncStatus == 5) {
        cloudSymbol = @"icloud.and.arrow.up";
        cloudTint = [AINoteTheme primaryColor];
    } else if (file.cloudSyncStatus == 15) {
        cloudSymbol = @"icloud.and.arrow.down";
        cloudTint = [AINoteTheme primaryColor];
    } else if (file.cloudSyncStatus == -10 || file.cloudSyncStatus == -20) {
        cloudSymbol = @"exclamationmark.icloud";
        cloudTint = [AINoteTheme dangerColor];
    }
    self.cloudIconView.image = [UIImage systemImageNamed:cloudSymbol withConfiguration:iconCfg];
    self.cloudIconView.tintColor = cloudTint;
    self.cloudIconView.hidden = !(file.isFromCloud || file.status == 2 || file.cloudSyncStatus != 0);

    if (searchSnippet.length > 0) {
        self.snippetLabel.hidden = NO;
        self.snippetLabel.text = searchSnippet;
    } else {
        self.snippetLabel.hidden = YES;
        self.snippetLabel.text = nil;
    }

    if (recycleMode) {
        self.tagFlowView.hidden = YES;
        [self.tagFlowView configureWithTags:@[]];
        self.recycleBadgeLabel.hidden = NO;
        self.recycleBadgeLabel.text = [NSString stringWithFormat:@"  %@  ", [AINoteTheme formatRecycleRemainFromExpireAt:file.recycleExpireAt]];
    } else {
        self.recycleBadgeLabel.hidden = YES;
        NSArray<NSString *> *tags = [AINoteTheme parseTagsJSON:file.tags];
        if (tags.count > 0) {
            self.tagFlowView.hidden = NO;
            [self.tagFlowView configureWithTags:tags];
        } else {
            self.tagFlowView.hidden = YES;
            [self.tagFlowView configureWithTags:@[]];
        }
    }
}

@end

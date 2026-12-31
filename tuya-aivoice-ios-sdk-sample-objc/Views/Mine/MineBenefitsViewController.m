//
//  MineBenefitsViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity Benefits Service screen aligned with AI Note mini-app (pkgShop):
//  - Clean off-white canvas with white rounded benefit cards & solid blue progress bars.
//  - Exact card title, unlimited, expiry, 3-day-precision, floor-minute, and visibility rules
//    matching `src/pages/home/util.ts`.
//  - "查看全部 >" opens MineAllBenefitsViewController (Valid + Expired sections).
//  - Transcription & deduction records stay inside the dedicated MineUsageHistoryViewController
//    ("消耗历史"), grouped by date with a right-bar "规则" bottom sheet matching DeductRulesPopup.
//

#import "MineBenefitsViewController.h"
#import "AINativeTheme.h"
#import "DeviceService.h"
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>

#pragma mark - Mini-App Aligned Benefit Rules (src/pages/home/util.ts)

static inline UIColor *mbf_bgColor(void) {
    return [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF9/255.0 alpha:1.0];
}
static inline UIColor *mbf_inkColor(void) {
    return [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
}
static inline UIColor *mbf_mutedColor(void) {
    return [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
}
static inline UIColor *mbf_blueColor(void) {
    return [UIColor colorWithRed:0x3B/255.0 green:0x82/255.0 blue:0xF6/255.0 alpha:1.0];
}

static BOOL mbf_isPointsCard(ThingAudioBenefitCard *card) {
    if ([card isPointsCard]) { return YES; }
    NSString *scope = card.scope.lowercaseString ?: @"";
    return ([card.cardType isEqualToString:@"points"] || [scope isEqualToString:@"heything"]);
}

static BOOL mbf_isUnlimitedCard(ThingAudioBenefitCard *card) {
    if (mbf_isPointsCard(card)) { return NO; }
    return ([card.scope isEqualToString:@"device"] &&
            ([card.type isEqualToString:@"day"] || [card.type isEqualToString:@"day_locked"]));
}

static BOOL mbf_isLimitedCard(ThingAudioBenefitCard *card) {
    return ([card.type isEqualToString:@"day_locked"] || [card.type isEqualToString:@"usage_locked"]);
}

static long long mbf_remainingDays(long long timeValueMs) {
    if (timeValueMs == -1) { return -1; }
    if (timeValueMs <= 0) { return 0; }
    NSTimeInterval nowMs = [[NSDate date] timeIntervalSince1970] * 1000.0;
    double diffMs = (double)timeValueMs - nowMs;
    if (diffMs <= 0) { return 0; }
    return (long long)ceil(diffMs / (24.0 * 3600.0 * 1000.0));
}

static BOOL mbf_isExpiredCard(ThingAudioBenefitCard *card) {
    if (card.timeValue == -1) { return NO; }
    return (mbf_remainingDays(card.timeValue) <= 0);
}

static BOOL mbf_isShowInHome(ThingAudioBenefitCard *card) {
    if ([card.scope isEqualToString:@"device"]) { return YES; }
    BOOL isMallOrPoints = ([card.scope isEqualToString:@"mall"] || mbf_isPointsCard(card));
    return (isMallOrPoints && !mbf_isExpiredCard(card) && card.left > 0);
}

static NSString *mbf_titleForCard(ThingAudioBenefitCard *card) {
    if (mbf_isPointsCard(card)) { return @"AI积分"; }
    NSString *deviceName = [card.deviceName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    if ([deviceName isEqualToString:@"first_time_"]) { return @"新人赠送"; }
    if (deviceName.length > 0 && [card.scope isEqualToString:@"device"]) { return deviceName; }
    if ([card.scope isEqualToString:@"mall"] && [card.vasType isEqualToString:@"cycle"]) {
        if ([card.subscriptionPeriod isEqualToString:@"year"]) { return @"年订阅套餐"; }
        if ([card.subscriptionPeriod isEqualToString:@"month"]) { return @"月订阅套餐"; }
        return @"订阅套餐";
    }
    if ([card.scope isEqualToString:@"mall"] && [card.vasType isEqualToString:@"single"]) {
        return @"时长加油包";
    }
    return deviceName.length > 0 ? deviceName : @"通用";
}

static NSString *mbf_dateLabelForCard(ThingAudioBenefitCard *card, BOOL isPoints) {
    if (isPoints) {
        if ([card.timeType isEqualToString:@"refresh"]) { return @"刷新时间"; }
        if ([card.timeType isEqualToString:@"renew"]) { return @"续期时间"; }
        return @"过期时间";
    }
    return [card.vasType isEqualToString:@"cycle"] ? @"刷新时间" : @"过期时间";
}

static NSString *mbf_dateTextForCard(ThingAudioBenefitCard *card) {
    if (card.timeValue == -1) { return @"长期有效"; }
    if (card.timeValue <= 0) { return @"长期有效"; }
    BOOL isPoints = mbf_isPointsCard(card);
    long long remainingDays = mbf_remainingDays(card.timeValue);
    BOOL isExpired = (remainingDays <= 0);
    NSString *label = isExpired ? @"过期时间" : mbf_dateLabelForCard(card, isPoints);

    NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
    double effectiveMs = (double)card.timeValue;
    if (remainingDays > 0 && remainingDays <= 3) {
        fmt.dateFormat = @"yyyy/MM/dd HH:mm:ss";
    } else {
        if ([card.vasType isEqualToString:@"cycle"]) {
            effectiveMs += 1000.0;
        }
        fmt.dateFormat = @"yyyy/MM/dd";
    }
    NSString *dateStr = [fmt stringFromDate:[NSDate dateWithTimeIntervalSince1970:effectiveMs / 1000.0]];
    return [NSString stringWithFormat:@"%@ %@", label, dateStr];
}

static NSString *mbf_bottomLeftTextForCard(ThingAudioBenefitCard *card) {
    BOOL isPoints = mbf_isPointsCard(card);
    if (isPoints) {
        double usedVal = MAX(0, card.used);
        return [NSString stringWithFormat:@"已用%.0f积分", usedVal];
    }
    if (mbf_isUnlimitedCard(card)) { return @"不限时长"; }
    long long totalMin = (long long)floor(MAX(0, card.total) / 60.0);
    if ([card.vasType isEqualToString:@"cycle"]) {
        return [NSString stringWithFormat:@"%lld 分钟/月", totalMin];
    }
    return [NSString stringWithFormat:@"总时长 %lld 分钟", totalMin];
}

static float mbf_progressForCard(ThingAudioBenefitCard *card) {
    if (mbf_isUnlimitedCard(card)) { return 1.0f; }
    if (card.total <= 0) { return 0.0f; }
    return (float)MAX(0.0, MIN(1.0, card.left / card.total));
}

static NSString *mbf_bizLabel(NSString * _Nullable bizType) {
    if ([bizType isEqualToString:@"transcribe"]) { return @"转写"; }
    if ([bizType isEqualToString:@"summary"]) { return @"总结"; }
    if ([bizType isEqualToString:@"realtime_translate"]) { return @"实时翻译"; }
    if ([bizType isEqualToString:@"interpretation"]) { return @"同声传译"; }
    if ([bizType isEqualToString:@"text_translate"]) { return @"文本翻译"; }
    return bizType.length > 0 ? bizType : @"AI 服务";
}

static NSString *mbf_formatDeductAmount(ThingAudioUsageDetailItem *item) {
    if ([item.deductType isEqualToString:@"points"]) {
        double pts = fabs(item.amount);
        return [NSString stringWithFormat:@"%.0f 积分", pts];
    }
    long long totalSec = (long long)llround(fabs(item.amount));
    if (totalSec <= 0) { return @"0秒"; }
    long long hours = totalSec / 3600;
    long long mins = (totalSec % 3600) / 60;
    long long secs = totalSec % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%lld小时%lld分", hours, mins];
    }
    if (mins > 0) {
        return secs > 0
            ? [NSString stringWithFormat:@"%lld分%lld秒", mins, secs]
            : [NSString stringWithFormat:@"%lld分钟", mins];
    }
    return [NSString stringWithFormat:@"%lld秒", secs];
}

static NSString *mbf_formatRuleRate(ThingAudioPointsRuleItem * _Nullable rule) {
    if (!rule) { return @""; }
    if (rule.rateDesc.length > 0) {
        return [rule.rateDesc stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    }
    if (rule.rate && rule.unit.length > 0) {
        if ([rule.unit isEqualToString:@"points_per_minute"]) {
            return [NSString stringWithFormat:@"%@ 积分/分钟", rule.rate];
        }
        if ([rule.unit isEqualToString:@"points_per_hour"]) {
            return [NSString stringWithFormat:@"%@ 积分/小时", rule.rate];
        }
        if ([rule.unit isEqualToString:@"points_per_half_hour"]) {
            return [NSString stringWithFormat:@"%@ 积分/半小时", rule.rate];
        }
        if ([rule.unit isEqualToString:@"points_per_1000_chars"]) {
            return [NSString stringWithFormat:@"%@ 积分/千字", rule.rate];
        }
        return [NSString stringWithFormat:@"%@/%@", rule.rate, rule.unit];
    }
    return @"";
}

#pragma mark - White Benefit Card Cell (Matches Mini-App Screenshot 1)

@interface MineBenefitWhiteCardCell : UITableViewCell
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *statusBadge;
@property (nonatomic, strong) UILabel *valueLabel;
@property (nonatomic, strong) UILabel *unitLabel;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *bottomLeftLabel;
@property (nonatomic, strong) UILabel *bottomRightLabel;
- (void)configureWithCard:(ThingAudioBenefitCard *)card;
@end

@implementation MineBenefitWhiteCardCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = UIColor.clearColor;
        self.contentView.backgroundColor = UIColor.clearColor;

        _cardView = [[UIView alloc] init];
        _cardView.backgroundColor = UIColor.whiteColor;
        _cardView.layer.cornerRadius = 16;
        _cardView.layer.cornerCurve = kCACornerCurveContinuous;
        _cardView.layer.shadowColor = UIColor.blackColor.CGColor;
        _cardView.layer.shadowOpacity = 0.025;
        _cardView.layer.shadowOffset = CGSizeMake(0, 2);
        _cardView.layer.shadowRadius = 8;
        _cardView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_cardView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        _titleLabel.textColor = mbf_inkColor();
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_titleLabel];

        _statusBadge = [[UILabel alloc] init];
        _statusBadge.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        _statusBadge.textAlignment = NSTextAlignmentCenter;
        _statusBadge.layer.cornerRadius = 11;
        _statusBadge.layer.masksToBounds = YES;
        _statusBadge.hidden = YES;
        _statusBadge.translatesAutoresizingMaskIntoConstraints = NO;
        [_statusBadge setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_statusBadge setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_cardView addSubview:_statusBadge];

        _valueLabel = [[UILabel alloc] init];
        _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:26 weight:UIFontWeightBold];
        _valueLabel.textColor = mbf_inkColor();
        _valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_valueLabel];

        _unitLabel = [[UILabel alloc] init];
        _unitLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
        _unitLabel.textColor = mbf_mutedColor();
        _unitLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_unitLabel];

        _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _progressView.trackTintColor = [UIColor colorWithRed:0xEA/255.0 green:0xF0/255.0 blue:0xFC/255.0 alpha:1.0];
        _progressView.progressTintColor = mbf_blueColor();
        _progressView.layer.cornerRadius = 3;
        _progressView.clipsToBounds = YES;
        _progressView.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_progressView];

        _bottomLeftLabel = [[UILabel alloc] init];
        _bottomLeftLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        _bottomLeftLabel.textColor = mbf_mutedColor();
        [_bottomLeftLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
        _bottomLeftLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_bottomLeftLabel];

        _bottomRightLabel = [[UILabel alloc] init];
        _bottomRightLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        _bottomRightLabel.textColor = mbf_mutedColor();
        _bottomRightLabel.textAlignment = NSTextAlignmentRight;
        [_bottomRightLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
        _bottomRightLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_bottomRightLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_cardView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:6],
            [_cardView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6],
            [_cardView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_cardView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],

            [_titleLabel.topAnchor constraintEqualToAnchor:_cardView.topAnchor constant:16],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:_cardView.leadingAnchor constant:16],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_statusBadge.leadingAnchor constant:-10],

            [_statusBadge.centerYAnchor constraintEqualToAnchor:_titleLabel.centerYAnchor],
            [_statusBadge.trailingAnchor constraintEqualToAnchor:_cardView.trailingAnchor constant:-16],
            [_statusBadge.heightAnchor constraintEqualToConstant:22],
            [_statusBadge.widthAnchor constraintGreaterThanOrEqualToConstant:54],

            [_valueLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:6],
            [_valueLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],

            [_unitLabel.lastBaselineAnchor constraintEqualToAnchor:_valueLabel.lastBaselineAnchor constant:-2],
            [_unitLabel.leadingAnchor constraintEqualToAnchor:_valueLabel.trailingAnchor constant:3],

            [_progressView.topAnchor constraintEqualToAnchor:_valueLabel.bottomAnchor constant:10],
            [_progressView.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_progressView.trailingAnchor constraintEqualToAnchor:_cardView.trailingAnchor constant:-16],
            [_progressView.heightAnchor constraintEqualToConstant:6],

            [_bottomLeftLabel.topAnchor constraintEqualToAnchor:_progressView.bottomAnchor constant:8],
            [_bottomLeftLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_bottomLeftLabel.bottomAnchor constraintEqualToAnchor:_cardView.bottomAnchor constant:-14],

            [_bottomRightLabel.centerYAnchor constraintEqualToAnchor:_bottomLeftLabel.centerYAnchor],
            [_bottomRightLabel.trailingAnchor constraintEqualToAnchor:_cardView.trailingAnchor constant:-16],
            [_bottomRightLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_bottomLeftLabel.trailingAnchor constant:8],
        ]];
    }
    return self;
}

- (void)configureWithCard:(ThingAudioBenefitCard *)card {
    BOOL isPoints = mbf_isPointsCard(card);
    BOOL isUnlimited = mbf_isUnlimitedCard(card);
    BOOL isExpired = mbf_isExpiredCard(card);
    BOOL isLimited = mbf_isLimitedCard(card);

    self.titleLabel.text = mbf_titleForCard(card);

    if (isExpired) {
        self.statusBadge.hidden = NO;
        self.statusBadge.text = @"  已过期  ";
        self.statusBadge.backgroundColor = [UIColor colorWithRed:0xEE/255.0 green:0xF0/255.0 blue:0xF3/255.0 alpha:1.0];
        self.statusBadge.textColor = mbf_mutedColor();
    } else if (isLimited) {
        self.statusBadge.hidden = NO;
        self.statusBadge.text = @"  服务受限  ";
        self.statusBadge.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF1/255.0 blue:0xE6/255.0 alpha:1.0];
        self.statusBadge.textColor = [UIColor colorWithRed:0xC2/255.0 green:0x59/255.0 blue:0x0A/255.0 alpha:1.0];
    } else {
        self.statusBadge.hidden = YES;
    }

    if (isUnlimited) {
        self.valueLabel.text = @"∞";
        self.unitLabel.text = @"";
    } else if (isPoints) {
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, card.left)];
        self.unitLabel.text = [NSString stringWithFormat:@"/%.0f", MAX(0, card.total)];
    } else {
        long long leftMin = (long long)floor(MAX(0, card.left) / 60.0);
        self.valueLabel.text = [NSString stringWithFormat:@"%lld", leftMin];
        self.unitLabel.text = @" 分钟";
    }

    self.progressView.progress = mbf_progressForCard(card);
    self.bottomLeftLabel.text = mbf_bottomLeftTextForCard(card);
    self.bottomRightLabel.text = mbf_dateTextForCard(card);
}

@end

#pragma mark - Usage History Controller ("消耗历史" — Matches Screenshot 2)

@interface MineUsageDayGroup : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSArray<ThingAudioUsageDetailItem *> *items;
@end
@implementation MineUsageDayGroup
@end

@interface MineUsageHistoryViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy, nullable) NSString *ownerId;
@property (nonatomic, copy) NSArray<ThingAudioPointsRuleItem *> *prefetchedRules;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, copy) NSArray<MineUsageDayGroup *> *groups;
@property (nonatomic, copy) NSArray<ThingAudioPointsRuleItem *> *rules;
@end

@implementation MineUsageHistoryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"消耗历史";
    self.view.backgroundColor = UIColor.whiteColor;
    self.groups = @[];
    self.rules = self.prefetchedRules ?: @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"规则"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(showRulesSheet)];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.whiteColor;
    self.tableView.separatorColor = [UIColor colorWithRed:0xF1/255.0 green:0xF3/255.0 blue:0xF6/255.0 alpha:1.0];
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 20, 0, 20);
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.tableFooterView = [UIView new];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadData) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = self.refreshControl;

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self loadData];
}

- (void)loadData {
    __weak typeof(self) weakSelf = self;
    ThingAudioBenefitsManager *mgr = [ThingAudioBenefitsManager sharedInstance];

    void (^fetchWithOwner)(NSString *) = ^(NSString *oid) {
        if (oid.length == 0) {
            [weakSelf.refreshControl endRefreshing];
            [weakSelf.tableView reloadData];
            return;
        }
        [mgr getUsageDetailsWithOwnerId:oid offset:0 limit:100 success:^(NSArray<ThingAudioUsageDetailItem *> *items) {
            weakSelf.groups = [weakSelf groupItemsByDate:items ?: @[]];
            [weakSelf.refreshControl endRefreshing];
            [weakSelf.tableView reloadData];
        } failure:^(NSError *error) {
            (void)error;
            [weakSelf.refreshControl endRefreshing];
            [weakSelf.tableView reloadData];
        }];
    };

    if (self.ownerId.length > 0) {
        fetchWithOwner(self.ownerId);
    } else {
        [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
            (void)error;
            NSString *oid = homeId > 0 ? [NSString stringWithFormat:@"%lld", homeId] : @"";
            weakSelf.ownerId = oid;
            fetchWithOwner(oid);
        }];
    }

    if (self.rules.count == 0) {
        NSString *lang = [NSLocale preferredLanguages].firstObject ?: @"zh";
        [mgr getPointsRulesWithLanguage:lang success:^(NSArray<ThingAudioPointsRuleItem *> *rules) {
            weakSelf.rules = rules ?: @[];
        } failure:nil];
    }
}

- (NSArray<MineUsageDayGroup *> *)groupItemsByDate:(NSArray<ThingAudioUsageDetailItem *> *)items {
    NSArray<ThingAudioUsageDetailItem *> *sorted = [items sortedArrayUsingComparator:^NSComparisonResult(ThingAudioUsageDetailItem *a, ThingAudioUsageDetailItem *b) {
        if (a.purchaseTime == b.purchaseTime) { return NSOrderedSame; }
        return (a.purchaseTime > b.purchaseTime) ? NSOrderedAscending : NSOrderedDescending;
    }];

    NSDateFormatter *keyFmt = [[NSDateFormatter alloc] init];
    keyFmt.dateFormat = @"yyyy-MM-dd";
    NSDateFormatter *titleFmt = [[NSDateFormatter alloc] init];
    titleFmt.dateFormat = @"yyyy/MM/dd";
    NSString *todayKey = [keyFmt stringFromDate:[NSDate date]];
    NSString *yesterdayKey = [keyFmt stringFromDate:[NSDate dateWithTimeIntervalSinceNow:-86400]];

    NSMutableArray<NSString *> *order = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray<ThingAudioUsageDetailItem *> *> *buckets = [NSMutableDictionary dictionary];
    for (ThingAudioUsageDetailItem *it in sorted) {
        NSDate *d = [NSDate dateWithTimeIntervalSince1970:it.purchaseTime / 1000.0];
        NSString *k = [keyFmt stringFromDate:d];
        if (!buckets[k]) {
            buckets[k] = [NSMutableArray array];
            [order addObject:k];
        }
        [buckets[k] addObject:it];
    }

    NSMutableArray<MineUsageDayGroup *> *result = [NSMutableArray arrayWithCapacity:order.count];
    for (NSString *k in order) {
        MineUsageDayGroup *g = [[MineUsageDayGroup alloc] init];
        if ([k isEqualToString:todayKey]) {
            g.title = @"今天";
        } else if ([k isEqualToString:yesterdayKey]) {
            g.title = @"昨天";
        } else {
            NSDate *d = [keyFmt dateFromString:k];
            g.title = d ? [titleFmt stringFromDate:d] : k;
        }
        g.items = [buckets[k] copy];
        [result addObject:g];
    }
    return [result copy];
}

- (void)showRulesSheet {
    NSMutableDictionary<NSString *, ThingAudioPointsRuleItem *> *map = [NSMutableDictionary dictionary];
    for (ThingAudioPointsRuleItem *r in self.rules) {
        if (r.bizType.length > 0) { map[r.bizType] = r; }
    }
    NSArray<NSString *> *order = @[@"transcribe", @"summary", @"realtime_translate", @"text_translate"];
    NSMutableString *msg = [NSMutableString string];
    for (NSString *biz in order) {
        ThingAudioPointsRuleItem *r = map[biz];
        if (!r && ![biz isEqualToString:@"summary"]) { continue; }
        NSString *title = mbf_bizLabel(biz);
        NSString *rate = mbf_formatRuleRate(r);
        if ([biz isEqualToString:@"summary"]) {
            NSString *desc = rate.length > 0 ? [NSString stringWithFormat:@"重新生成：%@", rate] : @"首次总结免费";
            [msg appendFormat:@"• %@（%@）\n", title, desc];
        } else if ([biz isEqualToString:@"realtime_translate"]) {
            NSString *siRate = mbf_formatRuleRate(map[@"interpretation"]);
            if (rate.length > 0 && siRate.length > 0) {
                [msg appendFormat:@"• %@：%@（同传：%@）\n", title, rate, siRate];
            } else if (rate.length > 0) {
                [msg appendFormat:@"• %@：%@\n", title, rate];
            } else if (siRate.length > 0) {
                [msg appendFormat:@"• 同声传译：%@\n", siRate];
            }
        } else if (rate.length > 0) {
            [msg appendFormat:@"• %@：%@\n", title, rate];
        }
    }
    if (msg.length == 0) {
        [msg appendString:@"暂无积分消耗规则数据"];
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"消耗规则"
                                                                   message:[msg stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return MAX(1, (NSInteger)self.groups.count);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.groups.count == 0) { return 1; }
    return (NSInteger)self.groups[section].items.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return self.groups.count == 0 ? 0.01 : 34;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (self.groups.count == 0) { return nil; }
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 34)];
    hdr.backgroundColor = UIColor.whiteColor;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = self.groups[section].title;
    lbl.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    lbl.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    [hdr addSubview:lbl];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor constant:20],
        [lbl.bottomAnchor constraintEqualToAnchor:hdr.bottomAnchor constant:-4],
    ]];
    return hdr;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.groups.count == 0 ? 220 : 62;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.groups.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"EmptyUsage"];
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        empty.textLabel.text = @"暂无消耗记录";
        empty.textLabel.textColor = mbf_mutedColor();
        empty.textLabel.textAlignment = NSTextAlignmentCenter;
        empty.textLabel.font = [UIFont systemFontOfSize:14];
        return empty;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"UsageRow"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"UsageRow"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UILabel *amountLbl = [[UILabel alloc] init];
        amountLbl.font = [UIFont monospacedDigitSystemFontOfSize:15.5 weight:UIFontWeightMedium];
        amountLbl.textColor = mbf_inkColor();
        amountLbl.tag = 201;
        cell.accessoryView = amountLbl;
    }
    ThingAudioUsageDetailItem *item = self.groups[indexPath.section].items[indexPath.row];
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:item.purchaseTime / 1000.0];
    NSDateFormatter *timeFmt = [[NSDateFormatter alloc] init];
    timeFmt.dateFormat = @"HH:mm";

    cell.textLabel.text = mbf_bizLabel(item.bizType);
    cell.textLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    cell.textLabel.textColor = mbf_inkColor();
    cell.detailTextLabel.text = [timeFmt stringFromDate:date];
    cell.detailTextLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightRegular];
    cell.detailTextLabel.textColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];

    UILabel *amountLbl = (UILabel *)cell.accessoryView;
    amountLbl.text = mbf_formatDeductAmount(item);
    [amountLbl sizeToFit];
    return cell;
}

@end

#pragma mark - All Benefits Controller ("查看全部" — Valid + Expired Sections)

@interface MineAllBenefitsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSArray<ThingAudioBenefitCard *> *validCards;
@property (nonatomic, copy) NSArray<ThingAudioBenefitCard *> *expiredCards;
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation MineAllBenefitsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"激活的权益";
    self.view.backgroundColor = mbf_bgColor();

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    self.tableView.backgroundColor = mbf_bgColor();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 148;
    self.tableView.contentInset = UIEdgeInsetsMake(6, 0, 24, 0);
    [self.tableView registerClass:[MineBenefitWhiteCardCell class] forCellReuseIdentifier:@"MineBenefitWhiteCardCell"];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    NSInteger count = 0;
    if (self.validCards.count > 0) { count++; }
    if (self.expiredCards.count > 0) { count++; }
    return MAX(1, count);
}

- (NSArray<ThingAudioBenefitCard *> *)cardsForSection:(NSInteger)section {
    if (self.validCards.count > 0 && section == 0) { return self.validCards; }
    if (self.expiredCards.count > 0) { return self.expiredCards; }
    return @[];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *list = [self cardsForSection:section];
    return list.count > 0 ? (NSInteger)list.count : 1;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (self.validCards.count == 0 && self.expiredCards.count == 0) { return 0.01; }
    if (self.validCards.count > 0 && section == 0) { return 8; }
    return 36;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (self.validCards.count > 0 && section == 0) { return [UIView new]; }
    if (self.expiredCards.count == 0) { return nil; }
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 36)];
    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = @"已过期";
    lbl.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    lbl.textColor = mbf_mutedColor();
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    [hdr addSubview:lbl];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor constant:20],
        [lbl.bottomAnchor constraintEqualToAnchor:hdr.bottomAnchor constant:-6],
    ]];
    return hdr;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray<ThingAudioBenefitCard *> *list = [self cardsForSection:indexPath.section];
    if (list.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"EmptyAll"];
        empty.backgroundColor = UIColor.clearColor;
        empty.textLabel.text = @"暂无权益记录";
        empty.textLabel.textAlignment = NSTextAlignmentCenter;
        empty.textLabel.textColor = mbf_mutedColor();
        return empty;
    }
    MineBenefitWhiteCardCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MineBenefitWhiteCardCell" forIndexPath:indexPath];
    [cell configureWithCard:list[indexPath.row]];
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return ([self cardsForSection:indexPath.section].count == 0) ? 140 : UITableViewAutomaticDimension;
}

@end

#pragma mark - Main Benefits Service Controller ("权益服务" — Matches Screenshot 1)

@interface MineBenefitsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, copy, nullable) NSString *ownerId;
@property (nonatomic, strong, nullable) ThingAudioAccountBenefits *benefits;
@property (nonatomic, copy) NSArray<ThingAudioBenefitCard *> *visibleCards;
@property (nonatomic, copy) NSArray<ThingAudioPointsRuleItem *> *pointsRules;
@end

@implementation MineBenefitsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"权益服务";
    self.view.backgroundColor = mbf_bgColor();
    self.visibleCards = @[];
    self.pointsRules = @[];

    UIImageSymbolConfiguration *billCfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"doc.text" withConfiguration:billCfg]
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(openUsageHistory)];
    self.navigationItem.rightBarButtonItem.tintColor = mbf_inkColor();

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    self.tableView.backgroundColor = mbf_bgColor();
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 148;
    self.tableView.contentInset = UIEdgeInsetsMake(4, 0, 28, 0);
    [self.tableView registerClass:[MineBenefitWhiteCardCell class] forCellReuseIdentifier:@"MineBenefitWhiteCardCell"];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadData) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = self.refreshControl;

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self loadData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self loadData];
}

- (void)loadData {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        (void)error;
        if (!weakSelf) { return; }
        NSString *oid = homeId > 0 ? [NSString stringWithFormat:@"%lld", homeId] : @"";
        weakSelf.ownerId = oid;

        ThingAudioBenefitsManager *mgr = [ThingAudioBenefitsManager sharedInstance];
        dispatch_group_t group = dispatch_group_create();

        if (oid.length > 0) {
            dispatch_group_enter(group);
            [mgr refreshBenefitsWithOwnerId:oid success:^(ThingAudioAccountBenefits *benefits) {
                weakSelf.benefits = benefits;
                NSMutableArray<ThingAudioBenefitCard *> *shown = [NSMutableArray array];
                for (ThingAudioBenefitCard *c in benefits.cards) {
                    if (mbf_isShowInHome(c)) {
                        [shown addObject:c];
                    }
                }
                weakSelf.visibleCards = [shown copy];
                dispatch_group_leave(group);
            } failure:^(NSError *err) {
                (void)err;
                dispatch_group_leave(group);
            }];
        }

        dispatch_group_enter(group);
        NSString *lang = [NSLocale preferredLanguages].firstObject ?: @"zh";
        [mgr getPointsRulesWithLanguage:lang success:^(NSArray<ThingAudioPointsRuleItem *> *rules) {
            weakSelf.pointsRules = rules ?: @[];
            dispatch_group_leave(group);
        } failure:^(NSError *err) {
            (void)err;
            dispatch_group_leave(group);
        }];

        dispatch_group_notify(group, dispatch_get_main_queue(), ^{
            [weakSelf.refreshControl endRefreshing];
            [weakSelf.tableView reloadData];
        });
    }];
}

- (void)openAllBenefits {
    NSMutableArray<ThingAudioBenefitCard *> *valid = [NSMutableArray array];
    NSMutableArray<ThingAudioBenefitCard *> *expired = [NSMutableArray array];
    for (ThingAudioBenefitCard *c in (self.benefits.cards ?: @[])) {
        if (mbf_isExpiredCard(c)) {
            [expired addObject:c];
        } else {
            [valid addObject:c];
        }
    }
    MineAllBenefitsViewController *vc = [[MineAllBenefitsViewController alloc] init];
    vc.validCards = [valid copy];
    vc.expiredCards = [expired copy];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openUsageHistory {
    MineUsageHistoryViewController *vc = [[MineUsageHistoryViewController alloc] init];
    vc.ownerId = self.ownerId;
    vc.prefetchedRules = self.pointsRules;
    [self.navigationController pushViewController:vc animated:YES];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2; // 0: 激活的权益  1: 使用记录
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) { return MAX(1, (NSInteger)self.visibleCards.count); }
    return 1; // "查看使用明细 >"
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 44;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 44)];
    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = (section == 0) ? @"激活的权益" : @"使用记录";
    titleLbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    titleLbl.textColor = mbf_inkColor();
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [hdr addSubview:titleLbl];

    [NSLayoutConstraint activateConstraints:@[
        [titleLbl.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor constant:16],
        [titleLbl.bottomAnchor constraintEqualToAnchor:hdr.bottomAnchor constant:-6],
    ]];

    if (section == 0) {
        UIButton *allBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        [allBtn setTitle:@"查看全部 ›" forState:UIControlStateNormal];
        [allBtn setTitleColor:mbf_mutedColor() forState:UIControlStateNormal];
        allBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        [allBtn addTarget:self action:@selector(openAllBenefits) forControlEvents:UIControlEventTouchUpInside];
        allBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [hdr addSubview:allBtn];
        [NSLayoutConstraint activateConstraints:@[
            [allBtn.trailingAnchor constraintEqualToAnchor:hdr.trailingAnchor constant:-16],
            [allBtn.centerYAnchor constraintEqualToAnchor:titleLbl.centerYAnchor],
        ]];
    }
    return hdr;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (self.visibleCards.count == 0) {
            UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"EmptyCard"];
            empty.backgroundColor = UIColor.clearColor;
            empty.selectionStyle = UITableViewCellSelectionStyleNone;
            UIView *card = [[UIView alloc] init];
            card.backgroundColor = UIColor.whiteColor;
            card.layer.cornerRadius = 16;
            card.translatesAutoresizingMaskIntoConstraints = NO;
            [empty.contentView addSubview:card];
            UILabel *lbl = [[UILabel alloc] init];
            lbl.text = @"暂无生效中的权益，下拉刷新重试";
            lbl.font = [UIFont systemFontOfSize:14];
            lbl.textColor = mbf_mutedColor();
            lbl.textAlignment = NSTextAlignmentCenter;
            lbl.translatesAutoresizingMaskIntoConstraints = NO;
            [card addSubview:lbl];
            [NSLayoutConstraint activateConstraints:@[
                [card.topAnchor constraintEqualToAnchor:empty.contentView.topAnchor constant:6],
                [card.bottomAnchor constraintEqualToAnchor:empty.contentView.bottomAnchor constant:-6],
                [card.leadingAnchor constraintEqualToAnchor:empty.contentView.leadingAnchor constant:16],
                [card.trailingAnchor constraintEqualToAnchor:empty.contentView.trailingAnchor constant:-16],
                [lbl.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],
                [lbl.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
            ]];
            return empty;
        }
        MineBenefitWhiteCardCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MineBenefitWhiteCardCell" forIndexPath:indexPath];
        [cell configureWithCard:self.visibleCards[indexPath.row]];
        return cell;
    }

    // Section 1: "查看使用明细 >" card row
    UITableViewCell *row = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"UsageEntryRow"];
    row.backgroundColor = UIColor.clearColor;
    row.selectionStyle = UITableViewCellSelectionStyleNone;
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 16;
    card.layer.shadowColor = UIColor.blackColor.CGColor;
    card.layer.shadowOpacity = 0.025;
    card.layer.shadowOffset = CGSizeMake(0, 2);
    card.layer.shadowRadius = 8;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [row.contentView addSubview:card];

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = @"查看使用明细";
    lbl.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    lbl.textColor = mbf_inkColor();
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:lbl];

    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chevCfg]];
    chev.tintColor = [UIColor colorWithRed:0xC0/255.0 green:0xC5/255.0 blue:0xCF/255.0 alpha:1.0];
    chev.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:chev];

    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:row.contentView.topAnchor constant:4],
        [card.bottomAnchor constraintEqualToAnchor:row.contentView.bottomAnchor constant:-4],
        [card.leadingAnchor constraintEqualToAnchor:row.contentView.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:row.contentView.trailingAnchor constant:-16],
        [lbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [lbl.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [chev.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [chev.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
    ]];
    return row;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        return self.visibleCards.count == 0 ? 88 : UITableViewAutomaticDimension;
    }
    return 62;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        [self openUsageHistory];
    }
}

@end

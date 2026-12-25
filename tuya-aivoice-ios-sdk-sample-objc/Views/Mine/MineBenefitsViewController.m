//
//  MineBenefitsViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "MineBenefitsViewController.h"
#import "AINativeTheme.h"
#import "DeviceService.h"
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>

@interface MineBenefitsCardCell : UITableViewCell
@property (nonatomic, strong) UIView *gradientContainer;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, strong) UILabel *valueLabel;
@property (nonatomic, strong) UILabel *unitLabel;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *bottomLeftLabel;
@property (nonatomic, strong) UILabel *bottomRightLabel;
- (void)configureWithCard:(ThingAudioBenefitCard *)card;
@end

@implementation MineBenefitsCardCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = UIColor.clearColor;
        self.contentView.backgroundColor = UIColor.clearColor;

        _gradientContainer = [[UIView alloc] init];
        _gradientContainer.translatesAutoresizingMaskIntoConstraints = NO;
        _gradientContainer.layer.cornerRadius = AINativeRadiusLG;
        _gradientContainer.layer.masksToBounds = YES;
        [self.contentView addSubview:_gradientContainer];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _titleLabel.font = [AINativeTheme cardTitleFont];
        _titleLabel.textColor = UIColor.whiteColor;
        [_gradientContainer addSubview:_titleLabel];

        _badgeLabel = [[UILabel alloc] init];
        _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _badgeLabel.font = [AINativeTheme badgeFont];
        _badgeLabel.textColor = UIColor.whiteColor;
        _badgeLabel.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
        _badgeLabel.layer.cornerRadius = 9;
        _badgeLabel.layer.masksToBounds = YES;
        _badgeLabel.textAlignment = NSTextAlignmentCenter;
        [_gradientContainer addSubview:_badgeLabel];

        _valueLabel = [[UILabel alloc] init];
        _valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _valueLabel.font = [AINativeTheme numericFontOfSize:34 weight:UIFontWeightBold];
        _valueLabel.textColor = UIColor.whiteColor;
        [_gradientContainer addSubview:_valueLabel];

        _unitLabel = [[UILabel alloc] init];
        _unitLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _unitLabel.font = [AINativeTheme calloutFont];
        _unitLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
        [_gradientContainer addSubview:_unitLabel];

        _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _progressView.translatesAutoresizingMaskIntoConstraints = NO;
        _progressView.trackTintColor = [UIColor colorWithWhite:1.0 alpha:0.3];
        _progressView.progressTintColor = UIColor.whiteColor;
        _progressView.layer.cornerRadius = 3;
        _progressView.clipsToBounds = YES;
        [_gradientContainer addSubview:_progressView];

        _bottomLeftLabel = [[UILabel alloc] init];
        _bottomLeftLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _bottomLeftLabel.font = [AINativeTheme captionFont];
        _bottomLeftLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
        [_gradientContainer addSubview:_bottomLeftLabel];

        _bottomRightLabel = [[UILabel alloc] init];
        _bottomRightLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _bottomRightLabel.font = [AINativeTheme captionFont];
        _bottomRightLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
        _bottomRightLabel.textAlignment = NSTextAlignmentRight;
        [_gradientContainer addSubview:_bottomRightLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_gradientContainer.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:6],
            [_gradientContainer.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6],
            [_gradientContainer.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_gradientContainer.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],

            [_titleLabel.topAnchor constraintEqualToAnchor:_gradientContainer.topAnchor constant:16],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:_gradientContainer.leadingAnchor constant:18],
            [_badgeLabel.centerYAnchor constraintEqualToAnchor:_titleLabel.centerYAnchor],
            [_badgeLabel.trailingAnchor constraintEqualToAnchor:_gradientContainer.trailingAnchor constant:-18],
            [_badgeLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_titleLabel.trailingAnchor constant:8],
            [_badgeLabel.heightAnchor constraintEqualToConstant:20],
            [_badgeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:52],

            [_valueLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:8],
            [_valueLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_unitLabel.lastBaselineAnchor constraintEqualToAnchor:_valueLabel.lastBaselineAnchor],
            [_unitLabel.leadingAnchor constraintEqualToAnchor:_valueLabel.trailingAnchor constant:6],

            [_progressView.topAnchor constraintEqualToAnchor:_valueLabel.bottomAnchor constant:12],
            [_progressView.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_progressView.trailingAnchor constraintEqualToAnchor:_gradientContainer.trailingAnchor constant:-18],
            [_progressView.heightAnchor constraintEqualToConstant:6],

            [_bottomLeftLabel.topAnchor constraintEqualToAnchor:_progressView.bottomAnchor constant:8],
            [_bottomLeftLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_bottomLeftLabel.bottomAnchor constraintEqualToAnchor:_gradientContainer.bottomAnchor constant:-14],
            [_bottomRightLabel.centerYAnchor constraintEqualToAnchor:_bottomLeftLabel.centerYAnchor],
            [_bottomRightLabel.trailingAnchor constraintEqualToAnchor:_gradientContainer.trailingAnchor constant:-18],
            [_bottomRightLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_bottomLeftLabel.trailingAnchor constant:8],
        ]];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self.contentView layoutIfNeeded];
    [AINativeTheme applyGradientToView:self.gradientContainer
                                colors:[AINativeTheme benefitGradientColors]
                            startPoint:CGPointMake(0, 0)
                              endPoint:CGPointMake(1, 1)
                          cornerRadius:AINativeRadiusLG];
}

- (void)configureWithCard:(ThingAudioBenefitCard *)card {
    BOOL isPoints = [card isPointsCard];
    BOOL isExpired = [card isExpired];
    BOOL isUnlimited = [card isUnlimitedLifetime];

    NSString *title = isPoints ? @"HeyTuya 积分权益" : (card.deviceName.length > 0 ? [NSString stringWithFormat:@"%@ 赠送时长", card.deviceName] : (card.subscription ? @"订阅转写时长" : @"转写时长包"));
    self.titleLabel.text = title;
    self.badgeLabel.text = isExpired ? @"已过期" : (card.subscription ? @"订阅中" : ([card.scope isEqualToString:@"device"] ? @"设备赠送" : @"生效中"));

    if (isUnlimited) {
        self.valueLabel.text = @"∞";
        self.unitLabel.text = @"不限时";
        self.progressView.progress = 1.0;
        self.bottomLeftLabel.text = @"长期有效";
    } else if (isPoints) {
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, card.left)];
        self.unitLabel.text = [NSString stringWithFormat:@"/ %.0f 积分", MAX(0, card.total)];
        float ratio = card.total > 0 ? (float)(card.left / card.total) : 0.0f;
        self.progressView.progress = MIN(1.0f, MAX(0.0f, ratio));
        self.bottomLeftLabel.text = [NSString stringWithFormat:@"已用 %.0f 积分", MAX(0, card.used)];
    } else {
        double leftMin = card.left / 60.0;
        double totalMin = card.total / 60.0;
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, leftMin)];
        self.unitLabel.text = @"分钟";
        float ratio = card.total > 0 ? (float)(card.left / card.total) : 0.0f;
        self.progressView.progress = MIN(1.0f, MAX(0.0f, ratio));
        self.bottomLeftLabel.text = [NSString stringWithFormat:@"总额 %.0f 分钟", MAX(0, totalMin)];
    }

    if (card.timeValue > 0) {
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:card.timeValue / 1000.0];
        NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"yyyy-MM-dd";
        NSString *prefix = [card.timeType isEqualToString:@"renew"] ? @"续期" : ([card.timeType isEqualToString:@"refresh"] ? @"刷新" : @"到期");
        self.bottomRightLabel.text = [NSString stringWithFormat:@"%@ %@", prefix, [fmt stringFromDate:date]];
    } else {
        self.bottomRightLabel.text = @"长期有效";
    }
}

@end

@interface MineBenefitsViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, copy, nullable) NSString *ownerId;
@property (nonatomic, strong, nullable) ThingAudioAccountBenefits *benefits;
@property (nonatomic, strong, nullable) ThingAudioUserQuotaDetail *quotaDetail;
@property (nonatomic, strong, nullable) ThingAudioUsageStatistics *statistics;
@property (nonatomic, copy) NSArray<ThingAudioUsageDetailItem *> *usageItems;
@property (nonatomic, copy) NSArray<ThingAudioPointsRuleItem *> *pointsRules;

@end

@implementation MineBenefitsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"权益中心";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.usageItems = @[];
    self.pointsRules = @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"积分规则"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(showPointsRules)];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorColor = [AINativeTheme hairlineColor];
    [self.tableView registerClass:[MineBenefitsCardCell class] forCellReuseIdentifier:@"MineBenefitsCardCell"];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadData) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = self.refreshControl;

    [self.view addSubview:self.tableView];
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self loadData];
}

#pragma mark - Data Loading

- (void)loadData {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        if (!weakSelf) { return; }
        NSString *oid = homeId > 0 ? [NSString stringWithFormat:@"%lld", homeId] : @"";
        weakSelf.ownerId = oid;

        ThingAudioBenefitsManager *mgr = [ThingAudioBenefitsManager sharedInstance];
        dispatch_group_t group = dispatch_group_create();

        if (oid.length > 0) {
            dispatch_group_enter(group);
            [mgr refreshBenefitsWithOwnerId:oid success:^(ThingAudioAccountBenefits *benefits) {
                weakSelf.benefits = benefits;
                dispatch_group_leave(group);
            } failure:^(NSError *err) {
                dispatch_group_leave(group);
            }];

            dispatch_group_enter(group);
            [mgr getUsageDetailsWithOwnerId:oid offset:0 limit:50 success:^(NSArray<ThingAudioUsageDetailItem *> *items) {
                weakSelf.usageItems = items ?: @[];
                dispatch_group_leave(group);
            } failure:^(NSError *err) {
                dispatch_group_leave(group);
            }];
        }

        dispatch_group_enter(group);
        [mgr getUserQuotaDetailWithSuccess:^(ThingAudioUserQuotaDetail *detail) {
            weakSelf.quotaDetail = detail;
            dispatch_group_leave(group);
        } failure:^(NSError *err) {
            dispatch_group_leave(group);
        }];

        dispatch_group_enter(group);
        [mgr getUsageStatisticsWithSuccess:^(ThingAudioUsageStatistics *statistics) {
            weakSelf.statistics = statistics;
            dispatch_group_leave(group);
        } failure:^(NSError *err) {
            dispatch_group_leave(group);
        }];

        dispatch_group_enter(group);
        NSString *lang = [NSLocale preferredLanguages].firstObject ?: @"zh";
        [mgr getPointsRulesWithLanguage:lang success:^(NSArray<ThingAudioPointsRuleItem *> *rules) {
            weakSelf.pointsRules = rules ?: @[];
            dispatch_group_leave(group);
        } failure:^(NSError *err) {
            dispatch_group_leave(group);
        }];

        dispatch_group_notify(group, dispatch_get_main_queue(), ^{
            [weakSelf.refreshControl endRefreshing];
            [weakSelf.tableView reloadData];
        });
    }];
}

- (void)showPointsRules {
    NSMutableString *message = [NSMutableString string];
    if (self.pointsRules.count == 0) {
        [message appendString:@"暂无积分规则数据"];
    } else {
        for (ThingAudioPointsRuleItem *rule in self.pointsRules) {
            NSString *name = [self labelForBizType:rule.bizType];
            NSString *rate = rule.rateDesc.length > 0 ? rule.rateDesc : [NSString stringWithFormat:@"%@ %@", rule.rate ?: @0, rule.unit ?: @""];
            [message appendFormat:@"• %@：%@\n", name, rate];
        }
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"积分扣减规则" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSString *)labelForBizType:(nullable NSString *)bizType {
    if ([bizType isEqualToString:@"transcribe"]) { return @"语音转写"; }
    if ([bizType isEqualToString:@"summary"]) { return @"智能总结"; }
    if ([bizType isEqualToString:@"realtime_translate"]) { return @"实时翻译"; }
    if ([bizType isEqualToString:@"interpretation"]) { return @"同声传译"; }
    if ([bizType isEqualToString:@"text_translate"]) { return @"文本翻译"; }
    return bizType.length > 0 ? bizType : @"AI 服务";
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return MAX(1, (NSInteger)self.benefits.cards.count);
        case 1: return 1; // Usage stats summary
        case 2: return MAX(1, (NSInteger)self.usageItems.count);
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"我的权益卡";
        case 1: return @"累计使用统计";
        case 2: return @"消耗明细";
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (self.benefits.cards.count == 0) {
            UITableViewCell *empty = [tableView dequeueReusableCellWithIdentifier:@"EmptyCell"];
            if (!empty) {
                empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"EmptyCell"];
            }
            empty.backgroundColor = [AINativeTheme cardBackgroundColor];
            empty.textLabel.text = self.quotaDetail ? [NSString stringWithFormat:@"剩余积分：%.0f / %.0f", self.quotaDetail.remainingPoints, self.quotaDetail.totalQuota] : @"暂无生效中的权益卡";
            empty.textLabel.font = [AINativeTheme cardTitleFont];
            empty.textLabel.textColor = [AINativeTheme textPrimaryColor];
            empty.detailTextLabel.text = @"下拉刷新以获取最新权益信息";
            empty.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
            return empty;
        }
        MineBenefitsCardCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MineBenefitsCardCell" forIndexPath:indexPath];
        [cell configureWithCard:self.benefits.cards[indexPath.row]];
        return cell;
    }

    if (indexPath.section == 1) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"StatsCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"StatsCell"];
        }
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [AINativeTheme cardBackgroundColor];
        double savedMin = floor((self.statistics.totalTranscribeMinutes) / 4.0);
        cell.textLabel.text = [NSString stringWithFormat:@"节省 %.0f 分钟 · 转写 %lld 字", savedMin, self.statistics.totalTranscribeWords];
        cell.textLabel.font = [AINativeTheme cardTitleFont];
        cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"总结 %ld 次 · 累计使用 %ld 天", (long)self.statistics.totalSummaryCount, (long)self.statistics.totalUsageDays];
        cell.detailTextLabel.font = [AINativeTheme captionFont];
        cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"UsageCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"UsageCell"];
    }
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    if (self.usageItems.count == 0) {
        cell.textLabel.text = @"暂无消耗记录";
        cell.textLabel.textColor = [AINativeTheme textTertiaryColor];
        cell.detailTextLabel.text = nil;
    } else {
        ThingAudioUsageDetailItem *item = self.usageItems[indexPath.row];
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:item.purchaseTime / 1000.0];
        NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"MM-dd HH:mm";
        cell.textLabel.text = [NSString stringWithFormat:@"%@  %@", [self labelForBizType:item.bizType], [fmt stringFromDate:date]];
        cell.textLabel.font = [AINativeTheme bodyFont];
        cell.textLabel.textColor = [AINativeTheme textPrimaryColor];

        if ([item.deductType isEqualToString:@"points"]) {
            cell.detailTextLabel.text = [NSString stringWithFormat:@"-%.0f 积分", item.amount];
        } else {
            cell.detailTextLabel.text = [NSString stringWithFormat:@"-%.1f 分钟", item.amount / 60.0];
        }
        cell.detailTextLabel.font = [AINativeTheme numericFontOfSize:14 weight:UIFontWeightSemibold];
        cell.detailTextLabel.textColor = [AINativeTheme primaryColor];
    }
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0 && self.benefits.cards.count > 0) {
        return 146;
    }
    return UITableViewAutomaticDimension;
}

@end

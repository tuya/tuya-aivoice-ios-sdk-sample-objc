//
//  MineViewController.m
//  AIVoiceDemo
//

#import "MineViewController.h"
#import "AINativeTheme.h"
#import "AINativeSelectionPopup.h"
#import "ActivatorService.h"
#import "CustomBLEPairingSession.h"
#import "CustomBLEPairingViewController.h"
#import "DeviceManagementViewController.h"
#import "DeviceService.h"
#import "LoginViewController.h"
#import "MineBenefitsViewController.h"
#import "MineCloudSyncViewController.h"
#import "MineCustomTemplatesViewController.h"
#import "MinePermissionsViewController.h"
#import "MinePreferencesViewController.h"
#import <ThingAIVoiceDebugKit/ThingDiagnosticLogExporter.h>
#import <ThingAIVoiceDebugKit/ThingPerfusionViewController.h>
#import <ThingModuleManager/ThingModule.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>
#import <ThingSmartBaseKit/ThingSmartUser.h>
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>
#import <TUniAudioDetectManager/ThingAudioCloudSyncManager.h>

@interface MineHeaderCardView : UIView

@property (nonatomic, strong) UIView *gradientCard;
@property (nonatomic, strong) UILabel *benefitTitleLabel;
@property (nonatomic, strong) UILabel *benefitBadgeLabel;
@property (nonatomic, strong) UILabel *benefitValueLabel;
@property (nonatomic, strong) UILabel *benefitUnitLabel;
@property (nonatomic, strong) UIProgressView *benefitProgress;
@property (nonatomic, strong) UILabel *benefitFooterLabel;
@property (nonatomic, strong) UIStackView *statsStack;
@property (nonatomic, strong) UIImageView *avatarView;
@property (nonatomic, strong) UILabel *nicknameLabel;
@property (nonatomic, strong) UILabel *accountLabel;

@end

@implementation MineHeaderCardView

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.gradientCard && !CGRectIsEmpty(self.gradientCard.bounds)) {
        [AINativeTheme applyGradientToView:self.gradientCard
                                    colors:[AINativeTheme benefitGradientColors]
                                startPoint:CGPointMake(0, 0)
                                  endPoint:CGPointMake(1, 1)
                              cornerRadius:AINativeRadiusLG];
    }
}

@end

@interface MineViewController () <UITableViewDataSource, UITableViewDelegate, ThingAudioCloudSyncManagerDelegate, ThingAudioBenefitsManagerDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) MineHeaderCardView *headerView;
@property (nonatomic, strong, nullable) ThingAudioAccountBenefits *benefits;
@property (nonatomic, strong, nullable) ThingAudioUserQuotaDetail *quotaDetail;
@property (nonatomic, strong, nullable) ThingAudioUsageStatistics *statistics;
@property (nonatomic, assign) BOOL cloudSyncEnabled;
@property (nonatomic, assign) long long currentHomeId;
@property (nonatomic, copy) NSArray<UILabel *> *statValueLabels;

@end

@implementation MineViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"我的";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];

    [[ThingAudioCloudSyncManager sharedInstance] addListener:self];
    [[ThingAudioBenefitsManager sharedInstance] addListener:self];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorColor = [AINativeTheme hairlineColor];
    self.tableView.sectionHeaderHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedSectionHeaderHeight = 36;
    self.tableView.sectionFooterHeight = 8;
    if (@available(iOS 15.0, *)) {
        self.tableView.sectionHeaderTopPadding = 10;
    }

    self.headerView = [self buildHeaderView];
    self.tableView.tableHeaderView = self.headerView;

    [self.view addSubview:self.tableView];
    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self refreshUserInfo];
    [self refreshRemoteData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [AINativeTheme applyNavigationBarAppearance:self.navigationController.navigationBar];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self refreshUserInfo];
    [self refreshRemoteData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.headerView) {
        CGFloat targetWidth = CGRectGetWidth(self.tableView.bounds);
        if (targetWidth > 0) {
            CGSize fitSize = [self.headerView systemLayoutSizeFittingSize:CGSizeMake(targetWidth, UILayoutFittingCompressedSize.height)
                                            withHorizontalFittingPriority:UILayoutPriorityRequired
                                                  verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
            CGFloat targetHeight = ceil(fitSize.height);
            if (targetHeight > 0 &&
                (fabs(self.headerView.frame.size.width - targetWidth) > 0.5 ||
                 fabs(self.headerView.frame.size.height - targetHeight) > 0.5)) {
                CGRect frame = self.headerView.frame;
                frame.size.width = targetWidth;
                frame.size.height = targetHeight;
                self.headerView.frame = frame;
                self.tableView.tableHeaderView = self.headerView;
            }
        }
    }
}

- (void)dealloc {
    [[ThingAudioCloudSyncManager sharedInstance] removeListener:self];
    [[ThingAudioBenefitsManager sharedInstance] removeListener:self];
}

#pragma mark - Header UI

- (MineHeaderCardView *)buildHeaderView {
    CGFloat width = self.view.bounds.size.width > 0 ? self.view.bounds.size.width : 375;
    MineHeaderCardView *container = [[MineHeaderCardView alloc] initWithFrame:CGRectMake(0, 0, width, 320)];
    container.backgroundColor = UIColor.clearColor;

    // 1. Profile Row
    UIView *profileRow = [[UIView alloc] init];
    profileRow.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:profileRow];

    UITapGestureRecognizer *profileTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(editNickname)];
    [profileRow addGestureRecognizer:profileTap];

    UIImageView *avatar = [[UIImageView alloc] init];
    avatar.translatesAutoresizingMaskIntoConstraints = NO;
    avatar.backgroundColor = [AINativeTheme primaryTintColor];
    avatar.layer.cornerRadius = 28;
    avatar.clipsToBounds = YES;
    avatar.contentMode = UIViewContentModeCenter;
    UIImageSymbolConfiguration *avatarCfg = [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIFontWeightMedium];
    avatar.image = [UIImage systemImageNamed:@"person.fill" withConfiguration:avatarCfg];
    avatar.tintColor = [AINativeTheme primaryColor];
    [profileRow addSubview:avatar];
    container.avatarView = avatar;

    UILabel *nick = [[UILabel alloc] init];
    nick.translatesAutoresizingMaskIntoConstraints = NO;
    nick.font = [AINativeTheme titleFont];
    nick.textColor = [AINativeTheme textPrimaryColor];
    nick.text = @"用户";
    [profileRow addSubview:nick];
    container.nicknameLabel = nick;

    UILabel *account = [[UILabel alloc] init];
    account.translatesAutoresizingMaskIntoConstraints = NO;
    account.font = [AINativeTheme captionFont];
    account.textColor = [AINativeTheme textSecondaryColor];
    account.text = @"";
    [profileRow addSubview:account];
    container.accountLabel = account;

    UIImageView *editChevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    editChevron.translatesAutoresizingMaskIntoConstraints = NO;
    editChevron.tintColor = [AINativeTheme arrowColor];
    editChevron.contentMode = UIViewContentModeScaleAspectFit;
    [profileRow addSubview:editChevron];

    // 2. Hero Benefits Gradient Card
    UIView *benefitCard = [[UIView alloc] init];
    benefitCard.translatesAutoresizingMaskIntoConstraints = NO;
    benefitCard.layer.cornerRadius = AINativeRadiusLG;
    benefitCard.layer.masksToBounds = YES;
    benefitCard.userInteractionEnabled = YES;
    [benefitCard addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openBenefitsCenter)]];
    [container addSubview:benefitCard];
    container.gradientCard = benefitCard;

    UILabel *bTitle = [[UILabel alloc] init];
    bTitle.translatesAutoresizingMaskIntoConstraints = NO;
    bTitle.text = @"AI 权益中心";
    bTitle.font = [AINativeTheme cardTitleFont];
    bTitle.textColor = UIColor.whiteColor;
    [benefitCard addSubview:bTitle];
    container.benefitTitleLabel = bTitle;

    UILabel *bBadge = [[UILabel alloc] init];
    bBadge.translatesAutoresizingMaskIntoConstraints = NO;
    bBadge.text = @"查看详情 ›";
    bBadge.font = [AINativeTheme badgeFont];
    bBadge.textColor = UIColor.whiteColor;
    bBadge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.24];
    bBadge.layer.cornerRadius = 10;
    bBadge.layer.masksToBounds = YES;
    bBadge.textAlignment = NSTextAlignmentCenter;
    [benefitCard addSubview:bBadge];
    container.benefitBadgeLabel = bBadge;

    UILabel *bValue = [[UILabel alloc] init];
    bValue.translatesAutoresizingMaskIntoConstraints = NO;
    bValue.text = @"--";
    bValue.font = [AINativeTheme numericFontOfSize:32 weight:UIFontWeightBold];
    bValue.textColor = UIColor.whiteColor;
    [benefitCard addSubview:bValue];
    container.benefitValueLabel = bValue;

    UILabel *bUnit = [[UILabel alloc] init];
    bUnit.translatesAutoresizingMaskIntoConstraints = NO;
    bUnit.text = @"可用额度";
    bUnit.font = [AINativeTheme calloutFont];
    bUnit.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    [benefitCard addSubview:bUnit];
    container.benefitUnitLabel = bUnit;

    UIProgressView *progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    progress.translatesAutoresizingMaskIntoConstraints = NO;
    progress.trackTintColor = [UIColor colorWithWhite:1.0 alpha:0.30];
    progress.progressTintColor = UIColor.whiteColor;
    progress.layer.cornerRadius = 3;
    progress.clipsToBounds = YES;
    progress.progress = 0.0;
    [benefitCard addSubview:progress];
    container.benefitProgress = progress;

    UILabel *bFooter = [[UILabel alloc] init];
    bFooter.translatesAutoresizingMaskIntoConstraints = NO;
    bFooter.text = @"点击查看权益卡、消耗明细与积分规则";
    bFooter.font = [AINativeTheme captionFont];
    bFooter.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
    [benefitCard addSubview:bFooter];
    container.benefitFooterLabel = bFooter;

    // 3. Usage Statistics Strip (4 columns matching AINote Statistic)
    UIView *statsCard = [[UIView alloc] init];
    statsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [AINativeTheme styleCardView:statsCard cornerRadius:AINativeRadiusLG elevated:NO];
    [container addSubview:statsCard];

    UIStackView *statsStack = [[UIStackView alloc] init];
    statsStack.translatesAutoresizingMaskIntoConstraints = NO;
    statsStack.axis = UILayoutConstraintAxisHorizontal;
    statsStack.distribution = UIStackViewDistributionFillEqually;
    [statsCard addSubview:statsStack];
    container.statsStack = statsStack;

    NSArray<NSString *> *statTitles = @[@"节省时间", @"转写字数", @"总结次数", @"使用天数"];
    NSMutableArray<UILabel *> *valueLabels = [NSMutableArray array];
    for (NSString *t in statTitles) {
        UIView *item = [[UIView alloc] init];
        UILabel *val = [[UILabel alloc] init];
        val.translatesAutoresizingMaskIntoConstraints = NO;
        val.text = @"--";
        val.font = [AINativeTheme numericFontOfSize:15 weight:UIFontWeightBold];
        val.textColor = [AINativeTheme textPrimaryColor];
        val.textAlignment = NSTextAlignmentCenter;
        val.adjustsFontSizeToFitWidth = YES;
        val.minimumScaleFactor = 0.7;
        [item addSubview:val];
        [valueLabels addObject:val];

        UILabel *lbl = [[UILabel alloc] init];
        lbl.translatesAutoresizingMaskIntoConstraints = NO;
        lbl.text = t;
        lbl.font = [AINativeTheme captionFont];
        lbl.textColor = [AINativeTheme textTertiaryColor];
        lbl.textAlignment = NSTextAlignmentCenter;
        [item addSubview:lbl];

        [NSLayoutConstraint activateConstraints:@[
            [val.topAnchor constraintEqualToAnchor:item.topAnchor constant:12],
            [val.leadingAnchor constraintEqualToAnchor:item.leadingAnchor constant:2],
            [val.trailingAnchor constraintEqualToAnchor:item.trailingAnchor constant:-2],
            [lbl.topAnchor constraintEqualToAnchor:val.bottomAnchor constant:4],
            [lbl.leadingAnchor constraintEqualToAnchor:item.leadingAnchor constant:2],
            [lbl.trailingAnchor constraintEqualToAnchor:item.trailingAnchor constant:-2],
            [lbl.bottomAnchor constraintEqualToAnchor:item.bottomAnchor constant:-12],
        ]];
        [statsStack addArrangedSubview:item];
    }
    self.statValueLabels = [valueLabels copy];

    [NSLayoutConstraint activateConstraints:@[
        [profileRow.topAnchor constraintEqualToAnchor:container.topAnchor constant:8],
        [profileRow.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:20],
        [profileRow.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-20],
        [profileRow.heightAnchor constraintEqualToConstant:68],

        [avatar.leadingAnchor constraintEqualToAnchor:profileRow.leadingAnchor],
        [avatar.centerYAnchor constraintEqualToAnchor:profileRow.centerYAnchor],
        [avatar.widthAnchor constraintEqualToConstant:56],
        [avatar.heightAnchor constraintEqualToConstant:56],

        [nick.leadingAnchor constraintEqualToAnchor:avatar.trailingAnchor constant:14],
        [nick.topAnchor constraintEqualToAnchor:avatar.topAnchor constant:6],
        [nick.trailingAnchor constraintLessThanOrEqualToAnchor:editChevron.leadingAnchor constant:-8],

        [account.leadingAnchor constraintEqualToAnchor:nick.leadingAnchor],
        [account.topAnchor constraintEqualToAnchor:nick.bottomAnchor constant:4],
        [account.trailingAnchor constraintLessThanOrEqualToAnchor:editChevron.leadingAnchor constant:-8],

        [editChevron.trailingAnchor constraintEqualToAnchor:profileRow.trailingAnchor],
        [editChevron.centerYAnchor constraintEqualToAnchor:profileRow.centerYAnchor],
        [editChevron.widthAnchor constraintEqualToConstant:12],
        [editChevron.heightAnchor constraintEqualToConstant:16],

        [benefitCard.topAnchor constraintEqualToAnchor:profileRow.bottomAnchor constant:12],
        [benefitCard.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:20],
        [benefitCard.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-20],
        [benefitCard.heightAnchor constraintEqualToConstant:132],

        [bTitle.topAnchor constraintEqualToAnchor:benefitCard.topAnchor constant:16],
        [bTitle.leadingAnchor constraintEqualToAnchor:benefitCard.leadingAnchor constant:18],

        [bBadge.centerYAnchor constraintEqualToAnchor:bTitle.centerYAnchor],
        [bBadge.trailingAnchor constraintEqualToAnchor:benefitCard.trailingAnchor constant:-16],
        [bBadge.heightAnchor constraintEqualToConstant:22],
        [bBadge.widthAnchor constraintGreaterThanOrEqualToConstant:72],

        [bValue.topAnchor constraintEqualToAnchor:bTitle.bottomAnchor constant:6],
        [bValue.leadingAnchor constraintEqualToAnchor:bTitle.leadingAnchor],

        [bUnit.lastBaselineAnchor constraintEqualToAnchor:bValue.lastBaselineAnchor],
        [bUnit.leadingAnchor constraintEqualToAnchor:bValue.trailingAnchor constant:6],

        [progress.topAnchor constraintEqualToAnchor:bValue.bottomAnchor constant:10],
        [progress.leadingAnchor constraintEqualToAnchor:bTitle.leadingAnchor],
        [progress.trailingAnchor constraintEqualToAnchor:benefitCard.trailingAnchor constant:-18],
        [progress.heightAnchor constraintEqualToConstant:5],

        [bFooter.topAnchor constraintEqualToAnchor:progress.bottomAnchor constant:8],
        [bFooter.leadingAnchor constraintEqualToAnchor:bTitle.leadingAnchor],
        [bFooter.trailingAnchor constraintEqualToAnchor:benefitCard.trailingAnchor constant:-18],

        [statsCard.topAnchor constraintEqualToAnchor:benefitCard.bottomAnchor constant:12],
        [statsCard.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:20],
        [statsCard.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-20],
        [statsCard.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-12],

        [statsStack.topAnchor constraintEqualToAnchor:statsCard.topAnchor],
        [statsStack.bottomAnchor constraintEqualToAnchor:statsCard.bottomAnchor],
        [statsStack.leadingAnchor constraintEqualToAnchor:statsCard.leadingAnchor],
        [statsStack.trailingAnchor constraintEqualToAnchor:statsCard.trailingAnchor],
    ]];

    return container;
}

#pragma mark - Data Loading

- (void)refreshUserInfo {
    ThingSmartUser *user = [ThingSmartUser sharedInstance];
    NSString *nickname = ([user respondsToSelector:@selector(nickname)] ? [user valueForKey:@"nickname"] : nil);
    NSString *account = ([user respondsToSelector:@selector(userName)] ? [user valueForKey:@"userName"] : nil);
    NSString *countryCode = ([user respondsToSelector:@selector(countryCode)] ? [user valueForKey:@"countryCode"] : nil);
    self.headerView.nicknameLabel.text = nickname.length > 0 ? nickname : @"用户";

    NSMutableArray<NSString *> *subParts = [NSMutableArray array];
    if (account.length > 0) { [subParts addObject:account]; }
    if (countryCode.length > 0) {
        NSString *name = [self countryNameForCountryCode:countryCode];
        if (name.length > 0) { [subParts addObject:name]; }
    }
    self.headerView.accountLabel.text = [subParts componentsJoinedByString:@" · "];
}

- (void)refreshRemoteData {
    __weak typeof(self) weakSelf = self;

    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        if (!weakSelf) { return; }
        weakSelf.currentHomeId = homeId;
        if (homeId > 0) {
            NSString *ownerId = [NSString stringWithFormat:@"%lld", homeId];
            [[ThingAudioBenefitsManager sharedInstance] getAccountBenefitsWithOwnerId:ownerId success:^(ThingAudioAccountBenefits *benefits) {
                weakSelf.benefits = benefits;
                [weakSelf updateBenefitsCard];
            } failure:nil];
        }
    }];

    [[ThingAudioBenefitsManager sharedInstance] getUserQuotaDetailWithSuccess:^(ThingAudioUserQuotaDetail *detail) {
        weakSelf.quotaDetail = detail;
        [weakSelf updateBenefitsCard];
    } failure:nil];

    [[ThingAudioBenefitsManager sharedInstance] getUsageStatisticsWithSuccess:^(ThingAudioUsageStatistics *statistics) {
        weakSelf.statistics = statistics;
        [weakSelf updateStatsUI];
    } failure:nil];

    [[ThingAudioCloudSyncManager sharedInstance] getConfigurationWithSuccess:^(ThingAudioCloudSyncSwitchConfig *config) {
        weakSelf.cloudSyncEnabled = config.enabled;
        [weakSelf.tableView reloadData];
    } failure:nil];
}

- (void)updateBenefitsCard {
    ThingAudioBenefitCard *primary = self.benefits.cards.firstObject;
    if (primary) {
        if ([primary isUnlimitedLifetime]) {
            self.headerView.benefitTitleLabel.text = @"AI 权益中心 · 无限额度";
            self.headerView.benefitValueLabel.text = @"∞";
            self.headerView.benefitUnitLabel.text = @"长期有效";
            self.headerView.benefitProgress.progress = 1.0;
        } else if ([primary isPointsCard]) {
            self.headerView.benefitTitleLabel.text = @"HeyTuya 积分权益";
            self.headerView.benefitValueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, primary.left)];
            self.headerView.benefitUnitLabel.text = [NSString stringWithFormat:@"/ %.0f 积分", MAX(0, primary.total)];
            self.headerView.benefitProgress.progress = primary.total > 0 ? MIN(1.0f, MAX(0.0f, (float)(primary.left / primary.total))) : 0.0f;
        } else {
            self.headerView.benefitTitleLabel.text = primary.subscription ? @"AI 订阅时长" : @"转写时长余额";
            self.headerView.benefitValueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, primary.left / 60.0)];
            self.headerView.benefitUnitLabel.text = @"分钟";
            self.headerView.benefitProgress.progress = primary.total > 0 ? MIN(1.0f, MAX(0.0f, (float)(primary.left / primary.total))) : 0.0f;
        }
        NSUInteger count = self.benefits.cards.count;
        self.headerView.benefitFooterLabel.text = count > 1
            ? [NSString stringWithFormat:@"共 %lu 张权益卡 · 点击查看明细", (unsigned long)count]
            : @"点击查看权益卡、消耗明细与积分规则";
    } else if (self.quotaDetail) {
        self.headerView.benefitTitleLabel.text = @"HeyTuya 积分余额";
        self.headerView.benefitValueLabel.text = [NSString stringWithFormat:@"%.0f", MAX(0, self.quotaDetail.remainingPoints)];
        self.headerView.benefitUnitLabel.text = [NSString stringWithFormat:@"/ %.0f 积分", MAX(0, self.quotaDetail.totalQuota)];
        self.headerView.benefitProgress.progress = self.quotaDetail.totalQuota > 0
            ? MIN(1.0f, MAX(0.0f, (float)(self.quotaDetail.remainingPoints / self.quotaDetail.totalQuota)))
            : 0.0f;
    }
}

- (void)updateStatsUI {
    if (self.statValueLabels.count < 4 || !self.statistics) { return; }
    double savedMin = floor(self.statistics.totalTranscribeMinutes / 4.0);
    self.statValueLabels[0].text = [NSString stringWithFormat:@"%.0f分", savedMin];
    long long words = self.statistics.totalTranscribeWords;
    self.statValueLabels[1].text = words >= 10000
        ? [NSString stringWithFormat:@"%.1f万", words / 10000.0]
        : [NSString stringWithFormat:@"%lld", words];
    self.statValueLabels[2].text = [NSString stringWithFormat:@"%ld次", (long)self.statistics.totalSummaryCount];
    self.statValueLabels[3].text = [NSString stringWithFormat:@"%ld天", (long)self.statistics.totalUsageDays];
}

#pragma mark - Listeners

- (void)cloudSyncManager:(ThingAudioCloudSyncManager *)manager didUpdateSwitchConfig:(ThingAudioCloudSyncSwitchConfig *)config {
    self.cloudSyncEnabled = config.enabled;
    [self.tableView reloadData];
}

- (void)benefitsManagerDidUpdateBenefits:(ThingAudioAccountBenefits *)benefits ownerId:(nullable NSString *)ownerId {
    self.benefits = benefits;
    [self updateBenefitsCard];
}

#pragma mark - Navigation Actions

- (void)openBenefitsCenter {
    MineBenefitsViewController *vc = [[MineBenefitsViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openDeviceManagement {
    DeviceManagementViewController *vc = [[DeviceManagementViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openFamilyManagement {
    id<ThingFamilyProtocol> family = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
    if (family && [family respondsToSelector:@selector(gotoFamilyManagement)]) {
        [family gotoFamilyManagement];
        return;
    }
    [self showAlert:@"暂不可用" message:@"当前工程未注册家庭管理页面服务，请确认 ThingSmartFamilyBizBundle 已初始化。"];
}

- (void)openAddDeviceSheet:(nullable UIView *)sourceView {
    if (![ThingSmartUser sharedInstance].isLogin) {
        [self showAlert:@"提示" message:@"请先登录后再添加设备"];
        return;
    }

    __weak typeof(self) weakSelf = self;
    NSArray<AINativeSelectionItem *> *items = @[
        [AINativeSelectionItem itemWithTitle:@"正常添加（配网业务包）"
                                    subtitle:@"打开官方多品类配网界面"
                                    iconName:@"qrcode.viewfinder"
                                    selected:NO
                                     handler:^{
            [[ActivatorService sharedInstance] setActivatorCompletion:^(NSArray * _Nullable deviceList) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (deviceList.count > 0) {
                        [weakSelf showAlert:@"配网成功" message:[NSString stringWithFormat:@"成功添加 %lu 个设备", (unsigned long)deviceList.count]];
                    }
                });
            }];
            [[ActivatorService sharedInstance] gotoDeviceConfig];
        }],
        [AINativeSelectionItem itemWithTitle:@"自定义添加（BLE 调试）"
                                    subtitle:@"扫描并绑定 BLE 单点音频设备"
                                    iconName:@"dot.radiowaves.left.and.right"
                                    selected:NO
                                     handler:^{
            [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
                if (homeId <= 0) {
                    [weakSelf showAlert:@"请先选择家庭" message:@"请先在家庭管理中创建或选择一个家庭。"];
                    return;
                }
                CustomBLEPairingViewController *vc = [[CustomBLEPairingViewController alloc] initWithHomeID:homeId completion:^(CustomBLEPairingDevice *device) {
                    [weakSelf showAlert:@"配网成功" message:[NSString stringWithFormat:@"devId: %@", device.deviceID ?: @""]];
                }];
                vc.hidesBottomBarWhenPushed = YES;
                [weakSelf.navigationController pushViewController:vc animated:YES];
            }];
        }],
    ];
    [AINativeSelectionPopup presentSheetFromViewController:self title:@"添加设备" subtitle:@"请选择配网方式" items:items];
}

- (void)editNickname {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"修改昵称"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"请输入昵称";
        tf.text = self.headerView.nicknameLabel.text ?: @"";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (name.length == 0) { return; }
        [[ThingSmartUser sharedInstance] updateNickname:name success:^{
            [weakSelf refreshUserInfo];
        } failure:^(NSError *error) {
            [weakSelf showAlert:@"保存失败" message:error.localizedDescription];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)openDebugTool {
    ThingPerfusionViewController *debugVC = [[ThingPerfusionViewController alloc] init];
    debugVC.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:debugVC animated:YES];
}

- (void)exportDiagnosticLog:(nullable UIView *)sourceView {
    __weak typeof(self) weakSelf = self;
    [ThingDiagnosticLogExporter presentExportFromViewController:self
                                                    sourceView:sourceView ?: self.view
                                                    completion:^(ThingDiagnosticLogExportResult result, NSError *error) {
        switch (result) {
            case ThingDiagnosticLogExportResultNoLogs:
                [weakSelf showAlert:@"暂无日志" message:@"未找到可导出的日志文件。"];
                break;
            case ThingDiagnosticLogExportResultFailed:
                [weakSelf showAlert:@"导出失败" message:error.localizedDescription ?: @"未知错误"];
                break;
            case ThingDiagnosticLogExportResultSuccess:
                [weakSelf showAlert:@"导出成功" message:@"已导出并清理本地日志文件。"];
                break;
            case ThingDiagnosticLogExportResultCancelled:
                break;
        }
    }];
}

- (void)confirmLogout {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"退出登录"
                                                                   message:@"确定要退出当前账号吗？"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"退出" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        [weakSelf doLogout];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)doLogout {
    ThingSmartUser *user = [ThingSmartUser sharedInstance];
    if ([user respondsToSelector:@selector(loginOut:failure:)]) {
        __weak typeof(self) weakSelf = self;
        [user loginOut:^{
            [weakSelf onLogoutSuccess];
        } failure:^(NSError *error) {
            [weakSelf showAlert:@"提示" message:error.localizedDescription ?: @"退出失败"];
        }];
    } else {
        [self showAlert:@"提示" message:@"当前 SDK 不支持退出登录"];
    }
}

- (void)onLogoutSuccess {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *window = self.view.window;
        if (!window) {
            for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
                if (scene.activationState == UISceneActivationStateForegroundActive) {
                    window = scene.windows.firstObject;
                    break;
                }
            }
        }
        if (window) {
            LoginViewController *loginVC = [[LoginViewController alloc] init];
            [UIView transitionWithView:window duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                window.rootViewController = loginVC;
            } completion:nil];
        }
    });
}

#pragma mark - Helpers

- (void)showAlert:(NSString *)title message:(nullable NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSString *)countryNameForCountryCode:(NSString *)countryCode {
    if (countryCode.length == 0) { return nil; }
    NSDictionary *map = @{
        @"86": @"中国", @"1": @"美国", @"44": @"英国", @"81": @"日本",
        @"82": @"韩国", @"33": @"法国", @"49": @"德国", @"91": @"印度",
        @"61": @"澳大利亚", @"65": @"新加坡", @"852": @"中国香港", @"886": @"中国台湾",
    };
    return map[countryCode] ?: countryCode;
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3; // 设备列表 / 家庭管理 / 添加设备
        case 1: return 4; // 云同步 / 转写偏好 / 自定义模板 / 权限与AI授权
        case 2: return 3; // 修改昵称 / 灌流调试 / 导出日志
        case 3: return 1; // 退出登录
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"设备与家庭";
        case 1: return @"AI 音频设置";
        case 2: return @"账号与诊断";
        default: return nil;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return section == 3 ? 12.0 : 34.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 3) {
        UITableViewCell *logoutCell = [tableView dequeueReusableCellWithIdentifier:@"LogoutCell"];
        if (!logoutCell) {
            logoutCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"LogoutCell"];
        }
        logoutCell.backgroundColor = [AINativeTheme cardBackgroundColor];
        logoutCell.textLabel.text = @"退出登录";
        logoutCell.textLabel.font = [AINativeTheme cardTitleFont];
        logoutCell.textLabel.textColor = [AINativeTheme dangerColor];
        logoutCell.textLabel.textAlignment = NSTextAlignmentCenter;
        return logoutCell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MineMenuCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"MineMenuCell"];
    }
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    cell.textLabel.font = [AINativeTheme cardTitleFont];
    cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
    cell.detailTextLabel.font = [AINativeTheme calloutFont];
    cell.detailTextLabel.textColor = [AINativeTheme textTertiaryColor];
    cell.detailTextLabel.text = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    NSString *iconName = nil;
    UIColor *iconColor = [AINativeTheme primaryColor];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"设备列表";
            iconName = @"headphones";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"家庭管理";
            iconName = @"house";
        } else {
            cell.textLabel.text = @"添加设备 / 配网";
            iconName = @"plus.circle";
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"云同步设置";
            cell.detailTextLabel.text = self.cloudSyncEnabled ? @"已开启" : @"已关闭";
            iconName = @"icloud";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"转写偏好与词库";
            iconName = @"text.badge.checkmark";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"自定义总结模板";
            iconName = @"doc.text";
        } else {
            cell.textLabel.text = @"系统权限与设备能力";
            iconName = @"lock.shield";
        }
    } else if (indexPath.section == 2) {
        iconColor = [AINativeTheme textSecondaryColor];
        if (indexPath.row == 0) {
            cell.textLabel.text = @"修改昵称";
            iconName = @"pencil";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"灌流调试";
            iconName = @"waveform.path.ecg";
        } else {
            cell.textLabel.text = @"导出诊断日志";
            iconName = @"square.and.arrow.up";
        }
    }

    if (iconName) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIFontWeightMedium];
        cell.imageView.image = [UIImage systemImageNamed:iconName withConfiguration:cfg];
        cell.imageView.tintColor = iconColor;
    }
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            [self openDeviceManagement];
        } else if (indexPath.row == 1) {
            [self openFamilyManagement];
        } else {
            [self openAddDeviceSheet:cell];
        }
    } else if (indexPath.section == 1) {
        UIViewController *vc = nil;
        if (indexPath.row == 0) {
            vc = [[MineCloudSyncViewController alloc] init];
        } else if (indexPath.row == 1) {
            vc = [[MinePreferencesViewController alloc] init];
        } else if (indexPath.row == 2) {
            vc = [[MineCustomTemplatesViewController alloc] init];
        } else {
            vc = [[MinePermissionsViewController alloc] init];
        }
        vc.hidesBottomBarWhenPushed = YES;
        [self.navigationController pushViewController:vc animated:YES];
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            [self editNickname];
        } else if (indexPath.row == 1) {
            [self openDebugTool];
        } else {
            [self exportDiagnosticLog:cell];
        }
    } else if (indexPath.section == 3) {
        [self confirmLogout];
    }
}

@end

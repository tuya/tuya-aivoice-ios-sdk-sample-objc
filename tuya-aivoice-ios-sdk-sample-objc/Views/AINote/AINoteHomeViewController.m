//
//  AINoteHomeViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteHomeViewController.h"
#import "AINoteTheme.h"
#import "AINativeSelectionPopup.h"
#import "AINoteCategoryBar.h"
#import "AINoteFileCell.h"
#import "AINoteRecordingBannerView.h"
#import "AINoteRecordingViewController.h"
#import "AINoteDetailViewController.h"
#import "AINoteToolsViewController.h"
#import "AITranslateSimultaneousViewController.h"
#import "MineBenefitsViewController.h"
#import "DeviceService.h"
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>
#import <TUniAudioDetectManager/ThingAudioNoteManager.h>
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>

@interface AINoteGradientCardButton : UIControl
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
- (void)applyGradientColors:(NSArray<UIColor *> *)colors;
@end

@implementation AINoteGradientCardButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.layer.cornerRadius = 20;
        self.layer.masksToBounds = YES;

        _gradientLayer = [CAGradientLayer layer];
        _gradientLayer.startPoint = CGPointMake(0.0, 0.0);
        _gradientLayer.endPoint = CGPointMake(1.0, 1.0);
        [self.layer insertSublayer:_gradientLayer atIndex:0];

        _iconView = [[UIImageView alloc] init];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.tintColor = UIColor.whiteColor;
        _iconView.userInteractionEnabled = NO;
        _iconView.translatesAutoresizingMaskIntoConstraints = NO;

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
        _titleLabel.textColor = UIColor.whiteColor;
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        _titleLabel.userInteractionEnabled = NO;
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_iconView, _titleLabel]];
        stack.axis = UILayoutConstraintAxisVertical;
        stack.alignment = UIStackViewAlignmentCenter;
        stack.spacing = 8;
        stack.userInteractionEnabled = NO;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:stack];

        [NSLayoutConstraint activateConstraints:@[
            [stack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [stack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_iconView.widthAnchor constraintEqualToConstant:30],
            [_iconView.heightAnchor constraintEqualToConstant:30],
        ]];
    }
    return self;
}

- (void)applyGradientColors:(NSArray<UIColor *> *)colors {
    NSMutableArray *cgColors = [NSMutableArray arrayWithCapacity:colors.count];
    for (UIColor *c in colors) {
        [cgColors addObject:(__bridge id)c.CGColor];
    }
    self.gradientLayer.colors = cgColors;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.gradientLayer.frame = self.bounds;
    self.gradientLayer.cornerRadius = self.layer.cornerRadius;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15 animations:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.97, 0.97) : CGAffineTransformIdentity;
        self.alpha = highlighted ? 0.92 : 1.0;
    }];
}

@end

@interface AINoteHomeViewController () <
    UITableViewDataSource,
    UITableViewDelegate,
    UISearchBarDelegate,
    ThingAudioRecordSyncManagerDelegate,
    ThingAudioRecordFolderManageDelegate,
    ThingAudioRecordFileTransferManagerDelegate
>

@property (nonatomic, copy, nullable) NSString *activeDeviceId;
@property (nonatomic, copy, nullable) NSString *activeDeviceName;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;
@property (nonatomic, assign) NSUInteger pendingOfflineCount;

// Header & Hero
@property (nonatomic, strong) UIView *topHeaderView;
@property (nonatomic, strong) UILabel *headerTitleLabel;
@property (nonatomic, strong) UIButton *earphoneReconnectButton;
@property (nonatomic, strong) UIButton *pointsPillButton;
@property (nonatomic, assign) BOOL isReconnectingEarphone;
@property (nonatomic, strong) AINoteGradientCardButton *startRecordCard;
@property (nonatomic, strong) AINoteGradientCardButton *callRecordCard;
@property (nonatomic, strong) UIControl *importAudioCard;
@property (nonatomic, strong) UIButton *filterDropdownButton;
@property (nonatomic, strong) UIButton *searchToggleButton;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSLayoutConstraint *searchBarHeightConstraint;
@property (nonatomic, assign) BOOL searchExpanded;
@property (nonatomic, strong) AINoteRecordingBannerView *recordingBanner;
@property (nonatomic, strong) NSLayoutConstraint *heroRowHeightConstraint;
@property (nonatomic, strong) NSLayoutConstraint *bannerHeightConstraint;
@property (nonatomic, strong) NSLayoutConstraint *importAudioHeightConstraint;
@property (nonatomic, strong) NSLayoutConstraint *importTopToHeroConstraint;
@property (nonatomic, strong) NSLayoutConstraint *importTopToBannerConstraint;
@property (nonatomic, assign) BOOL bannerIsCallRecording;
@property (nonatomic, copy, nullable) NSString *bannerTaskDeviceId;

// List
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) UIView *emptyStateView;
@property (nonatomic, strong) UILabel *emptyLabel;

// Data
@property (nonatomic, copy) NSArray<AINoteCategoryItem *> *categoryItems;
@property (nonatomic, copy) NSString *selectedCategoryId;
@property (nonatomic, assign) AINoteCategoryType selectedCategoryType;
@property (nonatomic, copy) NSString *selectedCategoryTitle;
@property (nonatomic, copy) NSArray<ThingAudioRecordFile *> *files;
@property (nonatomic, copy) NSArray<ThingAudioRecordSearchMixResultItem *> *searchResults;
@property (nonatomic, copy) NSString *searchKeyword;
@property (nonatomic, assign) BOOL isSearching;
@property (nonatomic, strong) NSTimer *bannerTimer;
@property (nonatomic, assign) long long bannerDurationMs;
@property (nonatomic, assign) BOOL bannerPaused;

// Multi-select
@property (nonatomic, assign) BOOL isMultiSelectMode;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedFileKeys;
@property (nonatomic, strong) UIView *multiSelectHeaderBar;
@property (nonatomic, strong) UILabel *multiSelectCountLabel;
@property (nonatomic, strong) UIButton *selectAllButton;
@property (nonatomic, strong) UIView *multiSelectBottomBar;
@property (nonatomic, strong) UIButton *batchPrimaryButton;
@property (nonatomic, strong) UIButton *batchDeleteButton;

@end

@implementation AINoteHomeViewController

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    self.selectedCategoryId = ThingAudioRecordFolderStatusIdAll;
    self.selectedCategoryType = AINoteCategoryTypeAll;
    self.selectedCategoryTitle = @"所有文件";
    self.selectedFileKeys = [NSMutableSet set];

    [self setupUI];
    [self registerListeners];
    [self loadDevicesAndInitialData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    [self refreshDevicesWithCompletion:nil];
    [self refreshActiveRecordingBanner];
    [self reloadCategoriesAndFiles];
    [self refreshPointsBadge];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self stopBannerTimer];
}

- (void)dealloc {
    [self stopBannerTimer];
    [[ThingAudioDetectManagerNative sharedInstance] removeSyncListener:self];
    [[ThingAudioNoteManager sharedInstance] removeFolderListener:self];
    if (self.activeDeviceId.length > 0) {
        [[ThingAudioDetectManagerNative sharedInstance] removeOfflineFileListener:self deviceId:self.activeDeviceId];
    }
}

#pragma mark - Listeners

- (void)registerListeners {
    [[ThingAudioDetectManagerNative sharedInstance] addSyncListener:self];
    [[ThingAudioNoteManager sharedInstance] addFolderListener:self];
}

#pragma mark - UI Setup

- (void)setupUI {
    UIColor *bgColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];

    self.topHeaderView = [[UIView alloc] init];
    self.topHeaderView.backgroundColor = bgColor;
    self.topHeaderView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.topHeaderView];

    // Row 1: "AI笔记" + compact earphone status/reconnect pill + purple points pill
    self.headerTitleLabel = [[UILabel alloc] init];
    self.headerTitleLabel.text = @"AI笔记";
    self.headerTitleLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightBold];
    self.headerTitleLabel.textColor = inkColor;
    self.headerTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.earphoneReconnectButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.earphoneReconnectButton.layer.cornerRadius = 15;
    self.earphoneReconnectButton.layer.masksToBounds = YES;
    self.earphoneReconnectButton.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightSemibold];
    self.earphoneReconnectButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.earphoneReconnectButton.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    [self.earphoneReconnectButton setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [self.earphoneReconnectButton addTarget:self action:@selector(handleEarphoneReconnectTapped) forControlEvents:UIControlEventTouchUpInside];
    self.earphoneReconnectButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.pointsPillButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.pointsPillButton.backgroundColor = [UIColor colorWithRed:0xEC/255.0 green:0xE3/255.0 blue:0xFF/255.0 alpha:1.0];
    self.pointsPillButton.layer.cornerRadius = 15;
    self.pointsPillButton.layer.masksToBounds = YES;
    UIImageSymbolConfiguration *sparkleCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold];
    [self.pointsPillButton setImage:[UIImage systemImageNamed:@"sparkle" withConfiguration:sparkleCfg] forState:UIControlStateNormal];
    [self.pointsPillButton setTitle:@" --" forState:UIControlStateNormal];
    UIColor *purpleColor = [UIColor colorWithRed:0x82/255.0 green:0x47/255.0 blue:0xE5/255.0 alpha:1.0];
    [self.pointsPillButton setTitleColor:purpleColor forState:UIControlStateNormal];
    self.pointsPillButton.tintColor = purpleColor;
    self.pointsPillButton.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightSemibold];
    self.pointsPillButton.contentEdgeInsets = UIEdgeInsetsMake(6, 12, 6, 14);
    [self.pointsPillButton addTarget:self action:@selector(handleOpenBenefits) forControlEvents:UIControlEventTouchUpInside];
    self.pointsPillButton.translatesAutoresizingMaskIntoConstraints = NO;

    // Row 2: Hero action cards ("开始录音" blue gradient + "电话录音" green)
    self.startRecordCard = [[AINoteGradientCardButton alloc] init];
    [self.startRecordCard applyGradientColors:@[
        [UIColor colorWithRed:0x22/255.0 green:0x76/255.0 blue:0xFF/255.0 alpha:1.0],
        [UIColor colorWithRed:0x3E/255.0 green:0x8E/255.0 blue:0xFF/255.0 alpha:1.0],
    ]];
    UIImageSymbolConfiguration *heroMicCfg = [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightMedium];
    self.startRecordCard.iconView.image = [UIImage systemImageNamed:@"mic" withConfiguration:heroMicCfg];
    self.startRecordCard.titleLabel.text = @"开始录音";
    [self.startRecordCard addTarget:self action:@selector(handleOpenRecordingScreen) forControlEvents:UIControlEventTouchUpInside];
    self.startRecordCard.translatesAutoresizingMaskIntoConstraints = NO;

    self.callRecordCard = [[AINoteGradientCardButton alloc] init];
    [self.callRecordCard applyGradientColors:@[
        [UIColor colorWithRed:0x63/255.0 green:0xC2/255.0 blue:0x74/255.0 alpha:1.0],
        [UIColor colorWithRed:0x57/255.0 green:0xBC/255.0 blue:0x6C/255.0 alpha:1.0],
    ]];
    UIImageSymbolConfiguration *heroPhoneCfg = [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightMedium];
    self.callRecordCard.iconView.image = [UIImage systemImageNamed:@"phone.badge.waveform" withConfiguration:heroPhoneCfg];
    self.callRecordCard.titleLabel.text = @"电话录音";
    self.callRecordCard.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [self.callRecordCard addTarget:self action:@selector(handleOpenCallRecording) forControlEvents:UIControlEventTouchUpInside];
    self.callRecordCard.translatesAutoresizingMaskIntoConstraints = NO;

    // Row 4: "导入音频" full-width clean white card (shown below hero row only when Pro earphone exists)
    self.importAudioCard = [[UIControl alloc] init];
    self.importAudioCard.backgroundColor = UIColor.whiteColor;
    self.importAudioCard.layer.cornerRadius = 16;
    self.importAudioCard.layer.shadowColor = UIColor.blackColor.CGColor;
    self.importAudioCard.layer.shadowOpacity = 0.025;
    self.importAudioCard.layer.shadowOffset = CGSizeMake(0, 2);
    self.importAudioCard.layer.shadowRadius = 8;
    self.importAudioCard.clipsToBounds = YES;
    [self.importAudioCard addTarget:self action:@selector(handleOpenImportTool) forControlEvents:UIControlEventTouchUpInside];
    self.importAudioCard.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *impCfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium];
    UIImageView *importIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"square.and.arrow.down" withConfiguration:impCfg]];
    importIcon.tintColor = inkColor;
    importIcon.contentMode = UIViewContentModeScaleAspectFit;
    importIcon.userInteractionEnabled = NO;
    importIcon.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *importAccentDot = [[UIView alloc] init];
    importAccentDot.backgroundColor = [AINoteTheme primaryColor];
    importAccentDot.layer.cornerRadius = 3;
    importAccentDot.userInteractionEnabled = NO;
    importAccentDot.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *importLabel = [[UILabel alloc] init];
    importLabel.text = @"导入音频";
    importLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    importLabel.textColor = inkColor;
    importLabel.userInteractionEnabled = NO;
    importLabel.translatesAutoresizingMaskIntoConstraints = NO;

    [self.importAudioCard addSubview:importIcon];
    [self.importAudioCard addSubview:importAccentDot];
    [self.importAudioCard addSubview:importLabel];

    // Row 5: "所有文件 ⌄" dropdown + search magnifying glass icon
    self.filterDropdownButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.filterDropdownButton.tintColor = inkColor;
    [self.filterDropdownButton setTitleColor:inkColor forState:UIControlStateNormal];
    self.filterDropdownButton.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
    [self.filterDropdownButton setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:chevCfg] forState:UIControlStateNormal];
    self.filterDropdownButton.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    self.filterDropdownButton.imageEdgeInsets = UIEdgeInsetsMake(1, 5, 0, -5);
    [self updateFilterDropdownTitle];
    [self.filterDropdownButton addTarget:self action:@selector(handleOpenFilterMenu) forControlEvents:UIControlEventTouchUpInside];
    self.filterDropdownButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.searchToggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *searchCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [self.searchToggleButton setImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:searchCfg] forState:UIControlStateNormal];
    self.searchToggleButton.tintColor = inkColor;
    [self.searchToggleButton addTarget:self action:@selector(handleToggleSearch) forControlEvents:UIControlEventTouchUpInside];
    self.searchToggleButton.translatesAutoresizingMaskIntoConstraints = NO;

    // Collapsible inline search bar
    self.searchBar = [[UISearchBar alloc] init];
    self.searchBar.placeholder = @"搜索标题、转写内容或标签";
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.showsCancelButton = YES;
    self.searchBar.delegate = self;
    self.searchBar.alpha = 0;
    self.searchBar.clipsToBounds = YES;
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;

    // Active recording floating banner (collapsed when inactive)
    self.recordingBanner = [[AINoteRecordingBannerView alloc] init];
    self.recordingBanner.hidden = YES;
    self.recordingBanner.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    self.recordingBanner.onTap = ^{
        [weakSelf handleRecordingBannerTapped];
    };

    [self.topHeaderView addSubview:self.headerTitleLabel];
    [self.topHeaderView addSubview:self.earphoneReconnectButton];
    [self.topHeaderView addSubview:self.pointsPillButton];
    [self.topHeaderView addSubview:self.startRecordCard];
    [self.topHeaderView addSubview:self.callRecordCard];
    [self.topHeaderView addSubview:self.importAudioCard];
    [self.topHeaderView addSubview:self.filterDropdownButton];
    [self.topHeaderView addSubview:self.searchToggleButton];
    [self.topHeaderView addSubview:self.searchBar];
    [self.topHeaderView addSubview:self.recordingBanner];

    // Table View
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.contentInset = UIEdgeInsetsMake(2, 0, 20, 0);
    [self.tableView registerClass:[AINoteFileCell class] forCellReuseIdentifier:[AINoteFileCell reuseIdentifier]];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    self.refreshControl.tintColor = [AINoteTheme primaryColor];
    [self.refreshControl addTarget:self action:@selector(handlePullToRefresh) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = self.refreshControl;

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleFileLongPress:)];
    longPress.minimumPressDuration = 0.4;
    [self.tableView addGestureRecognizer:longPress];

    // Multi-select header bar (overlaid on filter dropdown row when active)
    self.multiSelectHeaderBar = [[UIView alloc] init];
    self.multiSelectHeaderBar.backgroundColor = bgColor;
    self.multiSelectHeaderBar.hidden = YES;
    self.multiSelectHeaderBar.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *cancelSelectBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [cancelSelectBtn setTitle:@"取消" forState:UIControlStateNormal];
    [cancelSelectBtn setTitleColor:inkColor forState:UIControlStateNormal];
    cancelSelectBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    [cancelSelectBtn addTarget:self action:@selector(exitMultiSelectMode) forControlEvents:UIControlEventTouchUpInside];
    cancelSelectBtn.translatesAutoresizingMaskIntoConstraints = NO;

    self.multiSelectCountLabel = [[UILabel alloc] init];
    self.multiSelectCountLabel.text = @"已选 0 项";
    self.multiSelectCountLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.multiSelectCountLabel.textColor = inkColor;
    self.multiSelectCountLabel.textAlignment = NSTextAlignmentCenter;
    self.multiSelectCountLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.selectAllButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.selectAllButton setTitle:@"全选" forState:UIControlStateNormal];
    [self.selectAllButton setTitleColor:[AINoteTheme primaryColor] forState:UIControlStateNormal];
    self.selectAllButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    [self.selectAllButton addTarget:self action:@selector(handleToggleSelectAll) forControlEvents:UIControlEventTouchUpInside];
    self.selectAllButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.multiSelectHeaderBar addSubview:cancelSelectBtn];
    [self.multiSelectHeaderBar addSubview:self.multiSelectCountLabel];
    [self.multiSelectHeaderBar addSubview:self.selectAllButton];
    [self.topHeaderView addSubview:self.multiSelectHeaderBar];

    // Multi-select floating bottom action bar
    self.multiSelectBottomBar = [[UIView alloc] init];
    self.multiSelectBottomBar.backgroundColor = UIColor.whiteColor;
    self.multiSelectBottomBar.layer.cornerRadius = 18;
    self.multiSelectBottomBar.layer.shadowColor = UIColor.blackColor.CGColor;
    self.multiSelectBottomBar.layer.shadowOpacity = 0.12;
    self.multiSelectBottomBar.layer.shadowOffset = CGSizeMake(0, 6);
    self.multiSelectBottomBar.layer.shadowRadius = 18;
    self.multiSelectBottomBar.hidden = YES;
    self.multiSelectBottomBar.translatesAutoresizingMaskIntoConstraints = NO;

    self.batchPrimaryButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.batchPrimaryButton setTitle:@"移动" forState:UIControlStateNormal];
    [self.batchPrimaryButton setTitleColor:[AINoteTheme primaryColor] forState:UIControlStateNormal];
    [self.batchPrimaryButton setTitleColor:[AINoteTheme textDisabledColor] forState:UIControlStateDisabled];
    self.batchPrimaryButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [self.batchPrimaryButton addTarget:self action:@selector(handleBatchPrimaryAction) forControlEvents:UIControlEventTouchUpInside];
    self.batchPrimaryButton.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *batchDivider = [[UIView alloc] init];
    batchDivider.backgroundColor = [UIColor colorWithRed:0xEC/255.0 green:0xEE/255.0 blue:0xF2/255.0 alpha:1.0];
    batchDivider.translatesAutoresizingMaskIntoConstraints = NO;

    self.batchDeleteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.batchDeleteButton setTitle:@"删除" forState:UIControlStateNormal];
    [self.batchDeleteButton setTitleColor:[AINoteTheme dangerColor] forState:UIControlStateNormal];
    [self.batchDeleteButton setTitleColor:[AINoteTheme textDisabledColor] forState:UIControlStateDisabled];
    self.batchDeleteButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [self.batchDeleteButton addTarget:self action:@selector(handleBatchDeleteAction) forControlEvents:UIControlEventTouchUpInside];
    self.batchDeleteButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.multiSelectBottomBar addSubview:self.batchPrimaryButton];
    [self.multiSelectBottomBar addSubview:batchDivider];
    [self.multiSelectBottomBar addSubview:self.batchDeleteButton];
    [self.view addSubview:self.multiSelectBottomBar];

    // Empty state
    self.emptyStateView = [[UIView alloc] init];
    self.emptyStateView.hidden = YES;
    self.emptyStateView.userInteractionEnabled = NO;
    self.emptyStateView.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *emptyCfg = [UIImageSymbolConfiguration configurationWithPointSize:40 weight:UIImageSymbolWeightLight];
    UIImageView *emptyIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform.badge.mic" withConfiguration:emptyCfg]];
    emptyIcon.tintColor = [AINoteTheme textDisabledColor];
    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.text = @"暂无录音记录，点击上方按钮开始录音";
    self.emptyLabel.font = [UIFont systemFontOfSize:14];
    self.emptyLabel.textColor = [AINoteTheme textTertiaryColor];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    UIStackView *emptyStack = [[UIStackView alloc] initWithArrangedSubviews:@[emptyIcon, self.emptyLabel]];
    emptyStack.axis = UILayoutConstraintAxisVertical;
    emptyStack.alignment = UIStackViewAlignmentCenter;
    emptyStack.spacing = 10;
    emptyStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.emptyStateView addSubview:emptyStack];
    [self.view addSubview:self.emptyStateView];

    self.searchBarHeightConstraint = [self.searchBar.heightAnchor constraintEqualToConstant:0];
    self.heroRowHeightConstraint = [self.startRecordCard.heightAnchor constraintEqualToConstant:106];
    self.bannerHeightConstraint = [self.recordingBanner.heightAnchor constraintEqualToConstant:0];
    self.importAudioHeightConstraint = [self.importAudioCard.heightAnchor constraintEqualToConstant:0];
    self.importTopToHeroConstraint = [self.importAudioCard.topAnchor constraintEqualToAnchor:self.startRecordCard.bottomAnchor constant:0];
    self.importTopToBannerConstraint = [self.importAudioCard.topAnchor constraintEqualToAnchor:self.recordingBanner.bottomAnchor constant:0];
    self.importTopToBannerConstraint.active = NO;

    [NSLayoutConstraint activateConstraints:@[
        [self.topHeaderView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.topHeaderView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.topHeaderView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

        // Title + Earphone Reconnect pill + Points pill
        [self.headerTitleLabel.topAnchor constraintEqualToAnchor:self.topHeaderView.topAnchor constant:8],
        [self.headerTitleLabel.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],

        [self.pointsPillButton.centerYAnchor constraintEqualToAnchor:self.headerTitleLabel.centerYAnchor],
        [self.pointsPillButton.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-16],
        [self.pointsPillButton.heightAnchor constraintEqualToConstant:30],

        [self.earphoneReconnectButton.centerYAnchor constraintEqualToAnchor:self.headerTitleLabel.centerYAnchor],
        [self.earphoneReconnectButton.trailingAnchor constraintEqualToAnchor:self.pointsPillButton.leadingAnchor constant:-8],
        [self.earphoneReconnectButton.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.headerTitleLabel.trailingAnchor constant:10],
        [self.earphoneReconnectButton.heightAnchor constraintEqualToConstant:30],
        [self.earphoneReconnectButton.widthAnchor constraintLessThanOrEqualToConstant:148],

        // Hero action row (collapsed when recording is active/paused)
        [self.startRecordCard.topAnchor constraintEqualToAnchor:self.headerTitleLabel.bottomAnchor constant:16],
        [self.startRecordCard.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],
        self.heroRowHeightConstraint,

        [self.callRecordCard.topAnchor constraintEqualToAnchor:self.startRecordCard.topAnchor],
        [self.callRecordCard.leadingAnchor constraintEqualToAnchor:self.startRecordCard.trailingAnchor constant:12],
        [self.callRecordCard.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-16],
        [self.callRecordCard.heightAnchor constraintEqualToAnchor:self.startRecordCard.heightAnchor],
        [self.callRecordCard.widthAnchor constraintEqualToAnchor:self.startRecordCard.widthAnchor multiplier:0.38],

        // Active recording hero card (replaces hero action row when active/paused)
        [self.recordingBanner.topAnchor constraintEqualToAnchor:self.headerTitleLabel.bottomAnchor constant:16],
        [self.recordingBanner.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],
        [self.recordingBanner.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-16],
        self.bannerHeightConstraint,

        // Import audio card (dynamically anchored to hero row or recording card)
        self.importTopToHeroConstraint,
        [self.importAudioCard.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],
        [self.importAudioCard.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-16],
        self.importAudioHeightConstraint,

        [importIcon.leadingAnchor constraintEqualToAnchor:self.importAudioCard.leadingAnchor constant:18],
        [importIcon.centerYAnchor constraintEqualToAnchor:self.importAudioCard.centerYAnchor],
        [importIcon.widthAnchor constraintEqualToConstant:24],
        [importIcon.heightAnchor constraintEqualToConstant:24],

        [importAccentDot.widthAnchor constraintEqualToConstant:6],
        [importAccentDot.heightAnchor constraintEqualToConstant:6],
        [importAccentDot.trailingAnchor constraintEqualToAnchor:importIcon.trailingAnchor constant:2],
        [importAccentDot.bottomAnchor constraintEqualToAnchor:importIcon.bottomAnchor constant:1],

        [importLabel.leadingAnchor constraintEqualToAnchor:importIcon.trailingAnchor constant:12],
        [importLabel.centerYAnchor constraintEqualToAnchor:self.importAudioCard.centerYAnchor],

        // Section header
        [self.filterDropdownButton.topAnchor constraintEqualToAnchor:self.importAudioCard.bottomAnchor constant:16],
        [self.filterDropdownButton.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],
        [self.filterDropdownButton.heightAnchor constraintEqualToConstant:34],

        [self.searchToggleButton.centerYAnchor constraintEqualToAnchor:self.filterDropdownButton.centerYAnchor],
        [self.searchToggleButton.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-14],
        [self.searchToggleButton.widthAnchor constraintEqualToConstant:36],
        [self.searchToggleButton.heightAnchor constraintEqualToConstant:36],

        // Collapsible search bar
        [self.searchBar.topAnchor constraintEqualToAnchor:self.filterDropdownButton.bottomAnchor constant:2],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:8],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-8],
        self.searchBarHeightConstraint,
        [self.searchBar.bottomAnchor constraintEqualToAnchor:self.topHeaderView.bottomAnchor constant:-6],

        // Table
        [self.tableView.topAnchor constraintEqualToAnchor:self.topHeaderView.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        // Empty state
        [self.emptyStateView.centerXAnchor constraintEqualToAnchor:self.tableView.centerXAnchor],
        [self.emptyStateView.centerYAnchor constraintEqualToAnchor:self.tableView.centerYAnchor constant:-20],
        [emptyStack.topAnchor constraintEqualToAnchor:self.emptyStateView.topAnchor],
        [emptyStack.bottomAnchor constraintEqualToAnchor:self.emptyStateView.bottomAnchor],
        [emptyStack.leadingAnchor constraintEqualToAnchor:self.emptyStateView.leadingAnchor],
        [emptyStack.trailingAnchor constraintEqualToAnchor:self.emptyStateView.trailingAnchor],

        // Multi-select header bar
        [self.multiSelectHeaderBar.topAnchor constraintEqualToAnchor:self.filterDropdownButton.topAnchor constant:-2],
        [self.multiSelectHeaderBar.bottomAnchor constraintEqualToAnchor:self.filterDropdownButton.bottomAnchor constant:2],
        [self.multiSelectHeaderBar.leadingAnchor constraintEqualToAnchor:self.topHeaderView.leadingAnchor constant:16],
        [self.multiSelectHeaderBar.trailingAnchor constraintEqualToAnchor:self.topHeaderView.trailingAnchor constant:-16],

        [cancelSelectBtn.leadingAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.leadingAnchor],
        [cancelSelectBtn.centerYAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.centerYAnchor],

        [self.multiSelectCountLabel.centerXAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.centerXAnchor],
        [self.multiSelectCountLabel.centerYAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.centerYAnchor],

        [self.selectAllButton.trailingAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.trailingAnchor],
        [self.selectAllButton.centerYAnchor constraintEqualToAnchor:self.multiSelectHeaderBar.centerYAnchor],

        // Multi-select bottom action bar
        [self.multiSelectBottomBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.multiSelectBottomBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.multiSelectBottomBar.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
        [self.multiSelectBottomBar.heightAnchor constraintEqualToConstant:54],

        [batchDivider.centerXAnchor constraintEqualToAnchor:self.multiSelectBottomBar.centerXAnchor],
        [batchDivider.centerYAnchor constraintEqualToAnchor:self.multiSelectBottomBar.centerYAnchor],
        [batchDivider.widthAnchor constraintEqualToConstant:1],
        [batchDivider.heightAnchor constraintEqualToConstant:24],

        [self.batchPrimaryButton.leadingAnchor constraintEqualToAnchor:self.multiSelectBottomBar.leadingAnchor],
        [self.batchPrimaryButton.trailingAnchor constraintEqualToAnchor:batchDivider.leadingAnchor],
        [self.batchPrimaryButton.topAnchor constraintEqualToAnchor:self.multiSelectBottomBar.topAnchor],
        [self.batchPrimaryButton.bottomAnchor constraintEqualToAnchor:self.multiSelectBottomBar.bottomAnchor],

        [self.batchDeleteButton.leadingAnchor constraintEqualToAnchor:batchDivider.trailingAnchor],
        [self.batchDeleteButton.trailingAnchor constraintEqualToAnchor:self.multiSelectBottomBar.trailingAnchor],
        [self.batchDeleteButton.topAnchor constraintEqualToAnchor:self.multiSelectBottomBar.topAnchor],
        [self.batchDeleteButton.bottomAnchor constraintEqualToAnchor:self.multiSelectBottomBar.bottomAnchor],
    ]];

    [self updateHeroSecondaryModeUI];
}

#pragma mark - Pro Earphone Helpers (Aligned with AINote Modes/index.tsx)

- (nullable NSDictionary *)jsonDictFromConfigMeta:(nullable id)rawValue {
    if ([rawValue isKindOfClass:[NSDictionary class]]) { return (NSDictionary *)rawValue; }
    NSData *data = nil;
    if ([rawValue isKindOfClass:[NSString class]]) {
        data = [(NSString *)rawValue dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([rawValue isKindOfClass:[NSData class]]) {
        data = (NSData *)rawValue;
    }
    if (data.length == 0) { return nil; }
    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    return (!err && [obj isKindOfClass:[NSDictionary class]]) ? (NSDictionary *)obj : nil;
}

- (BOOL)isProEarphoneDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    NSDictionary *dict = [self jsonDictFromConfigMeta:device.configMetas[@"tyabiw4jrd"]];
    id rawType = dict[@"product_type"];
    if (![rawType isKindOfClass:[NSString class]] || ![(NSString *)rawType isEqualToString:@"pro_version"]) {
        return NO;
    }
    id supportVal = device.configMetas[@"tyabim4spe"];
    return ([supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1);
}

- (BOOL)isDeviceCurrentlyOnline:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    if (device.devId.length > 0) {
        ThingSmartDeviceModel *liveModel = [ThingSmartDevice deviceWithDeviceId:device.devId].deviceModel;
        if (liveModel) {
            return liveModel.isOnline;
        }
    }
    return device.isOnline;
}

- (NSArray<ThingSmartDeviceModel *> *)proEarphoneDevices {
    NSMutableArray<ThingSmartDeviceModel *> *list = [NSMutableArray array];
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([self isProEarphoneDevice:d]) {
            ThingSmartDeviceModel *liveModel = (d.devId.length > 0) ? [ThingSmartDevice deviceWithDeviceId:d.devId].deviceModel : nil;
            [list addObject:(liveModel ?: d)];
        }
    }
    [list sortUsingComparator:^NSComparisonResult(ThingSmartDeviceModel *a, ThingSmartDeviceModel *b) {
        BOOL aOnline = [self isDeviceCurrentlyOnline:a];
        BOOL bOnline = [self isDeviceCurrentlyOnline:b];
        if (aOnline != bOnline) {
            return aOnline ? NSOrderedAscending : NSOrderedDescending;
        }
        return NSOrderedSame;
    }];
    return [list copy];
}

- (BOOL)hasProEarphone {
    return [self proEarphoneDevices].count > 0;
}

- (nullable ThingSmartDeviceModel *)onlineProEarphoneDevice {
    ThingSmartDeviceModel *current = [self currentDeviceModel];
    if (current && [self isProEarphoneDevice:current] && [self isDeviceCurrentlyOnline:current]) {
        ThingSmartDeviceModel *live = [ThingSmartDevice deviceWithDeviceId:current.devId].deviceModel;
        return live ?: current;
    }
    for (ThingSmartDeviceModel *d in [self proEarphoneDevices]) {
        if ([self isDeviceCurrentlyOnline:d]) {
            return d;
        }
    }
    return nil;
}

- (void)updateHeroSecondaryModeUI {
    BOOL hasPro = [self hasProEarphone];
    BOOL isRecordingBannerShown = !self.recordingBanner.hidden;
    UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightMedium];
    if (hasPro) {
        self.callRecordCard.iconView.image = [UIImage systemImageNamed:@"phone.badge.waveform" withConfiguration:iconCfg];
        self.callRecordCard.titleLabel.text = @"电话录音";
    } else {
        self.callRecordCard.iconView.image = [UIImage systemImageNamed:@"square.and.arrow.down" withConfiguration:iconCfg];
        self.callRecordCard.titleLabel.text = @"导入音频";
    }
    BOOL showImportRow = (!isRecordingBannerShown && hasPro);
    self.importAudioCard.hidden = !showImportRow;
    self.importAudioHeightConstraint.constant = showImportRow ? 56 : 0;
    self.importTopToHeroConstraint.constant = showImportRow ? 14 : 0;
    self.importTopToBannerConstraint.constant = 0;
    [self updateEarphoneReconnectPillUI];
}

- (NSArray<ThingSmartDeviceModel *> *)earphoneDevices {
    DeviceService *svc = [DeviceService sharedInstance];
    NSMutableArray<ThingSmartDeviceModel *> *list = [NSMutableArray array];
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([svc isEarphoneDevice:d]) {
            ThingSmartDeviceModel *live = (d.devId.length > 0) ? [ThingSmartDevice deviceWithDeviceId:d.devId].deviceModel : nil;
            [list addObject:(live ?: d)];
        }
    }
    [list sortUsingComparator:^NSComparisonResult(ThingSmartDeviceModel *a, ThingSmartDeviceModel *b) {
        BOOL aOnline = [self isDeviceCurrentlyOnline:a];
        BOOL bOnline = [self isDeviceCurrentlyOnline:b];
        if (aOnline != bOnline) {
            return aOnline ? NSOrderedAscending : NSOrderedDescending;
        }
        return NSOrderedSame;
    }];
    return [list copy];
}

- (void)updateEarphoneReconnectPillUI {
    if (!self.earphoneReconnectButton) { return; }
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIImageSymbolWeightSemibold];
    if (self.isReconnectingEarphone) {
        self.earphoneReconnectButton.backgroundColor = [UIColor colorWithRed:0xEA/255.0 green:0xF2/255.0 blue:0xFF/255.0 alpha:1.0];
        UIColor *blue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
        self.earphoneReconnectButton.tintColor = blue;
        [self.earphoneReconnectButton setTitleColor:blue forState:UIControlStateNormal];
        [self.earphoneReconnectButton setImage:[UIImage systemImageNamed:@"arrow.triangle.2.circlepath" withConfiguration:cfg] forState:UIControlStateNormal];
        [self.earphoneReconnectButton setTitle:@" 回连中" forState:UIControlStateNormal];
        return;
    }

    NSArray<ThingSmartDeviceModel *> *earphones = [self earphoneDevices];
    ThingSmartDeviceModel *onlineEar = nil;
    for (ThingSmartDeviceModel *d in earphones) {
        if ([self isDeviceCurrentlyOnline:d]) {
            onlineEar = d;
            break;
        }
    }

    if (onlineEar) {
        UIColor *green = [UIColor colorWithRed:0x15/255.0 green:0x80/255.0 blue:0x3D/255.0 alpha:1.0];
        self.earphoneReconnectButton.backgroundColor = [UIColor colorWithRed:0xE8/255.0 green:0xF7/255.0 blue:0xEE/255.0 alpha:1.0];
        self.earphoneReconnectButton.tintColor = green;
        [self.earphoneReconnectButton setTitleColor:green forState:UIControlStateNormal];
        [self.earphoneReconnectButton setImage:[UIImage systemImageNamed:@"airpodspro" withConfiguration:cfg] forState:UIControlStateNormal];
        NSString *name = onlineEar.name.length > 0 ? onlineEar.name : @"已连接";
        [self.earphoneReconnectButton setTitle:[NSString stringWithFormat:@" %@", name] forState:UIControlStateNormal];
    } else if (earphones.count > 0) {
        UIColor *orange = [UIColor colorWithRed:0xC2/255.0 green:0x59/255.0 blue:0x0A/255.0 alpha:1.0];
        self.earphoneReconnectButton.backgroundColor = [UIColor colorWithRed:0xFF/255.0 green:0xF1/255.0 blue:0xE6/255.0 alpha:1.0];
        self.earphoneReconnectButton.tintColor = orange;
        [self.earphoneReconnectButton setTitleColor:orange forState:UIControlStateNormal];
        [self.earphoneReconnectButton setImage:[UIImage systemImageNamed:@"arrow.triangle.2.circlepath" withConfiguration:cfg] forState:UIControlStateNormal];
        [self.earphoneReconnectButton setTitle:@" 回连耳机" forState:UIControlStateNormal];
    } else {
        UIColor *gray = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];
        self.earphoneReconnectButton.backgroundColor = [UIColor colorWithRed:0xEC/255.0 green:0xEE/255.0 blue:0xF2/255.0 alpha:1.0];
        self.earphoneReconnectButton.tintColor = gray;
        [self.earphoneReconnectButton setTitleColor:gray forState:UIControlStateNormal];
        [self.earphoneReconnectButton setImage:[UIImage systemImageNamed:@"airpodspro" withConfiguration:cfg] forState:UIControlStateNormal];
        [self.earphoneReconnectButton setTitle:@" 刷新设备" forState:UIControlStateNormal];
    }
}

- (void)handleEarphoneReconnectTapped {
    __weak typeof(self) weakSelf = self;
    DeviceService *svc = [DeviceService sharedInstance];
    NSArray<ThingSmartDeviceModel *> *earphones = [self earphoneDevices];
    NSMutableArray<AINativeSelectionSection *> *sections = [NSMutableArray array];

    if (earphones.count > 0) {
        NSMutableArray<AINativeSelectionItem *> *devItems = [NSMutableArray array];
        for (ThingSmartDeviceModel *d in earphones) {
            BOOL online = [self isDeviceCurrentlyOnline:d];
            NSString *typeName = [svc displayTypeNameForDevice:d];
            NSString *subtitle = online
                ? [NSString stringWithFormat:@"%@ · 在线（点击切换/重连）", typeName]
                : [NSString stringWithFormat:@"%@ · 离线（点击主动回连）", typeName];
            BOOL selected = (self.activeDeviceId.length > 0 && [d.devId isEqualToString:self.activeDeviceId]);
            [devItems addObject:[AINativeSelectionItem itemWithTitle:(d.name.length > 0 ? d.name : @"未命名耳机")
                                                           subtitle:subtitle
                                                           iconName:@"airpodspro"
                                                           selected:selected
                                                            handler:^{
                [weakSelf selectDevice:d];
                [weakSelf reconnectSingleEarphone:d];
            }]];
        }
        [sections addObject:[AINativeSelectionSection sectionWithTitle:@"我的耳机" items:devItems]];
    }

    NSArray<AINativeSelectionItem *> *quickItems = @[
        [AINativeSelectionItem itemWithTitle:@"扫描并回连附近耳机"
                                    subtitle:@"自动搜索已绑定且处于开机/开盖状态的设备"
                                    iconName:@"dot.radiowaves.left.and.right"
                                    selected:NO
                                     handler:^{
            [weakSelf scanAndReconnectEarphones];
        }],
        [AINativeSelectionItem itemWithTitle:@"刷新设备列表与状态"
                                    subtitle:@"从云端拉取最新在线状态"
                                    iconName:@"arrow.clockwise"
                                    selected:NO
                                     handler:^{
            [weakSelf refreshDevicesFromCloudWithToast:YES];
        }],
    ];
    [sections addObject:[AINativeSelectionSection sectionWithTitle:@"蓝牙回连与同步" items:quickItems]];

    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"耳机连接与回连"
                                                  subtitle:@"可一键主动回连蓝牙耳机或刷新最新状态"
                                                  sections:sections];
}

- (void)reconnectSingleEarphone:(ThingSmartDeviceModel *)device {
    if (!device) { return; }
    self.isReconnectingEarphone = YES;
    [self updateEarphoneReconnectPillUI];
    [self showToast:[NSString stringWithFormat:@"正在回连 %@...", device.name ?: @"耳机"]];

    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] reconnectDevice:device success:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isReconnectingEarphone = NO;
        [self selectDevice:device];
        [self updateEarphoneReconnectPillUI];
        [self showToast:[NSString stringWithFormat:@"%@ 已回连", device.name ?: @"耳机"]];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [weakSelf refreshDevicesFromCloudWithToast:NO];
        });
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isReconnectingEarphone = NO;
        [self updateEarphoneReconnectPillUI];
        [self showToast:error.localizedDescription ?: @"回连失败，请确认耳机已开盖并在附近"];
    }];
}

- (void)scanAndReconnectEarphones {
    self.isReconnectingEarphone = YES;
    [self updateEarphoneReconnectPillUI];
    [self showToast:@"正在扫描并回连附近耳机..."];

    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] scanAndReconnectActiveDevicesWithTimeout:12.0 onDeviceFound:^(NSString *devId) {
        (void)devId;
        [weakSelf refreshDevicesWithCompletion:nil];
    } completion:^(NSUInteger foundCount) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isReconnectingEarphone = NO;
        [self refreshDevicesFromCloudWithToast:NO];
        if (foundCount > 0) {
            [self showToast:[NSString stringWithFormat:@"已发现并尝试回连 %lu 台设备", (unsigned long)foundCount]];
        } else {
            [self showToast:@"未发现附近可回连的已绑定耳机"];
        }
    }];
}

- (void)refreshDevicesFromCloudWithToast:(BOOL)showToast {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] refreshDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.devices = deviceList ?: @[];
        [self updateHeroSecondaryModeUI];
        [self refreshActiveRecordingBanner];
        if (showToast) {
            [self showToast:[NSString stringWithFormat:@"已刷新（%lu 台设备）", (unsigned long)self.devices.count]];
        }
    } failure:^(NSError * _Nonnull error) {
        if (showToast) {
            [weakSelf showToast:error.localizedDescription ?: @"刷新设备失败"];
        }
    }];
}

#pragma mark - Data Loading

- (void)refreshPointsBadge {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioBenefitsManager sharedInstance] getUserQuotaDetailWithSuccess:^(ThingAudioUserQuotaDetail * _Nonnull detail) {
        NSString *text = [NSString stringWithFormat:@" %.0f", MAX(0, detail.remainingPoints)];
        [weakSelf.pointsPillButton setTitle:text forState:UIControlStateNormal];
    } failure:^(NSError * _Nonnull error) {
        ThingAudioAccountBenefits *cached = [ThingAudioBenefitsManager sharedInstance].cachedBenefits;
        if (cached) {
            double totalLeft = 0;
            for (ThingAudioBenefitCard *card in cached.cards) {
                if (![card isExpired] && [card isPointsCard]) {
                    totalLeft += MAX(0, card.left);
                }
            }
            if (totalLeft > 0) {
                [weakSelf.pointsPillButton setTitle:[NSString stringWithFormat:@" %.0f", totalLeft] forState:UIControlStateNormal];
            }
        }
    }];
}

- (void)loadDevicesAndInitialData {
    [self refreshDevicesWithCompletion:nil];
    [self reloadCategoriesAndFiles];
    [self refreshPointsBadge];
}

- (void)refreshDevicesWithCompletion:(nullable dispatch_block_t)completion {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] getDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.devices = deviceList ?: @[];
            if (self.activeDeviceId.length == 0 && self.devices.count > 0) {
                ThingSmartDeviceModel *preferred = nil;
                for (ThingSmartDeviceModel *d in self.devices) {
                    id supportVal = d.configMetas[@"tyabim4spe"];
                    BOOL supportsRecord = ([supportVal respondsToSelector:@selector(intValue)] && [supportVal intValue] == 1);
                    if ([self isDeviceCurrentlyOnline:d] && supportsRecord) {
                        preferred = d;
                        break;
                    }
                }
                if (preferred) {
                    [self selectDevice:preferred];
                }
            }
            [self updateHeroSecondaryModeUI];
            [self refreshActiveRecordingBanner];
            if (completion) { completion(); }
        });
    } failure:^(NSError * _Nonnull error) {
        (void)error;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) { completion(); }
        });
    }];
}

- (void)selectDevice:(nullable ThingSmartDeviceModel *)device {
    ThingAudioDetectManagerNative *native = [ThingAudioDetectManagerNative sharedInstance];
    if (self.activeDeviceId.length > 0) {
        [native removeOfflineFileListener:self deviceId:self.activeDeviceId];
    }
    self.activeDeviceId = device.devId;
    self.activeDeviceName = device.name;
    if (device.devId.length > 0) {
        [native addOfflineFileListener:self deviceId:device.devId];
        __weak typeof(self) weakSelf = self;
        [native getDeviceOfflineFileStatus:device.devId success:^(ThingAudioRecordFileTransferRecoder * _Nonnull status) {
            dispatch_async(dispatch_get_main_queue(), ^{
                weakSelf.pendingOfflineCount = status.waitingFiles.count;
            });
        } failure:^(NSError * _Nonnull error) {
        // Keep existing device list / phone mic default
    }];
    } else {
        self.pendingOfflineCount = 0;
    }
}

- (nullable ThingSmartDeviceModel *)currentDeviceModel {
    if (self.activeDeviceId.length == 0) { return nil; }
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([d.devId isEqualToString:self.activeDeviceId]) {
            return d;
        }
    }
    return nil;
}

- (void)updateFilterDropdownTitle {
    [self.filterDropdownButton setTitle:self.selectedCategoryTitle ?: @"所有文件" forState:UIControlStateNormal];
}

- (void)reloadCategoriesAndFiles {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioNoteManager sharedInstance] getCategoryOverviewWithSuccess:^(ThingAudioRecordCategoryOverviewResult * _Nonnull overview) {
        [weakSelf rebuildCategoryItemsWithOverview:overview];
    } failure:^(NSError * _Nonnull error) {
        [weakSelf rebuildCategoryItemsWithOverview:nil];
    }];

    if (self.isSearching && self.searchKeyword.length > 0) {
        [self runSearchWithKeyword:self.searchKeyword];
    } else {
        [self loadFilesForSelectedCategory];
    }
}

- (void)rebuildCategoryItemsWithOverview:(nullable ThingAudioRecordCategoryOverviewResult *)overview {
    NSMutableArray<AINoteCategoryItem *> *items = [NSMutableArray array];
    NSInteger allCount = 0;
    NSInteger pendingCount = 0;
    NSInteger summarizedCount = 0;

    for (ThingAudioRecordCategoryOverviewStatusCountItem *s in overview.statusGroup) {
        if ([s.statusId isEqualToString:ThingAudioRecordFolderStatusIdAll]) {
            allCount = s.count;
        } else if ([s.statusId isEqualToString:ThingAudioRecordFolderStatusIdPendingSummary]) {
            pendingCount = s.count;
        } else if ([s.statusId isEqualToString:ThingAudioRecordFolderStatusIdSummarized]) {
            summarizedCount = s.count;
        }
    }

    [items addObject:[AINoteCategoryItem itemWithType:AINoteCategoryTypeAll
                                            categoryId:ThingAudioRecordFolderStatusIdAll
                                                 title:@"所有文件"
                                                 count:allCount]];
    [items addObject:[AINoteCategoryItem itemWithType:AINoteCategoryTypePendingSummary
                                            categoryId:ThingAudioRecordFolderStatusIdPendingSummary
                                                 title:@"待总结"
                                                 count:pendingCount]];
    [items addObject:[AINoteCategoryItem itemWithType:AINoteCategoryTypeSummarized
                                            categoryId:ThingAudioRecordFolderStatusIdSummarized
                                                 title:@"已总结"
                                                 count:summarizedCount]];

    NSInteger recycleCount = 0;
    for (ThingAudioRecordCategoryOverviewFolderCountItem *f in overview.folders) {
        if ([f.folderId isEqualToString:ThingAudioRecordFolderIdUnfiled]) {
            continue;
        }
        if ([f.folderId isEqualToString:ThingAudioRecordFolderIdRecycleBin]) {
            recycleCount = f.count;
            continue;
        }
        [items addObject:[AINoteCategoryItem itemWithType:AINoteCategoryTypeFolder
                                                categoryId:f.folderId
                                                     title:f.folderName ?: @"文件夹"
                                                     count:f.count]];
    }

    [items addObject:[AINoteCategoryItem itemWithType:AINoteCategoryTypeRecycleBin
                                            categoryId:ThingAudioRecordFolderIdRecycleBin
                                                 title:@"回收站"
                                                 count:recycleCount]];

    self.categoryItems = items;
}

- (void)loadFilesForSelectedCategory {
    ThingAudioRecordQueryFilesByCategoryParams *params = [[ThingAudioRecordQueryFilesByCategoryParams alloc] init];
    params.orderBy = @1;
    params.asc = @0;

    if (self.selectedCategoryType == AINoteCategoryTypePendingSummary) {
        params.statuses = @[ThingAudioRecordFolderStatusIdPendingSummary];
    } else if (self.selectedCategoryType == AINoteCategoryTypeSummarized) {
        params.statuses = @[ThingAudioRecordFolderStatusIdSummarized];
    } else if (self.selectedCategoryType == AINoteCategoryTypeFolder ||
               self.selectedCategoryType == AINoteCategoryTypeRecycleBin ||
               self.selectedCategoryType == AINoteCategoryTypeUnfiled) {
        params.folderIds = @[self.selectedCategoryId];
    }

    __weak typeof(self) weakSelf = self;
    [[ThingAudioNoteManager sharedInstance] queryFilesByCategoryWithParams:params
                                                                   success:^(NSArray<ThingAudioRecordFile *> * _Nonnull files) {
        weakSelf.files = files ?: @[];
        [weakSelf.refreshControl endRefreshing];
        [weakSelf updateListUI];
    } failure:^(NSError * _Nonnull error) {
        ThingAudioRecordFilesParams *fallback = [[ThingAudioRecordFilesParams alloc] init];
        fallback.orderBy = @1;
        fallback.asc = @0;
        [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferResultList:fallback success:^(NSArray<ThingAudioRecordFile *> * _Nonnull list) {
            dispatch_async(dispatch_get_main_queue(), ^{
                weakSelf.files = list ?: @[];
                [weakSelf.refreshControl endRefreshing];
                [weakSelf updateListUI];
            });
        } failure:^(NSError * _Nonnull err) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf.refreshControl endRefreshing];
                [weakSelf updateListUI];
            });
        }];
    }];
}

- (void)runSearchWithKeyword:(NSString *)keyword {
    if (keyword.length == 0) {
        self.isSearching = NO;
        self.searchResults = @[];
        [self loadFilesForSelectedCategory];
        return;
    }
    self.isSearching = YES;
    ThingAudioRecordSearchMixParams *params = [[ThingAudioRecordSearchMixParams alloc] init];
    params.content = keyword;
    params.pageSize = @50;
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] searchRecordTransferResult:params
                                                                      success:^(NSArray<ThingAudioRecordSearchMixResultItem *> * _Nonnull list) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.searchResults = list ?: @[];
            [weakSelf updateListUI];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.searchResults = @[];
            [weakSelf updateListUI];
        });
    }];
}

- (void)updateListUI {
    NSUInteger count = self.isSearching ? self.searchResults.count : self.files.count;
    self.emptyStateView.hidden = (count > 0);
    if (self.isSearching) {
        self.emptyLabel.text = @"未找到匹配的录音记录";
    } else if (self.selectedCategoryType == AINoteCategoryTypeRecycleBin) {
        self.emptyLabel.text = @"回收站为空";
    } else {
        self.emptyLabel.text = @"暂无录音记录，点击上方按钮开始录音";
    }
    [self.tableView reloadData];
}

#pragma mark - Active Recording Banner

- (void)refreshActiveRecordingBanner {
    NSString *queryDevId = self.activeDeviceId.length > 0 ? self.activeDeviceId : @"PHONE";
    ThingAudioRecordObject *task = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:queryDevId];
    BOOL active = (task != nil && (task.state == ThingAudioRecordStateOngoing || task.state == ThingAudioRecordStatePaused));
    if (!active && self.activeDeviceId.length > 0) {
        task = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:@"PHONE"];
        active = (task != nil && (task.state == ThingAudioRecordStateOngoing || task.state == ThingAudioRecordStatePaused));
    }
    if (!active) {
        for (ThingSmartDeviceModel *proDev in [self proEarphoneDevices]) {
            ThingAudioRecordObject *proTask = [[ThingAudioDetectManagerNative sharedInstance] recordTransferTaskWithDeviceId:proDev.devId];
            if (proTask && (proTask.state == ThingAudioRecordStateOngoing || proTask.state == ThingAudioRecordStatePaused)) {
                task = proTask;
                active = YES;
                break;
            }
        }
    }

    if (active) {
        self.bannerPaused = (task.state == ThingAudioRecordStatePaused);
        self.bannerDurationMs = task.userRecordDuration;
        self.bannerIsCallRecording = (task.recordType == ThingAudioRecordTypeCall);
        self.bannerTaskDeviceId = task.deviceId;
        NSString *bannerDevName = self.activeDeviceName ?: @"手机麦克风";
        if (task.deviceId.length > 0) {
            for (ThingSmartDeviceModel *d in self.devices) {
                if ([d.devId isEqualToString:task.deviceId]) {
                    bannerDevName = d.name.length > 0 ? d.name : d.devId;
                    break;
                }
            }
        }
        [self.recordingBanner updateWithRecording:YES
                                           paused:self.bannerPaused
                                       durationMs:self.bannerDurationMs
                                       deviceName:bannerDevName];
        self.startRecordCard.hidden = YES;
        self.callRecordCard.hidden = YES;
        self.importTopToHeroConstraint.active = NO;
        self.importTopToBannerConstraint.active = YES;
        self.heroRowHeightConstraint.constant = 0;
        self.bannerHeightConstraint.constant = 90;
        if (!self.bannerPaused) {
            [self startBannerTimer];
        } else {
            [self stopBannerTimer];
        }
    } else {
        self.bannerIsCallRecording = NO;
        self.bannerTaskDeviceId = nil;
        [self.recordingBanner updateWithRecording:NO paused:NO durationMs:0 deviceName:nil];
        self.startRecordCard.hidden = NO;
        self.callRecordCard.hidden = NO;
        self.importTopToBannerConstraint.active = NO;
        self.importTopToHeroConstraint.active = YES;
        self.heroRowHeightConstraint.constant = 106;
        self.bannerHeightConstraint.constant = 0;
        [self stopBannerTimer];
    }
    [self updateHeroSecondaryModeUI];
}

- (void)startBannerTimer {
    if (self.bannerTimer) { return; }
    __weak typeof(self) weakSelf = self;
    self.bannerTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        if (!weakSelf || weakSelf.bannerPaused) { return; }
        weakSelf.bannerDurationMs += 1000;
        [weakSelf.recordingBanner updateWithRecording:YES
                                               paused:NO
                                           durationMs:weakSelf.bannerDurationMs
                                           deviceName:weakSelf.activeDeviceName ?: @"手机麦克风"];
    }];
}

- (void)stopBannerTimer {
    [self.bannerTimer invalidate];
    self.bannerTimer = nil;
}

#pragma mark - Actions

- (void)handlePullToRefresh {
    [self refreshDevicesFromCloudWithToast:NO];
    [[ThingAudioNoteManager sharedInstance] syncFoldersWithSuccess:nil failure:nil];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] syncNoteRecordWithCompletion:^(NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf reloadCategoriesAndFiles];
            [weakSelf refreshPointsBadge];
        });
    }];
}

- (void)handleOpenBenefits {
    MineBenefitsViewController *vc = [[MineBenefitsViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)handleToggleSearch {
    self.searchExpanded = !self.searchExpanded;
    [self.view layoutIfNeeded];
    self.searchBarHeightConstraint.constant = self.searchExpanded ? 44 : 0;
    [UIView animateWithDuration:0.22 animations:^{
        self.searchBar.alpha = self.searchExpanded ? 1.0 : 0.0;
        [self.view layoutIfNeeded];
    } completion:^(BOOL finished) {
        if (self.searchExpanded) {
            [self.searchBar becomeFirstResponder];
        } else {
            self.searchBar.text = @"";
            [self.searchBar resignFirstResponder];
            self.searchKeyword = @"";
            self.isSearching = NO;
            self.searchResults = @[];
            [self updateListUI];
        }
    }];
}

- (void)handleOpenFilterMenu {
    __weak typeof(self) weakSelf = self;

    NSMutableArray<AINativeSelectionItem *> *statusItems = [NSMutableArray array];
    NSMutableArray<AINativeSelectionItem *> *folderItems = [NSMutableArray array];
    AINativeSelectionItem *recycleItem = nil;

    for (AINoteCategoryItem *item in self.categoryItems) {
        NSString *cnt = [NSString stringWithFormat:@"(%ld)", (long)item.count];
        BOOL selected = [item.categoryId isEqualToString:self.selectedCategoryId];
        AINativeSelectionItem *opt = [AINativeSelectionItem itemWithTitle:item.title
                                                                countText:cnt
                                                                 selected:selected
                                                                  handler:^{
            weakSelf.selectedCategoryId = item.categoryId;
            weakSelf.selectedCategoryType = item.type;
            weakSelf.selectedCategoryTitle = item.title;
            [weakSelf updateFilterDropdownTitle];
            [weakSelf loadFilesForSelectedCategory];
        }];
        if (item.type == AINoteCategoryTypeAll ||
            item.type == AINoteCategoryTypePendingSummary ||
            item.type == AINoteCategoryTypeSummarized) {
            [statusItems addObject:opt];
        } else if (item.type == AINoteCategoryTypeRecycleBin) {
            recycleItem = opt;
        } else {
            [folderItems addObject:opt];
        }
    }

    AINativeSelectionItem *createFolderItem = [AINativeSelectionItem accentActionWithTitle:@"+ 新建" handler:^{
        [weakSelf promptCreateFolder];
    }];

    NSMutableArray<AINativeSelectionSection *> *sections = [NSMutableArray array];
    if (statusItems.count > 0) {
        [sections addObject:[AINativeSelectionSection sectionWithTitle:@"按状态" items:statusItems]];
    }
    if (folderItems.count > 0) {
        [sections addObject:[AINativeSelectionSection sectionWithTitle:@"按文件夹" items:folderItems]];
    }
    [sections addObject:[AINativeSelectionSection sectionWithTitle:nil items:@[createFolderItem]]];

    if (recycleItem) {
        [sections addObject:[AINativeSelectionSection sectionWithTitle:nil items:@[recycleItem]]];
    }

    NSString *deviceSub = self.activeDeviceName.length > 0 ? self.activeDeviceName : @"手机麦克风";
    NSString *offlineTitle = self.pendingOfflineCount > 0
        ? [NSString stringWithFormat:@"离线传输（%lu 待传）", (unsigned long)self.pendingOfflineCount]
        : @"离线传输";
    NSArray<AINativeSelectionItem *> *toolItems = @[
        [AINativeSelectionItem itemWithTitle:@"切换录音设备" subtitle:deviceSub iconName:@"headphones" selected:NO handler:^{
            [weakSelf handleDevicePicker];
        }],
        [AINativeSelectionItem itemWithTitle:offlineTitle iconName:@"arrow.down.circle" selected:NO handler:^{
            [weakSelf openToolsWithTab:AINoteToolTabOfflineTransfer];
        }],
        [AINativeSelectionItem itemWithTitle:@"合并录音" iconName:@"rectangle.stack.badge.plus" selected:NO handler:^{
            [weakSelf openToolsWithTab:AINoteToolTabMerge];
        }],
        [AINativeSelectionItem itemWithTitle:@"立即同步云端" iconName:@"arrow.triangle.2.circlepath" selected:NO handler:^{
            [weakSelf.refreshControl beginRefreshing];
            [weakSelf handlePullToRefresh];
        }],
    ];
    [sections addObject:[AINativeSelectionSection sectionWithTitle:@"设备与工具" items:toolItems]];

    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"查看"
                                                  subtitle:nil
                                                  sections:sections];
}

- (void)handleDevicePicker {
    __weak typeof(self) weakSelf = self;
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    [items addObject:[AINativeSelectionItem itemWithTitle:@"手机麦克风"
                                                 subtitle:@"使用手机内置麦克风录音"
                                                 iconName:@"iphone"
                                                 selected:(self.activeDeviceId.length == 0)
                                                  handler:^{
        [weakSelf selectDevice:nil];
        [weakSelf refreshActiveRecordingBanner];
    }]];
    for (ThingSmartDeviceModel *d in self.devices) {
        BOOL sel = [d.devId isEqualToString:self.activeDeviceId];
        AINativeSelectionItem *it = [AINativeSelectionItem itemWithTitle:(d.name ?: d.devId)
                                                                subtitle:(d.isOnline ? @"在线" : @"离线")
                                                                iconName:@"headphones"
                                                                selected:sel
                                                                 handler:^{
            [weakSelf selectDevice:d];
            [weakSelf refreshActiveRecordingBanner];
        }];
        it.disabled = !d.isOnline;
        [items addObject:it];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"选择录音设备"
                                                  subtitle:@"切换后录音与离线传输将使用所选设备"
                                                     items:items];
}

- (void)promptCreateFolder {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"新建文件夹" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"请输入文件夹名称";
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"创建" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) { return; }
        [[ThingAudioNoteManager sharedInstance] createFolderWithName:name success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
            [weakSelf reloadCategoriesAndFiles];
        } failure:^(NSError * _Nonnull error) {
            [weakSelf showToast:error.localizedDescription ?: @"创建失败"];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)handleOpenRecordingScreen {
    AINoteRecordingViewController *vc = [[AINoteRecordingViewController alloc] initWithDeviceId:self.activeDeviceId deviceName:self.activeDeviceName];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)handleRecordingBannerTapped {
    if (self.bannerIsCallRecording) {
        ThingSmartDeviceModel *proDev = nil;
        if (self.bannerTaskDeviceId.length > 0) {
            for (ThingSmartDeviceModel *d in [self proEarphoneDevices]) {
                if ([d.devId isEqualToString:self.bannerTaskDeviceId]) {
                    proDev = d;
                    break;
                }
            }
        }
        proDev = proDev ?: [self onlineProEarphoneDevice] ?: [self proEarphoneDevices].firstObject;
        AITranslateSimultaneousViewController *vc = [[AITranslateSimultaneousViewController alloc] init];
        vc.callRecordingMode = YES;
        vc.preferredDevice = proDev;
        vc.availableProDevices = [self proEarphoneDevices];
        vc.hidesBottomBarWhenPushed = YES;
        [self.navigationController pushViewController:vc animated:YES];
        return;
    }
    [self handleOpenRecordingScreen];
}

- (void)handleOpenCallRecording {
    __weak typeof(self) weakSelf = self;
    // Refresh device list snapshot first so online status matches live SDK state (same source as DeviceManagementVC).
    [self refreshDevicesWithCompletion:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }

        // Aligned with AINote Modes/index.tsx: without a Pro earphone, the green button acts as Import Audio.
        if (![self hasProEarphone]) {
            [self handleOpenImportTool];
            return;
        }

        NSArray<ThingSmartDeviceModel *> *proDevices = [self proEarphoneDevices];
        ThingSmartDeviceModel *proDev = [self onlineProEarphoneDevice];
        if (!proDev) {
            NSMutableArray<NSString *> *names = [NSMutableArray array];
            for (ThingSmartDeviceModel *d in proDevices) {
                NSString *name = d.name.length > 0 ? d.name : d.devId;
                [names addObject:[NSString stringWithFormat:@"%@（%s）", name, [self isDeviceCurrentlyOnline:d] ? "在线" : "离线"]];
                NSLog(@"[AINoteHome] CallRecord Pro candidate name=%@ devId=%@ isOnline=%d onlineType=%lu",
                      name, d.devId ?: @"-", [self isDeviceCurrentlyOnline:d], (unsigned long)d.onlineType);
            }
            NSString *detail = names.count > 0
                ? [NSString stringWithFormat:@"当前检测到的 Pro 耳机：%@\n请确保专业版（Pro）耳机已连接并处于在线状态。", [names componentsJoinedByString:@"、"]]
                : @"使用电话录音功能前，请确保专业版（Pro）耳机已连接并处于在线状态。";
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Pro 耳机未在线"
                                                                           message:detail
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            ThingSmartDeviceModel *firstPro = proDevices.firstObject;
            if (firstPro) {
                [alert addAction:[UIAlertAction actionWithTitle:@"立即回连" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                    (void)action;
                    [weakSelf reconnectSingleEarphone:firstPro];
                }]];
            }
            [self presentViewController:alert animated:YES completion:nil];
            return;
        }

        // Also verify classic Bluetooth connection before entering call recording (aligned with recordingMode/index.tsx).
        [[ThingAudioDetectManagerNative sharedInstance] getEarPhoneBTConnectedStatus:proDev.devId success:^(BOOL connected) {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) innerSelf = weakSelf;
                if (!innerSelf) { return; }
                if (!connected) {
                    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"蓝牙未连接"
                                                                                   message:@"Pro 耳机经典蓝牙未连接，请先在系统蓝牙中连接耳机后再开启电话录音。"
                                                                            preferredStyle:UIAlertControllerStyleAlert];
                    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
                    [alert addAction:[UIAlertAction actionWithTitle:@"立即回连" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                        (void)action;
                        [weakSelf reconnectSingleEarphone:proDev];
                    }]];
                    [innerSelf presentViewController:alert animated:YES completion:nil];
                    return;
                }
                AITranslateSimultaneousViewController *vc = [[AITranslateSimultaneousViewController alloc] init];
                vc.callRecordingMode = YES;
                vc.preferredDevice = proDev;
                vc.availableProDevices = proDevices;
                vc.hidesBottomBarWhenPushed = YES;
                [innerSelf.navigationController pushViewController:vc animated:YES];
            });
        } failure:^(NSError * _Nonnull error) {
            (void)error;
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) innerSelf = weakSelf;
                if (!innerSelf) { return; }
                // Fallback when BT status query fails while device.isOnline == YES
                AITranslateSimultaneousViewController *vc = [[AITranslateSimultaneousViewController alloc] init];
                vc.callRecordingMode = YES;
                vc.preferredDevice = proDev;
                vc.availableProDevices = proDevices;
                vc.hidesBottomBarWhenPushed = YES;
                [innerSelf.navigationController pushViewController:vc animated:YES];
            });
        }];
    }];
}

- (void)handleOpenImportTool {
    [self openToolsWithTab:AINoteToolTabAudioImport];
}

- (void)openToolsWithTab:(AINoteToolTab)tab {
    AINoteToolsViewController *vc = [[AINoteToolsViewController alloc] initWithInitialTab:tab deviceId:self.activeDeviceId];
    __weak typeof(self) weakSelf = self;
    vc.onFilesChanged = ^{
        [weakSelf reloadCategoriesAndFiles];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - File Swipe Actions

- (void)promptRenameFile:(ThingAudioRecordFile *)file {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重命名录音" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.text = file.name;
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) { return; }
        ThingAudioRecordFileUpdateParams *params = [[ThingAudioRecordFileUpdateParams alloc] init];
        params.fileId = file.fileId;
        params.recordId = file.recordId;
        params.name = name;
        [[ThingAudioNoteManager sharedInstance] updateRecordInfoWithParams:params ownerId:file.ownerId success:^{
            [weakSelf reloadCategoriesAndFiles];
        } failure:^(NSError * _Nonnull error) {
            [weakSelf showToast:error.localizedDescription ?: @"重命名失败"];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSString *)selectionKeyForFile:(ThingAudioRecordFile *)file {
    if (file.recordId.length > 0) {
        return file.recordId;
    }
    return [NSString stringWithFormat:@"file:%lld", (long long)file.fileId];
}

- (NSArray<ThingAudioRecordFile *> *)currentlySelectedFiles {
    NSMutableArray<ThingAudioRecordFile *> *result = [NSMutableArray array];
    for (ThingAudioRecordFile *file in self.files) {
        if ([self.selectedFileKeys containsObject:[self selectionKeyForFile:file]]) {
            [result addObject:file];
        }
    }
    return [result copy];
}

- (void)handleFileLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) { return; }
    if (self.isSearching || self.isMultiSelectMode) { return; }

    CGPoint point = [gesture locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath || indexPath.row < 0 || indexPath.row >= (NSInteger)self.files.count) { return; }

    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:indexPath];
    if (!cell) { return; }

    ThingAudioRecordFile *file = self.files[indexPath.row];
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);

    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
        [haptic impactOccurred];
    }

    __weak typeof(self) weakSelf = self;
    NSArray<AINativeSelectionItem *> *items = nil;
    if (inRecycle) {
        AINativeSelectionItem *restoreItem = [AINativeSelectionItem itemWithTitle:@"恢复" iconName:nil selected:NO handler:^{
            [weakSelf restoreFiles:@[file]];
        }];
        AINativeSelectionItem *deleteItem = [AINativeSelectionItem itemWithTitle:@"永久删除" iconName:nil selected:NO handler:^{
            [weakSelf confirmAndDeleteFiles:@[file]];
        }];
        deleteItem.destructive = YES;
        AINativeSelectionItem *multiItem = [AINativeSelectionItem itemWithTitle:@"多选" iconName:nil selected:NO handler:^{
            [weakSelf enterMultiSelectModeWithInitialFile:file];
        }];
        items = @[restoreItem, deleteItem, multiItem];
    } else {
        AINativeSelectionItem *moveItem = [AINativeSelectionItem itemWithTitle:@"移动" iconName:nil selected:NO handler:^{
            [weakSelf promptMoveFilesToFolder:@[file]];
        }];
        AINativeSelectionItem *deleteItem = [AINativeSelectionItem itemWithTitle:@"删除" iconName:nil selected:NO handler:^{
            [weakSelf confirmAndDeleteFiles:@[file]];
        }];
        deleteItem.destructive = YES;
        AINativeSelectionItem *multiItem = [AINativeSelectionItem itemWithTitle:@"多选" iconName:nil selected:NO handler:^{
            [weakSelf enterMultiSelectModeWithInitialFile:file];
        }];
        items = @[moveItem, deleteItem, multiItem];
    }

    [AINativeSelectionPopup presentPopoverFromViewController:self
                                                sourceView:cell
                                                     items:items];
}

- (void)enterMultiSelectModeWithInitialFile:(nullable ThingAudioRecordFile *)initialFile {
    self.isMultiSelectMode = YES;
    [self.selectedFileKeys removeAllObjects];
    if (initialFile) {
        [self.selectedFileKeys addObject:[self selectionKeyForFile:initialFile]];
    }
    self.filterDropdownButton.hidden = YES;
    self.searchToggleButton.hidden = YES;
    self.multiSelectHeaderBar.hidden = NO;
    self.multiSelectBottomBar.hidden = NO;
    self.tableView.contentInset = UIEdgeInsetsMake(2, 0, 96, 0);
    [self updateMultiSelectUI];
    [self.tableView reloadData];
}

- (void)exitMultiSelectMode {
    self.isMultiSelectMode = NO;
    [self.selectedFileKeys removeAllObjects];
    self.filterDropdownButton.hidden = NO;
    self.searchToggleButton.hidden = NO;
    self.multiSelectHeaderBar.hidden = YES;
    self.multiSelectBottomBar.hidden = YES;
    self.tableView.contentInset = UIEdgeInsetsMake(2, 0, 20, 0);
    [self.tableView reloadData];
}

- (void)updateMultiSelectUI {
    NSUInteger count = self.selectedFileKeys.count;
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    self.multiSelectCountLabel.text = [NSString stringWithFormat:@"已选 %lu 项", (unsigned long)count];

    BOOL allSelected = (self.files.count > 0 && count >= self.files.count);
    [self.selectAllButton setTitle:(allSelected ? @"取消全选" : @"全选") forState:UIControlStateNormal];

    [self.batchPrimaryButton setTitle:(inRecycle ? @"恢复" : @"移动") forState:UIControlStateNormal];
    [self.batchDeleteButton setTitle:(inRecycle ? @"永久删除" : @"删除") forState:UIControlStateNormal];
    self.batchPrimaryButton.enabled = (count > 0);
    self.batchDeleteButton.enabled = (count > 0);
}

- (void)handleToggleSelectAll {
    if (self.files.count == 0) { return; }
    if (self.selectedFileKeys.count >= self.files.count) {
        [self.selectedFileKeys removeAllObjects];
    } else {
        for (ThingAudioRecordFile *file in self.files) {
            [self.selectedFileKeys addObject:[self selectionKeyForFile:file]];
        }
    }
    [self updateMultiSelectUI];
    [self.tableView reloadData];
}

- (void)handleBatchPrimaryAction {
    NSArray<ThingAudioRecordFile *> *selected = [self currentlySelectedFiles];
    if (selected.count == 0) { return; }
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    if (inRecycle) {
        [self restoreFiles:selected];
    } else {
        [self promptMoveFilesToFolder:selected];
    }
}

- (void)handleBatchDeleteAction {
    NSArray<ThingAudioRecordFile *> *selected = [self currentlySelectedFiles];
    if (selected.count == 0) { return; }
    [self confirmAndDeleteFiles:selected];
}

- (void)restoreFiles:(NSArray<ThingAudioRecordFile *> *)files {
    NSMutableArray<NSString *> *recordIds = [NSMutableArray array];
    for (ThingAudioRecordFile *file in files) {
        if (file.recordId.length > 0) {
            [recordIds addObject:file.recordId];
        }
    }
    if (recordIds.count == 0) { return; }
    __weak typeof(self) weakSelf = self;
    [[ThingAudioNoteManager sharedInstance] restoreFilesFromRecycleBinWithRecordIds:recordIds success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
        [weakSelf exitMultiSelectMode];
        [weakSelf reloadCategoriesAndFiles];
    } failure:^(NSError * _Nonnull error) {
        [weakSelf showToast:error.localizedDescription ?: @"恢复失败"];
    }];
}

- (void)confirmAndDeleteFiles:(NSArray<ThingAudioRecordFile *> *)files {
    if (files.count == 0) { return; }
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    NSString *title = inRecycle
        ? (files.count == 1 ? @"永久删除该录音？" : [NSString stringWithFormat:@"永久删除 %lu 个录音？", (unsigned long)files.count])
        : (files.count == 1 ? @"删除该录音？" : [NSString stringWithFormat:@"删除 %lu 个录音？", (unsigned long)files.count]);
    NSString *message = inRecycle ? @"永久删除后无法恢复。" : @"删除后将移入回收站。";

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:(inRecycle ? @"永久删除" : @"删除") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        [weakSelf deleteFiles:files];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)promptMoveFileToFolder:(ThingAudioRecordFile *)file {
    [self promptMoveFilesToFolder:@[file]];
}

- (void)promptMoveFilesToFolder:(NSArray<ThingAudioRecordFile *> *)files {
    NSMutableArray<NSString *> *recordIds = [NSMutableArray array];
    for (ThingAudioRecordFile *file in files) {
        if (file.recordId.length > 0) {
            [recordIds addObject:file.recordId];
        }
    }
    if (recordIds.count == 0) {
        [self showToast:@"所选录音尚未同步云端，暂无法移动"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    void (^moveToFolder)(NSString * _Nullable) = ^(NSString * _Nullable folderId) {
        [[ThingAudioNoteManager sharedInstance] moveFilesToFolderWithRecordIds:recordIds targetFolderId:folderId success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
            if (weakSelf.isMultiSelectMode) {
                [weakSelf exitMultiSelectMode];
            }
            [weakSelf reloadCategoriesAndFiles];
        } failure:^(NSError * _Nonnull error) {
            [weakSelf showToast:error.localizedDescription ?: @"移动失败"];
        }];
    };

    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    [items addObject:[AINativeSelectionItem itemWithTitle:@"未分类" iconName:@"folder" selected:NO handler:^{
        moveToFolder(nil);
    }]];
    for (AINoteCategoryItem *item in self.categoryItems) {
        if (!item.isUserFolder) { continue; }
        [items addObject:[AINativeSelectionItem itemWithTitle:item.title iconName:@"folder" selected:NO handler:^{
            moveToFolder(item.categoryId);
        }]];
    }
    NSString *title = files.count == 1 ? @"移动到文件夹" : [NSString stringWithFormat:@"移动 %lu 个录音到", (unsigned long)files.count];
    [AINativeSelectionPopup presentSheetFromViewController:self title:title subtitle:nil items:items];
}

- (void)deleteFile:(ThingAudioRecordFile *)file {
    [self deleteFiles:@[file]];
}

- (void)deleteFiles:(NSArray<ThingAudioRecordFile *> *)files {
    if (files.count == 0) { return; }
    __weak typeof(self) weakSelf = self;
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    NSMutableArray<NSNumber *> *allFileIds = [NSMutableArray array];
    NSMutableArray<NSString *> *cloudRecordIds = [NSMutableArray array];
    NSMutableArray<NSNumber *> *cloudFileIds = [NSMutableArray array];
    NSMutableArray<NSNumber *> *localOnlyFileIds = [NSMutableArray array];

    for (ThingAudioRecordFile *file in files) {
        [allFileIds addObject:@(file.fileId)];
        if (file.recordId.length > 0) {
            [cloudRecordIds addObject:file.recordId];
            [cloudFileIds addObject:@(file.fileId)];
        } else {
            [localOnlyFileIds addObject:@(file.fileId)];
        }
    }

    dispatch_block_t finishBlock = ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.isMultiSelectMode) {
                [weakSelf exitMultiSelectMode];
            }
            [weakSelf reloadCategoriesAndFiles];
        });
    };

    if (inRecycle) {
        ThingAudioRecordFilesRemoveParams *params = [[ThingAudioRecordFilesRemoveParams alloc] init];
        params.fileIds = allFileIds;
        params.isDeleteAll = YES;
        [[ThingAudioDetectManagerNative sharedInstance] removeFileList:params success:^{
            finishBlock();
        } failure:^(NSError * _Nonnull error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf showToast:error.localizedDescription ?: @"永久删除失败"];
            });
        }];
        return;
    }

    dispatch_group_t group = dispatch_group_create();
    if (cloudRecordIds.count > 0) {
        dispatch_group_enter(group);
        [[ThingAudioNoteManager sharedInstance] moveFilesToRecycleBinWithRecordIds:cloudRecordIds success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
            dispatch_group_leave(group);
        } failure:^(NSError * _Nonnull error) {
            ThingAudioRecordFilesRemoveParams *params = [[ThingAudioRecordFilesRemoveParams alloc] init];
            params.fileIds = cloudFileIds;
            params.isDeleteAll = NO;
            [[ThingAudioDetectManagerNative sharedInstance] removeFileList:params success:^{
                dispatch_group_leave(group);
            } failure:^(NSError * _Nonnull err) {
                dispatch_group_leave(group);
            }];
        }];
    }
    if (localOnlyFileIds.count > 0) {
        dispatch_group_enter(group);
        ThingAudioRecordFilesRemoveParams *params = [[ThingAudioRecordFilesRemoveParams alloc] init];
        params.fileIds = localOnlyFileIds;
        params.isDeleteAll = NO;
        [[ThingAudioDetectManagerNative sharedInstance] removeFileList:params success:^{
            dispatch_group_leave(group);
        } failure:^(NSError * _Nonnull err) {
            dispatch_group_leave(group);
        }];
    }
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        finishBlock();
    });
}

#pragma mark - UISearchBarDelegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    NSString *trimmed = [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.searchKeyword = trimmed;
    if (trimmed.length == 0) {
        self.isSearching = NO;
        self.searchResults = @[];
        [self updateListUI];
    }
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    NSString *trimmed = [searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.searchKeyword = trimmed;
    [self runSearchWithKeyword:trimmed];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    if (self.searchExpanded) {
        [self handleToggleSearch];
    }
}

#pragma mark - UITableViewDataSource / Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.isSearching ? self.searchResults.count : self.files.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    AINoteFileCell *cell = [tableView dequeueReusableCellWithIdentifier:[AINoteFileCell reuseIdentifier] forIndexPath:indexPath];
    BOOL recycleMode = (!self.isSearching && self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    if (self.isSearching) {
        ThingAudioRecordSearchMixResultItem *item = self.searchResults[indexPath.row];
        ThingAudioRecordFile *pseudo = [[ThingAudioRecordFile alloc] init];
        pseudo.recordId = item.recordId;
        pseudo.name = item.title;
        pseudo.source = (int)item.audioSource;
        pseudo.isFromCloud = item.isFromCloud;
        pseudo.recordTime = item.recordTime;
        pseudo.duration = item.duration;
        pseudo.visit = 1;
        [cell configureWithFile:pseudo recycleMode:NO selectionMode:NO selected:NO searchSnippet:item.content];
    } else {
        ThingAudioRecordFile *file = self.files[indexPath.row];
        BOOL selected = self.isMultiSelectMode && [self.selectedFileKeys containsObject:[self selectionKeyForFile:file]];
        [cell configureWithFile:file recycleMode:recycleMode selectionMode:self.isMultiSelectMode selected:selected searchSnippet:nil];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isMultiSelectMode) {
        if (indexPath.row < 0 || indexPath.row >= (NSInteger)self.files.count) { return; }
        ThingAudioRecordFile *file = self.files[indexPath.row];
        NSString *key = [self selectionKeyForFile:file];
        if ([self.selectedFileKeys containsObject:key]) {
            [self.selectedFileKeys removeObject:key];
        } else {
            [self.selectedFileKeys addObject:key];
        }
        [self updateMultiSelectUI];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        return;
    }

    NSString *recordId = nil;
    ThingAudioRecordFile *file = nil;
    if (self.isSearching) {
        ThingAudioRecordSearchMixResultItem *item = self.searchResults[indexPath.row];
        recordId = item.recordId;
    } else {
        file = self.files[indexPath.row];
        recordId = file.recordId;
    }
    if (recordId.length == 0) { return; }

    if (file && (file.visit == 0 || file.visit == 2)) {
        int nextVisit = (file.visit == 2) ? 3 : 1;
        file.visit = nextVisit;
        [[ThingAudioNoteManager sharedInstance] markRecordAsReadWithRecordId:recordId visit:nextVisit completion:nil];
    }

    AINoteDetailViewController *detailVC = [[AINoteDetailViewController alloc] initWithRecordId:recordId file:file];
    detailVC.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:detailVC animated:YES];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isSearching || self.isMultiSelectMode) { return nil; }
    ThingAudioRecordFile *file = self.files[indexPath.row];
    BOOL inRecycle = (self.selectedCategoryType == AINoteCategoryTypeRecycleBin);
    __weak typeof(self) weakSelf = self;

    if (inRecycle) {
        UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"永久删除" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
            [weakSelf deleteFile:file];
            completionHandler(YES);
        }];
        UIContextualAction *restoreAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"恢复" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
            if (file.recordId.length > 0) {
                [[ThingAudioNoteManager sharedInstance] restoreFilesFromRecycleBinWithRecordIds:@[file.recordId] success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
                    [weakSelf reloadCategoriesAndFiles];
                } failure:^(NSError * _Nonnull error) {
        // Keep existing device list / phone mic default
    }];
            }
            completionHandler(YES);
        }];
        restoreAction.backgroundColor = [AINoteTheme successColor];
        return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, restoreAction]];
    }

    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"删除" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        [weakSelf deleteFile:file];
        completionHandler(YES);
    }];
    UIContextualAction *moveAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"移动" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        [weakSelf promptMoveFileToFolder:file];
        completionHandler(YES);
    }];
    moveAction.backgroundColor = [AINoteTheme primaryColor];

    UIContextualAction *renameAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"重命名" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        [weakSelf promptRenameFile:file];
        completionHandler(YES);
    }];
    renameAction.backgroundColor = [AINoteTheme warningColor];

    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, moveAction, renameAction]];
}

#pragma mark - SDK Delegates

- (void)uploadStatusResult:(ThingFileUpdateStatusResult *)result {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self reloadCategoriesAndFiles];
    });
}

- (void)fileListUpdateResult:(ThingFileListUpdateResult *)result {
    if (result.syncStatus == 1) { return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        [self reloadCategoriesAndFiles];
    });
}

- (void)folderDidChange:(ThingAudioRecordFolderChangeEvent *)event {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self reloadCategoriesAndFiles];
    });
}

- (void)fileTransferWithDeviceId:(NSString *)deviceId onProcessResult:(ThingAudioRecordFileTransferRecoder *)transferRecoder {
    if (self.activeDeviceId.length > 0 && ![deviceId isEqualToString:self.activeDeviceId]) { return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        self.pendingOfflineCount = transferRecoder.waitingFiles.count;
    });
}

#pragma mark - Helpers

- (void)showToast:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:alert animated:YES completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [alert dismissViewControllerAnimated:YES completion:nil];
    });
}

@end

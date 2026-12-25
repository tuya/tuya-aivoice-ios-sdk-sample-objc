//
//  AINoteToolsViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteToolsViewController.h"
#import "AINoteTheme.h"
#import "AINativeSelectionPopup.h"
#import "AINoteFileCell.h"
#import "DeviceService.h"
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>
#import <TUniAudioDetectManager/ThingAudioNoteManager.h>

@interface AINoteToolsViewController () <
    UITableViewDataSource,
    UITableViewDelegate,
    ThingAudioRecordFileTransferManagerDelegate,
    ThingAudioFileImportManagerDelegate,
    ThingAudiorecordAudioMergeManagerDelegate
>

@property (nonatomic, assign) AINoteToolTab currentTab;
@property (nonatomic, copy, nullable) NSString *deviceId;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;

@property (nonatomic, strong) UISegmentedControl *segmentedControl;
@property (nonatomic, strong) UIView *offlineContainer;
@property (nonatomic, strong) UIView *importContainer;
@property (nonatomic, strong) UIView *mergeContainer;

// Offline transfer UI
@property (nonatomic, strong) UIButton *devicePickerButton;
@property (nonatomic, strong) UISegmentedControl *channelControl;
@property (nonatomic, strong) UILabel *offlineSummaryLabel;
@property (nonatomic, strong) UIProgressView *offlineProgressView;
@property (nonatomic, strong) UIButton *offlineStartButton;
@property (nonatomic, strong) UIButton *offlineSwitchModeButton;
@property (nonatomic, strong) UITableView *offlineTableView;
@property (nonatomic, strong, nullable) ThingAudioRecordFileTransferRecoder *offlineRecorder;

// Import UI
@property (nonatomic, strong) UILabel *importStatusLabel;
@property (nonatomic, strong) UILabel *importDetailLabel;
@property (nonatomic, strong) UIProgressView *importProgressView;
@property (nonatomic, strong) UIButton *importStartButton;
@property (nonatomic, strong) UIButton *importRetryButton;
@property (nonatomic, strong) UIButton *importCancelButton;
@property (nonatomic, strong) UITableView *importFailedTableView;
@property (nonatomic, strong, nullable) ThingAudioFileImportStatus *importStatus;

// Merge UI
@property (nonatomic, strong) UILabel *mergeStatusLabel;
@property (nonatomic, strong) UIProgressView *mergeProgressView;
@property (nonatomic, strong) UIButton *mergeStartButton;
@property (nonatomic, strong) UIButton *mergeCancelButton;
@property (nonatomic, strong) UITableView *mergeTableView;
@property (nonatomic, copy) NSArray<ThingAudioRecordFile *> *mergeCandidates;
@property (nonatomic, strong) NSMutableArray<NSString *> *selectedMergeRecordIds;
@property (nonatomic, strong, nullable) ThingAudioRecordMergeOperatorStatus *mergeStatus;

@end

@implementation AINoteToolsViewController

#pragma mark - Init & Lifecycle

- (instancetype)initWithInitialTab:(AINoteToolTab)tab deviceId:(nullable NSString *)deviceId {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _currentTab = tab;
        _deviceId = [deviceId copy];
        _selectedMergeRecordIds = [NSMutableArray array];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"录音工具";
    self.view.backgroundColor = [AINoteTheme pageBackgroundColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                             target:self
                             action:@selector(handleClose)];

    [self setupUI];
    [self registerListeners];
    [self loadInitialData];
    [self applySelectedTab:self.currentTab];
}

- (void)dealloc {
    ThingAudioDetectManagerNative *native = [ThingAudioDetectManagerNative sharedInstance];
    if (self.deviceId.length > 0) {
        [native removeOfflineFileListener:self deviceId:self.deviceId];
    }
    [native removeFileImportListener:self];
    [native removeMergeListener:self];
}

- (void)handleClose {
    if (self.presentingViewController) {
        [self dismissViewControllerAnimated:YES completion:nil];
    } else {
        [self.navigationController popViewControllerAnimated:YES];
    }
}

#pragma mark - Listeners

- (void)registerListeners {
    ThingAudioDetectManagerNative *native = [ThingAudioDetectManagerNative sharedInstance];
    [native addFileImportListener:self];
    [native addMergeListener:self];
    if (self.deviceId.length > 0) {
        [native addOfflineFileListener:self deviceId:self.deviceId];
    }
}

- (void)switchOfflineListenerToDeviceId:(NSString *)newDeviceId {
    ThingAudioDetectManagerNative *native = [ThingAudioDetectManagerNative sharedInstance];
    if (self.deviceId.length > 0 && ![self.deviceId isEqualToString:newDeviceId]) {
        [native removeOfflineFileListener:self deviceId:self.deviceId];
    }
    self.deviceId = [newDeviceId copy];
    if (self.deviceId.length > 0) {
        [native addOfflineFileListener:self deviceId:self.deviceId];
    }
}

#pragma mark - UI Setup

- (void)setupUI {
    self.segmentedControl = [[UISegmentedControl alloc] initWithItems:@[@"离线快传", @"导入音频", @"录音合并"]];
    self.segmentedControl.selectedSegmentIndex = self.currentTab;
    self.segmentedControl.selectedSegmentTintColor = [AINoteTheme cardBackgroundColor];
    [self.segmentedControl addTarget:self action:@selector(handleTabChanged:) forControlEvents:UIControlEventValueChanged];
    self.segmentedControl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.segmentedControl];

    self.offlineContainer = [[UIView alloc] init];
    self.importContainer = [[UIView alloc] init];
    self.mergeContainer = [[UIView alloc] init];
    for (UIView *c in @[self.offlineContainer, self.importContainer, self.mergeContainer]) {
        c.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:c];
        [NSLayoutConstraint activateConstraints:@[
            [c.topAnchor constraintEqualToAnchor:self.segmentedControl.bottomAnchor constant:12],
            [c.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [c.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
            [c.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        ]];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.segmentedControl.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [self.segmentedControl.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.segmentedControl.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.segmentedControl.heightAnchor constraintEqualToConstant:36],
    ]];

    [self setupOfflineUI];
    [self setupImportUI];
    [self setupMergeUI];
}

- (void)setupOfflineUI {
    UIView *card = [[UIView alloc] init];
    [AINoteTheme applyCardShadow:card cornerRadius:16];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self.offlineContainer addSubview:card];

    self.devicePickerButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.devicePickerButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.devicePickerButton setTitle:self.deviceId.length > 0 ? self.deviceId : @"选择已连接设备" forState:UIControlStateNormal];
    [self.devicePickerButton setTitleColor:[AINoteTheme textPrimaryColor] forState:UIControlStateNormal];
    self.devicePickerButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightMedium];
    [self.devicePickerButton setImage:[UIImage systemImageNamed:@"wave.3.right.circle.fill" withConfiguration:cfg] forState:UIControlStateNormal];
    self.devicePickerButton.tintColor = [AINoteTheme primaryColor];
    self.devicePickerButton.imageEdgeInsets = UIEdgeInsetsMake(0, 0, 0, 8);
    [self.devicePickerButton addTarget:self action:@selector(handlePickDevice) forControlEvents:UIControlEventTouchUpInside];

    self.channelControl = [[UISegmentedControl alloc] initWithItems:@[@"蓝牙 (BLE)", @"热点快传 (AP)"]];
    self.channelControl.selectedSegmentIndex = 0;

    self.offlineSummaryLabel = [[UILabel alloc] init];
    self.offlineSummaryLabel.text = @"等待查询设备离线录音文件…";
    self.offlineSummaryLabel.font = [UIFont systemFontOfSize:13];
    self.offlineSummaryLabel.textColor = [AINoteTheme textSecondaryColor];
    self.offlineSummaryLabel.numberOfLines = 0;

    self.offlineProgressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.offlineProgressView.progressTintColor = [AINoteTheme primaryColor];
    self.offlineProgressView.trackTintColor = [AINoteTheme separatorColor];

    self.offlineStartButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [AINoteTheme stylePrimaryButton:self.offlineStartButton title:@"开始下载"];
    [self.offlineStartButton addTarget:self action:@selector(handleStartOfflineDownload) forControlEvents:UIControlEventTouchUpInside];

    self.offlineSwitchModeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [AINoteTheme styleSecondaryButton:self.offlineSwitchModeButton title:@"切换通道"];
    [self.offlineSwitchModeButton addTarget:self action:@selector(handleSwitchOfflineChannel) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *btnRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.offlineStartButton, self.offlineSwitchModeButton]];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    [btnRow.heightAnchor constraintEqualToConstant:42].active = YES;

    UIStackView *cardStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.devicePickerButton, self.channelControl, self.offlineSummaryLabel, self.offlineProgressView, btnRow
    ]];
    cardStack.axis = UILayoutConstraintAxisVertical;
    cardStack.spacing = 12;
    cardStack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:cardStack];

    self.offlineTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.offlineTableView.backgroundColor = UIColor.clearColor;
    self.offlineTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.offlineTableView.dataSource = self;
    self.offlineTableView.delegate = self;
    self.offlineTableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.offlineContainer addSubview:self.offlineTableView];

    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:self.offlineContainer.topAnchor constant:4],
        [card.leadingAnchor constraintEqualToAnchor:self.offlineContainer.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:self.offlineContainer.trailingAnchor constant:-16],

        [cardStack.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [cardStack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [cardStack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [cardStack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-16],

        [self.offlineTableView.topAnchor constraintEqualToAnchor:card.bottomAnchor constant:12],
        [self.offlineTableView.leadingAnchor constraintEqualToAnchor:self.offlineContainer.leadingAnchor],
        [self.offlineTableView.trailingAnchor constraintEqualToAnchor:self.offlineContainer.trailingAnchor],
        [self.offlineTableView.bottomAnchor constraintEqualToAnchor:self.offlineContainer.bottomAnchor],
    ]];
}

- (void)setupImportUI {
    UIView *card = [[UIView alloc] init];
    [AINoteTheme applyCardShadow:card cornerRadius:16];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self.importContainer addSubview:card];

    self.importStatusLabel = [[UILabel alloc] init];
    self.importStatusLabel.text = @"本地音频导入";
    self.importStatusLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.importStatusLabel.textColor = [AINoteTheme textPrimaryColor];

    self.importDetailLabel = [[UILabel alloc] init];
    self.importDetailLabel.text = @"支持 MP3 / M4A / WAV / AAC / MP4 等格式，导入后自动转码入库。";
    self.importDetailLabel.font = [UIFont systemFontOfSize:13];
    self.importDetailLabel.textColor = [AINoteTheme textSecondaryColor];
    self.importDetailLabel.numberOfLines = 0;

    self.importProgressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.importProgressView.progressTintColor = [AINoteTheme primaryColor];
    self.importProgressView.trackTintColor = [AINoteTheme separatorColor];

    self.importStartButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [AINoteTheme stylePrimaryButton:self.importStartButton title:@"选择文件并导入"];
    [self.importStartButton.heightAnchor constraintEqualToConstant:44].active = YES;
    [self.importStartButton addTarget:self action:@selector(handleStartImport) forControlEvents:UIControlEventTouchUpInside];

    self.importRetryButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [AINoteTheme styleSecondaryButton:self.importRetryButton title:@"重试失败项"];
    [self.importRetryButton addTarget:self action:@selector(handleRetryImport) forControlEvents:UIControlEventTouchUpInside];

    self.importCancelButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.importCancelButton setTitle:@"取消任务" forState:UIControlStateNormal];
    [self.importCancelButton setTitleColor:[AINoteTheme dangerColor] forState:UIControlStateNormal];
    self.importCancelButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    self.importCancelButton.backgroundColor = [AINoteTheme dangerSoftBgColor];
    self.importCancelButton.layer.cornerRadius = 12;
    [self.importCancelButton addTarget:self action:@selector(handleCancelImport) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *secondaryRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.importRetryButton, self.importCancelButton]];
    secondaryRow.axis = UILayoutConstraintAxisHorizontal;
    secondaryRow.spacing = 10;
    secondaryRow.distribution = UIStackViewDistributionFillEqually;
    [secondaryRow.heightAnchor constraintEqualToConstant:40].active = YES;

    UIStackView *cardStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.importStatusLabel, self.importDetailLabel, self.importProgressView, self.importStartButton, secondaryRow
    ]];
    cardStack.axis = UILayoutConstraintAxisVertical;
    cardStack.spacing = 12;
    cardStack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:cardStack];

    self.importFailedTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.importFailedTableView.backgroundColor = UIColor.clearColor;
    self.importFailedTableView.dataSource = self;
    self.importFailedTableView.delegate = self;
    self.importFailedTableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.importContainer addSubview:self.importFailedTableView];

    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:self.importContainer.topAnchor constant:4],
        [card.leadingAnchor constraintEqualToAnchor:self.importContainer.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:self.importContainer.trailingAnchor constant:-16],

        [cardStack.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [cardStack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [cardStack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [cardStack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-16],

        [self.importFailedTableView.topAnchor constraintEqualToAnchor:card.bottomAnchor constant:12],
        [self.importFailedTableView.leadingAnchor constraintEqualToAnchor:self.importContainer.leadingAnchor],
        [self.importFailedTableView.trailingAnchor constraintEqualToAnchor:self.importContainer.trailingAnchor],
        [self.importFailedTableView.bottomAnchor constraintEqualToAnchor:self.importContainer.bottomAnchor],
    ]];
}

- (void)setupMergeUI {
    UIView *headerCard = [[UIView alloc] init];
    [AINoteTheme applyCardShadow:headerCard cornerRadius:16];
    headerCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mergeContainer addSubview:headerCard];

    self.mergeStatusLabel = [[UILabel alloc] init];
    self.mergeStatusLabel.text = @"请选择至少 2 条录音进行合并（按选择顺序拼接）";
    self.mergeStatusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    self.mergeStatusLabel.textColor = [AINoteTheme textSecondaryColor];
    self.mergeStatusLabel.numberOfLines = 0;

    self.mergeProgressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.mergeProgressView.progressTintColor = [AINoteTheme primaryColor];
    self.mergeProgressView.trackTintColor = [AINoteTheme separatorColor];
    self.mergeProgressView.hidden = YES;

    self.mergeStartButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [AINoteTheme stylePrimaryButton:self.mergeStartButton title:@"开始合并 (0)"];
    [self.mergeStartButton addTarget:self action:@selector(handleStartMerge) forControlEvents:UIControlEventTouchUpInside];

    self.mergeCancelButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.mergeCancelButton setTitle:@"取消" forState:UIControlStateNormal];
    [self.mergeCancelButton setTitleColor:[AINoteTheme dangerColor] forState:UIControlStateNormal];
    self.mergeCancelButton.backgroundColor = [AINoteTheme dangerSoftBgColor];
    self.mergeCancelButton.layer.cornerRadius = 12;
    self.mergeCancelButton.hidden = YES;
    [self.mergeCancelButton addTarget:self action:@selector(handleCancelMerge) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *btnRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.mergeStartButton, self.mergeCancelButton]];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    [btnRow.heightAnchor constraintEqualToConstant:42].active = YES;
    [self.mergeCancelButton.widthAnchor constraintEqualToConstant:88].active = YES;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.mergeStatusLabel, self.mergeProgressView, btnRow]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [headerCard addSubview:stack];

    self.mergeTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.mergeTableView.backgroundColor = UIColor.clearColor;
    self.mergeTableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.mergeTableView.dataSource = self;
    self.mergeTableView.delegate = self;
    [self.mergeTableView registerClass:[AINoteFileCell class] forCellReuseIdentifier:[AINoteFileCell reuseIdentifier]];
    self.mergeTableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mergeContainer addSubview:self.mergeTableView];

    [NSLayoutConstraint activateConstraints:@[
        [headerCard.topAnchor constraintEqualToAnchor:self.mergeContainer.topAnchor constant:4],
        [headerCard.leadingAnchor constraintEqualToAnchor:self.mergeContainer.leadingAnchor constant:16],
        [headerCard.trailingAnchor constraintEqualToAnchor:self.mergeContainer.trailingAnchor constant:-16],

        [stack.topAnchor constraintEqualToAnchor:headerCard.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:headerCard.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:headerCard.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:headerCard.bottomAnchor constant:-14],

        [self.mergeTableView.topAnchor constraintEqualToAnchor:headerCard.bottomAnchor constant:8],
        [self.mergeTableView.leadingAnchor constraintEqualToAnchor:self.mergeContainer.leadingAnchor],
        [self.mergeTableView.trailingAnchor constraintEqualToAnchor:self.mergeContainer.trailingAnchor],
        [self.mergeTableView.bottomAnchor constraintEqualToAnchor:self.mergeContainer.bottomAnchor],
    ]];
}

#pragma mark - Tab Switching

- (void)handleTabChanged:(UISegmentedControl *)sender {
    [self applySelectedTab:(AINoteToolTab)sender.selectedSegmentIndex];
}

- (void)applySelectedTab:(AINoteToolTab)tab {
    self.currentTab = tab;
    self.segmentedControl.selectedSegmentIndex = tab;
    self.offlineContainer.hidden = (tab != AINoteToolTabOfflineTransfer);
    self.importContainer.hidden = (tab != AINoteToolTabAudioImport);
    self.mergeContainer.hidden = (tab != AINoteToolTabMerge);
}

#pragma mark - Data Loading

- (void)loadInitialData {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] getDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.devices = deviceList ?: @[];
            if (weakSelf.deviceId.length == 0 && weakSelf.devices.count > 0) {
                [weakSelf switchOfflineListenerToDeviceId:weakSelf.devices.firstObject.devId];
            }
            [weakSelf refreshDeviceButtonTitle];
            [weakSelf refreshOfflineStatus];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf refreshOfflineStatus];
        });
    }];

    [self refreshImportStatus];
    [self refreshMergeCandidatesAndStatus];
}

- (void)refreshDeviceButtonTitle {
    NSString *title = @"选择已连接设备";
    for (ThingSmartDeviceModel *d in self.devices) {
        if ([d.devId isEqualToString:self.deviceId]) {
            title = [NSString stringWithFormat:@"%@ (%@)", d.name ?: d.devId, d.isOnline ? @"在线" : @"离线"];
            break;
        }
    }
    if ([title isEqualToString:@"选择已连接设备"] && self.deviceId.length > 0) {
        title = self.deviceId;
    }
    [self.devicePickerButton setTitle:title forState:UIControlStateNormal];
}

- (void)refreshOfflineStatus {
    if (self.deviceId.length == 0) {
        self.offlineSummaryLabel.text = @"当前没有可用硬件设备，请先配网或选择设备。";
        return;
    }
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] getDeviceOfflineFileStatus:self.deviceId
                                                                       success:^(ThingAudioRecordFileTransferRecoder * _Nonnull status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf applyOfflineRecorder:status];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.offlineSummaryLabel.text = [NSString stringWithFormat:@"获取离线文件失败：%@", error.localizedDescription ?: @""];
        });
    }];
}

- (void)refreshImportStatus {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] getAudioImportStatusWithSuccess:^(ThingAudioFileImportStatus * _Nonnull status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf applyImportStatus:status];
        });
    } failure:nil];
}

- (void)refreshMergeCandidatesAndStatus {
    ThingAudioRecordQueryFilesByCategoryParams *params = [[ThingAudioRecordQueryFilesByCategoryParams alloc] init];
    params.orderBy = @1;
    params.asc = @0;
    __weak typeof(self) weakSelf = self;
    [[ThingAudioNoteManager sharedInstance] queryFilesByCategoryWithParams:params
                                                                   success:^(NSArray<ThingAudioRecordFile *> * _Nonnull files) {
        weakSelf.mergeCandidates = files ?: @[];
        [weakSelf.mergeTableView reloadData];
    } failure:nil];

    [[ThingAudioDetectManagerNative sharedInstance] getFileMergeStatusWithSuccess:^(ThingAudioRecordMergeOperatorStatus * _Nonnull status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf applyMergeStatus:status];
        });
    } failure:nil];
}

#pragma mark - Actions: Offline Transfer

- (void)handlePickDevice {
    if (self.devices.count == 0) {
        [self showToast:@"暂无可选择的设备"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    for (ThingSmartDeviceModel *d in self.devices) {
        [items addObject:[AINativeSelectionItem itemWithTitle:(d.name ?: d.devId)
                                                    subtitle:(d.isOnline ? @"在线" : @"离线")
                                                    iconName:@"headphones"
                                                    selected:[d.devId isEqualToString:self.deviceId]
                                                     handler:^{
            [weakSelf switchOfflineListenerToDeviceId:d.devId];
            [weakSelf refreshDeviceButtonTitle];
            [weakSelf refreshOfflineStatus];
        }]];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self title:@"选择硬件设备" subtitle:nil items:items];
}

- (void)handleStartOfflineDownload {
    if (self.deviceId.length == 0) {
        [self showToast:@"请先选择设备"];
        return;
    }
    ThingAudioRecordTransferChannel channel = self.channelControl.selectedSegmentIndex == 1
        ? ThingAudioRecordTransferChannelAP
        : ThingAudioRecordTransferChannelBle;
    long sessionId = (long)(self.offlineRecorder ? self.offlineRecorder.sessionId : 0);
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] loadOfflineFileWithDeviceId:self.deviceId
                                                                       channel:channel
                                                                     sessionId:sessionId
                                                                       success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已发起离线文件传输"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"启动传输失败"];
        });
    }];
}

- (void)handleSwitchOfflineChannel {
    if (self.deviceId.length == 0 || !self.offlineRecorder) {
        [self showToast:@"暂无可切换的传输任务"];
        return;
    }
    ThingAudioRecordTransferChannel target = self.channelControl.selectedSegmentIndex == 1
        ? ThingAudioRecordTransferChannelBle
        : ThingAudioRecordTransferChannelAP;
    self.channelControl.selectedSegmentIndex = (target == ThingAudioRecordTransferChannelAP) ? 1 : 0;
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] switchModeLoadOfflineFileWithDeviceId:self.deviceId
                                                                                 channel:target
                                                                               sessionId:(long)self.offlineRecorder.sessionId
                                                                                 success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:target == ThingAudioRecordTransferChannelAP ? @"已切换到热点快传 (AP)" : @"已切换到蓝牙 (BLE)"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"切换通道失败"];
        });
    }];
}

#pragma mark - Actions: Audio Import

- (void)handleStartImport {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] startImportWithSuccess:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已启动音频导入"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"导入启动失败"];
        });
    }];
}

- (void)handleRetryImport {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] retryImportWithSuccess:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"正在重试失败文件"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"重试失败"];
        });
    }];
}

- (void)handleCancelImport {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] cancelImportWithSuccess:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已取消导入"];
        });
    } failure:^(NSError * _Nonnull error) {
        [[ThingAudioDetectManagerNative sharedInstance] cancelRetryWithSuccess:nil failure:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"已尝试取消"];
        });
    }];
}

#pragma mark - Actions: Merge

- (void)handleStartMerge {
    if (self.selectedMergeRecordIds.count < 2) {
        [self showToast:@"请至少选择 2 条录音"];
        return;
    }
    ThingAudioRecordFileMergeParams *params = [[ThingAudioRecordFileMergeParams alloc] init];
    params.recordIdList = [self.selectedMergeRecordIds copy];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] mergeRecordList:params success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已开始合并录音"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"合并启动失败"];
        });
    }];
}

- (void)handleCancelMerge {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] cancelMergeRecordListWithSuccess:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已取消合并"];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"取消失败"];
        });
    }];
}

#pragma mark - State Rendering

- (void)applyOfflineRecorder:(ThingAudioRecordFileTransferRecoder *)recoder {
    self.offlineRecorder = recoder;
    NSString *statusText = @"未开始";
    if (recoder.status == ThingAudioRecordFileTransferStatusDownloading) {
        statusText = @"下载中";
    } else if (recoder.status == ThingAudioRecordFileTransferStatusEnded) {
        statusText = @"已完成";
    }
    NSString *etaText = recoder.remainingDownloadTime > 0
        ? [NSString stringWithFormat:@"剩余 %llds", recoder.remainingDownloadTime]
        : @"--";
    self.offlineSummaryLabel.text = [NSString stringWithFormat:
        @"状态：%@ · 进度 %ld/%ld · 速度 %.1f KB/s · %@%@",
        statusText,
        (long)recoder.downloadedCount,
        (long)recoder.totalCount,
        recoder.speed,
        etaText,
        recoder.errorCode != 0 ? [NSString stringWithFormat:@"\n错误码：%ld", (long)recoder.errorCode] : @""];
    self.offlineProgressView.progress = MAX(0, MIN(1, recoder.downloadedFileProgress / 100.0));
    [self.offlineTableView reloadData];
}

- (void)applyImportStatus:(ThingAudioFileImportStatus *)status {
    self.importStatus = status;
    NSInteger total = status.totalFileCount.integerValue;
    NSInteger success = status.successCount.integerValue;
    NSInteger failed = status.failedFiles.count;
    float progress = total > 0 ? (float)success / (float)total : 0.0f;
    self.importProgressView.progress = progress;

    switch (status.status) {
        case ThingAudioFileImportStatusTypeImporting:
            self.importStatusLabel.text = @"正在导入音频…";
            self.importDetailLabel.text = [NSString stringWithFormat:@"已完成 %ld / %ld 个文件", (long)status.completeCount.integerValue, (long)total];
            break;
        case ThingAudioFileImportStatusTypeCompleted:
            self.importStatusLabel.text = failed > 0 ? @"导入完成（含失败项）" : @"导入完成";
            self.importDetailLabel.text = [NSString stringWithFormat:@"成功 %ld 个，失败 %ld 个", (long)success, (long)failed];
            if (self.onFilesChanged) { self.onFilesChanged(); }
            break;
        case ThingAudioFileImportStatusTypeInterrupted:
        case ThingAudioFileImportStatusTypeShareImportFailed:
            self.importStatusLabel.text = @"导入异常中断";
            self.importDetailLabel.text = status.errorMessage ?: @"请重试或重新选择文件";
            break;
        default:
            self.importStatusLabel.text = @"本地音频导入";
            self.importDetailLabel.text = @"支持 MP3 / M4A / WAV / AAC / MP4 等格式，导入后自动转码入库。";
            break;
    }
    [self.importFailedTableView reloadData];
}

- (void)applyMergeStatus:(ThingAudioRecordMergeOperatorStatus *)status {
    self.mergeStatus = status;
    BOOL running = (status.status == 1);
    self.mergeProgressView.hidden = !running;
    self.mergeCancelButton.hidden = !running;
    self.mergeProgressView.progress = MAX(0, MIN(1, status.progress / 100.0));
    if (running) {
        self.mergeStatusLabel.text = [NSString stringWithFormat:@"正在合并 (%ld%%)…", (long)status.progress];
    } else if (status.status == 2) {
        self.mergeStatusLabel.text = @"合并完成！已生成新的合并录音。";
        [self.selectedMergeRecordIds removeAllObjects];
        [self updateMergeButtonTitle];
        if (self.onFilesChanged) { self.onFilesChanged(); }
    } else if (status.status == 3) {
        self.mergeStatusLabel.text = [NSString stringWithFormat:@"合并异常结束 (错误码 %ld)", (long)status.errorCode];
    } else {
        self.mergeStatusLabel.text = [NSString stringWithFormat:@"已选择 %lu 条录音（按点击顺序拼接）", (unsigned long)self.selectedMergeRecordIds.count];
    }
}

- (void)updateMergeButtonTitle {
    [self.mergeStartButton setTitle:[NSString stringWithFormat:@"开始合并 (%lu)", (unsigned long)self.selectedMergeRecordIds.count]
                           forState:UIControlStateNormal];
}

#pragma mark - Delegates

- (void)fileTransferWithDeviceId:(NSString *)deviceId onProcessResult:(ThingAudioRecordFileTransferRecoder *)transferRecoder {
    if (self.deviceId.length > 0 && ![deviceId isEqualToString:self.deviceId]) { return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        [self applyOfflineRecorder:transferRecoder];
        if (transferRecoder.status == ThingAudioRecordFileTransferStatusEnded && self.onFilesChanged) {
            self.onFilesChanged();
        }
    });
}

- (void)onFileImportStatusEvent:(ThingAudioFileImportStatus *)status {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self applyImportStatus:status];
    });
}

- (void)onFileMergeEventStatus:(ThingAudioRecordMergeOperatorStatus *)status {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self applyMergeStatus:status];
    });
}

#pragma mark - UITableViewDataSource / Delegate

- (NSArray<ThingAudioRecordFile *> *)allOfflineFiles {
    NSMutableArray<ThingAudioRecordFile *> *all = [NSMutableArray array];
    if (self.offlineRecorder.waitingFiles.count) { [all addObjectsFromArray:self.offlineRecorder.waitingFiles]; }
    if (self.offlineRecorder.failedFiles.count) { [all addObjectsFromArray:self.offlineRecorder.failedFiles]; }
    if (self.offlineRecorder.successedFiles.count) { [all addObjectsFromArray:self.offlineRecorder.successedFiles]; }
    return all;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (tableView == self.offlineTableView) {
        return [self allOfflineFiles].count;
    }
    if (tableView == self.importFailedTableView) {
        return self.importStatus.failedFiles.count;
    }
    return self.mergeCandidates.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (tableView == self.mergeTableView) {
        AINoteFileCell *cell = [tableView dequeueReusableCellWithIdentifier:[AINoteFileCell reuseIdentifier] forIndexPath:indexPath];
        ThingAudioRecordFile *file = self.mergeCandidates[indexPath.row];
        BOOL selected = file.recordId.length > 0 && [self.selectedMergeRecordIds containsObject:file.recordId];
        [cell configureWithFile:file recycleMode:NO selectionMode:YES selected:selected searchSnippet:nil];
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ToolSimpleCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ToolSimpleCell"];
        cell.backgroundColor = [AINoteTheme cardBackgroundColor];
        cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
        cell.detailTextLabel.textColor = [AINoteTheme textTertiaryColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    if (tableView == self.offlineTableView) {
        ThingAudioRecordFile *file = [self allOfflineFiles][indexPath.row];
        cell.textLabel.text = file.name.length > 0 ? file.name : (file.filePath ?: @"离线录音");
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@",
                                     [AINoteTheme formatDateTimestamp:file.recordTime],
                                     [AINoteTheme formatDurationMs:file.duration]];
    } else {
        ThingAudioFileImportFailedFileInfo *info = self.importStatus.failedFiles[indexPath.row];
        cell.textLabel.text = info.fileName;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"错误 %ld：%@", (long)info.errorCode, info.errorMessage ?: @""];
        cell.detailTextLabel.textColor = [AINoteTheme dangerColor];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (tableView != self.mergeTableView) { return; }
    ThingAudioRecordFile *file = self.mergeCandidates[indexPath.row];
    if (file.recordId.length == 0) { return; }
    if ([self.selectedMergeRecordIds containsObject:file.recordId]) {
        [self.selectedMergeRecordIds removeObject:file.recordId];
    } else {
        [self.selectedMergeRecordIds addObject:file.recordId];
    }
    [self updateMergeButtonTitle];
    self.mergeStatusLabel.text = [NSString stringWithFormat:@"已选择 %lu 条录音（按点击顺序拼接）", (unsigned long)self.selectedMergeRecordIds.count];
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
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

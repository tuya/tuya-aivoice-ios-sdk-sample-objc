//
//  MinePermissionsViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "MinePermissionsViewController.h"
#import "AINativeTheme.h"
#import "DeviceService.h"
#import <TUniAudioDetectManager/ThingAudioAuthorizationManager.h>
#import <TUniAudioDetectManager/ThingAudioBusinessContext.h>

@interface MinePermissionsViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *permissionStatuses;
@property (nonatomic, copy) NSArray<ThingAudioDeviceCapabilities *> *deviceCapabilities;
@property (nonatomic, strong, nullable) ThingAudioAvailabilityResult *lastAvailabilityResult;
@property (nonatomic, copy, nullable) NSString *currentOwnerId;

@end

@implementation MinePermissionsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"系统权限与设备能力";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.permissionStatuses = [NSMutableDictionary dictionary];
    self.deviceCapabilities = @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"刷新"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(refreshAll)];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorColor = [AINativeTheme hairlineColor];
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self refreshAll];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshPermissionsOnly];
}

#pragma mark - Data Loading

- (void)refreshPermissionsOnly {
    ThingAudioAuthorizationManager *mgr = [ThingAudioAuthorizationManager sharedInstance];
    NSArray<NSNumber *> *types = @[
        @(ThingAudioPermissionTypeMicrophone),
        @(ThingAudioPermissionTypeBluetooth),
        @(ThingAudioPermissionTypeLocalNetwork),
    ];
    for (NSNumber *t in types) {
        ThingAudioPermissionStatus status = [mgr queryPermissionStatusForType:(ThingAudioPermissionType)t.integerValue];
        self.permissionStatuses[t] = @(status);
    }
    [self.tableView reloadData];
}

- (void)refreshAll {
    [self refreshPermissionsOnly];

    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        if (!weakSelf) { return; }
        weakSelf.currentOwnerId = homeId > 0 ? [NSString stringWithFormat:@"%lld", homeId] : nil;
        [weakSelf loadDeviceCapabilities];
    }];
}

- (void)loadDeviceCapabilities {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] getDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList) {
        NSMutableArray<ThingAudioDeviceCapabilities *> *caps = [NSMutableArray array];
        dispatch_group_t group = dispatch_group_create();
        ThingAudioAuthorizationManager *mgr = [ThingAudioAuthorizationManager sharedInstance];

        // Also check app source ("PHONE") capabilities
        dispatch_group_enter(group);
        [mgr getDeviceCapabilitiesForDeviceId:@"PHONE" success:^(ThingAudioDeviceCapabilities *capabilities) {
            if (capabilities) { [caps addObject:capabilities]; }
            dispatch_group_leave(group);
        } failure:^(NSError *error) {
            dispatch_group_leave(group);
        }];

        for (ThingSmartDeviceModel *device in deviceList ?: @[]) {
            if (device.devId.length == 0) { continue; }
            dispatch_group_enter(group);
            [mgr getDeviceCapabilitiesForDeviceId:device.devId success:^(ThingAudioDeviceCapabilities *capabilities) {
                if (capabilities) { [caps addObject:capabilities]; }
                dispatch_group_leave(group);
            } failure:^(NSError *error) {
                dispatch_group_leave(group);
            }];
        }

        dispatch_group_notify(group, dispatch_get_main_queue(), ^{
            weakSelf.deviceCapabilities = [caps copy];
            [weakSelf.tableView reloadData];
        });
    } failure:^(NSError *error) {
        // Keep existing list on failure
    }];
}

- (void)runCompositeAvailabilityCheck {
    ThingAudioAvailabilityRequest *req = [[ThingAudioAvailabilityRequest alloc] init];
    ThingAudioBusinessContext *ctx = [[ThingAudioBusinessContext alloc] init];
    ctx.ownerId = self.currentOwnerId;
    ctx.source = ThingAudioSourceTypePhone;
    req.context = ctx;
    req.requiredPermissions = @[
        @(ThingAudioPermissionTypeMicrophone),
        @(ThingAudioPermissionTypeBluetooth),
    ];
    req.requiredAgreementTypes = @[];
    req.checkDeviceCapability = NO;
    req.checkBenefit = (self.currentOwnerId.length > 0);

    __weak typeof(self) weakSelf = self;
    [[ThingAudioAuthorizationManager sharedInstance] checkAvailabilityWithRequest:req completion:^(ThingAudioAvailabilityResult *result) {
        weakSelf.lastAvailabilityResult = result;
        [weakSelf.tableView reloadData];

        NSString *title = result.available ? @"可用性检查通过" : @"存在待处理项";
        NSString *msg = result.available
            ? @"登录态、系统权限与权益均已就绪。"
            : ([result.unavailableReasons componentsJoinedByString:@"\n"] ?: @"请检查权限或权益状态。");
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
        if (result.suggestedAction == ThingAudioAvailabilitySuggestedActionOpenSystemSettings) {
            [alert addAction:[UIAlertAction actionWithTitle:@"前往设置" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [weakSelf openSystemSettings];
            }]];
        }
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [weakSelf presentViewController:alert animated:YES completion:nil];
    }];
}

- (void)openSystemSettings {
    NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
    if (url && [[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

#pragma mark - Helpers

- (NSString *)titleForPermission:(ThingAudioPermissionType)type {
    switch (type) {
        case ThingAudioPermissionTypeMicrophone: return @"麦克风权限";
        case ThingAudioPermissionTypeBluetooth: return @"蓝牙权限";
        case ThingAudioPermissionTypeLocalNetwork: return @"本地网络权限";
    }
}

- (NSString *)subtitleForPermission:(ThingAudioPermissionType)type {
    switch (type) {
        case ThingAudioPermissionTypeMicrophone: return @"用于手机录音、面对面与同声传译";
        case ThingAudioPermissionTypeBluetooth: return @"用于连接耳机/录音笔与 BLE 传输";
        case ThingAudioPermissionTypeLocalNetwork: return @"用于 Wi-Fi 快传离线音频文件";
    }
}

- (NSString *)labelForPermissionStatus:(ThingAudioPermissionStatus)status {
    switch (status) {
        case ThingAudioPermissionStatusAuthorized: return @"已授权";
        case ThingAudioPermissionStatusDenied: return @"已拒绝";
        case ThingAudioPermissionStatusRestricted: return @"受限制";
        case ThingAudioPermissionStatusUnsupported: return @"不支持";
        case ThingAudioPermissionStatusNotDetermined: return @"未询问";
    }
}

- (UIColor *)colorForPermissionStatus:(ThingAudioPermissionStatus)status {
    switch (status) {
        case ThingAudioPermissionStatusAuthorized: return [AINativeTheme successColor];
        case ThingAudioPermissionStatusDenied:
        case ThingAudioPermissionStatusRestricted: return [AINativeTheme dangerColor];
        default: return [AINativeTheme warningColor];
    }
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3; // System permissions
        case 1: return MAX(1, (NSInteger)self.deviceCapabilities.count); // Device capabilities
        case 2: return 1; // Availability check action
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"系统权限";
        case 1: return @"设备能力概览";
        case 2: return @"综合检测";
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"PermCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"PermCell"];
    }
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    cell.textLabel.font = [AINativeTheme cardTitleFont];
    cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
    cell.detailTextLabel.font = [AINativeTheme captionFont];
    cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
    cell.detailTextLabel.numberOfLines = 2;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        ThingAudioPermissionType type = (ThingAudioPermissionType)indexPath.row;
        ThingAudioPermissionStatus status = (ThingAudioPermissionStatus)[self.permissionStatuses[@(type)] integerValue];
        cell.textLabel.text = [self titleForPermission:type];
        cell.detailTextLabel.text = [self subtitleForPermission:type];
        UIColor *statusColor = [self colorForPermissionStatus:status];
        UILabel *badge = [[UILabel alloc] init];
        badge.text = [self labelForPermissionStatus:status];
        badge.font = [AINativeTheme captionMediumFont];
        badge.textColor = statusColor;
        [badge sizeToFit];
        cell.accessoryView = badge;
    } else if (indexPath.section == 1) {
        if (self.deviceCapabilities.count == 0) {
            cell.textLabel.text = @"暂无设备能力数据";
            cell.detailTextLabel.text = @"添加设备或点击右上角刷新";
        } else {
            ThingAudioDeviceCapabilities *cap = self.deviceCapabilities[indexPath.row];
            cell.textLabel.text = cap.isAppSource ? @"本机手机音源 (PHONE)" : (cap.deviceName.length > 0 ? cap.deviceName : cap.deviceId);
            NSMutableArray<NSString *> *flags = [NSMutableArray array];
            [flags addObject:cap.isOnline ? @"在线" : @"离线"];
            if (cap.isBluetoothConnected) { [flags addObject:@"蓝牙已连"]; }
            if (cap.supportsRecord) { [flags addObject:@"录音"]; }
            if (cap.supportsAPTransfer) { [flags addObject:@"Wi-Fi快传"]; }
            if (cap.supportsCallTranslate) { [flags addObject:@"通话翻译"]; }
            if (cap.supportsTTS) { [flags addObject:@"TTS"]; }
            cell.detailTextLabel.text = [flags componentsJoinedByString:@" · "];
        }
    } else if (indexPath.section == 2) {
        cell.textLabel.text = @"一键检查录音与转写可用性";
        cell.textLabel.textColor = [AINativeTheme primaryColor];
        if (self.lastAvailabilityResult) {
            cell.detailTextLabel.text = self.lastAvailabilityResult.available ? @"上次结果：全部就绪" : [NSString stringWithFormat:@"上次结果：%lu 项待处理", (unsigned long)self.lastAvailabilityResult.unavailableReasons.count];
        } else {
            cell.detailTextLabel.text = @"非侵入式检查登录态、系统权限与权益";
        }
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    __weak typeof(self) weakSelf = self;
    ThingAudioAuthorizationManager *mgr = [ThingAudioAuthorizationManager sharedInstance];

    if (indexPath.section == 0) {
        ThingAudioPermissionType type = (ThingAudioPermissionType)indexPath.row;
        ThingAudioPermissionStatus current = (ThingAudioPermissionStatus)[self.permissionStatuses[@(type)] integerValue];
        if (current == ThingAudioPermissionStatusDenied) {
            [self openSystemSettings];
            return;
        }
        [mgr requestPermissionForType:type completion:^(ThingAudioPermissionStatus status, NSError * _Nullable error) {
            if (!weakSelf) { return; }
            weakSelf.permissionStatuses[@(type)] = @(status);
            [weakSelf.tableView reloadData];
        }];
    } else if (indexPath.section == 2) {
        [self runCompositeAvailabilityCheck];
    }
}

@end

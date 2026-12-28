#import "DeviceManagementViewController.h"
#import "DeviceService.h"
#import <ThingSmartBizCore/ThingSmartBizCore.h>
#import <ThingModuleServices/ThingPanelProtocol.h>

#pragma mark - Full-Width Device Card Cell

@interface DeviceManagementCardCell : UITableViewCell
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UIView *iconBadge;
@property (nonatomic, strong) UIImageView *iconImageView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *typeLabel;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *reconnectButton;
@property (nonatomic, strong) UIActivityIndicatorView *reconnectSpinner;
@property (nonatomic, strong) UIImageView *chevronView;
@property (nonatomic, copy, nullable) dispatch_block_t onReconnectTap;
@end

@implementation DeviceManagementCardCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.contentView.backgroundColor = UIColor.clearColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.accessoryType = UITableViewCellAccessoryNone;

        _cardView = [[UIView alloc] init];
        _cardView.backgroundColor = UIColor.whiteColor;
        _cardView.layer.cornerRadius = 18;
        _cardView.layer.cornerCurve = kCACornerCurveContinuous;
        _cardView.layer.shadowColor = UIColor.blackColor.CGColor;
        _cardView.layer.shadowOpacity = 0.035;
        _cardView.layer.shadowOffset = CGSizeMake(0, 2);
        _cardView.layer.shadowRadius = 8;
        _cardView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_cardView];

        _iconBadge = [[UIView alloc] init];
        _iconBadge.layer.cornerRadius = 14;
        _iconBadge.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_iconBadge];

        _iconImageView = [[UIImageView alloc] init];
        _iconImageView.contentMode = UIViewContentModeScaleAspectFit;
        _iconImageView.translatesAutoresizingMaskIntoConstraints = NO;
        [_iconBadge addSubview:_iconImageView];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        _nameLabel.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;

        _typeLabel = [[UILabel alloc] init];
        _typeLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        _typeLabel.textColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];

        _statusDot = [[UIView alloc] init];
        _statusDot.layer.cornerRadius = 3.5;
        _statusDot.translatesAutoresizingMaskIntoConstraints = NO;
        [_statusDot.widthAnchor constraintEqualToConstant:7].active = YES;
        [_statusDot.heightAnchor constraintEqualToConstant:7].active = YES;

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];

        UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[_statusDot, _statusLabel, _typeLabel, [UIView new]]];
        metaRow.axis = UILayoutConstraintAxisHorizontal;
        metaRow.alignment = UIStackViewAlignmentCenter;
        metaRow.spacing = 6;

        UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[_nameLabel, metaRow]];
        textStack.axis = UILayoutConstraintAxisVertical;
        textStack.spacing = 5;
        textStack.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:textStack];

        _reconnectButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [_reconnectButton setTitle:@"回连" forState:UIControlStateNormal];
        [_reconnectButton setTitleColor:[UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0] forState:UIControlStateNormal];
        _reconnectButton.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _reconnectButton.backgroundColor = [UIColor colorWithRed:0xEA/255.0 green:0xF2/255.0 blue:0xFF/255.0 alpha:1.0];
        _reconnectButton.layer.cornerRadius = 13;
        _reconnectButton.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 12);
        [_reconnectButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_reconnectButton setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_reconnectButton addTarget:self action:@selector(reconnectButtonTapped) forControlEvents:UIControlEventTouchUpInside];
        _reconnectButton.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_reconnectButton];

        _reconnectSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        _reconnectSpinner.color = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
        _reconnectSpinner.hidesWhenStopped = YES;
        _reconnectSpinner.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_reconnectSpinner];

        UIImageSymbolConfiguration *chevCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
        _chevronView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chevCfg]];
        _chevronView.tintColor = [UIColor colorWithRed:0xC0/255.0 green:0xC5/255.0 blue:0xCF/255.0 alpha:1.0];
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        _chevronView.translatesAutoresizingMaskIntoConstraints = NO;
        [_cardView addSubview:_chevronView];

        [NSLayoutConstraint activateConstraints:@[
            [_cardView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:6],
            [_cardView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6],
            [_cardView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_cardView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],

            [_iconBadge.leadingAnchor constraintEqualToAnchor:_cardView.leadingAnchor constant:14],
            [_iconBadge.centerYAnchor constraintEqualToAnchor:_cardView.centerYAnchor],
            [_iconBadge.widthAnchor constraintEqualToConstant:44],
            [_iconBadge.heightAnchor constraintEqualToConstant:44],

            [_iconImageView.centerXAnchor constraintEqualToAnchor:_iconBadge.centerXAnchor],
            [_iconImageView.centerYAnchor constraintEqualToAnchor:_iconBadge.centerYAnchor],
            [_iconImageView.widthAnchor constraintEqualToConstant:23],
            [_iconImageView.heightAnchor constraintEqualToConstant:23],

            [textStack.leadingAnchor constraintEqualToAnchor:_iconBadge.trailingAnchor constant:12],
            [textStack.centerYAnchor constraintEqualToAnchor:_cardView.centerYAnchor],
            [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_reconnectButton.leadingAnchor constant:-10],

            [_reconnectButton.trailingAnchor constraintEqualToAnchor:_chevronView.leadingAnchor constant:-10],
            [_reconnectButton.centerYAnchor constraintEqualToAnchor:_cardView.centerYAnchor],
            [_reconnectButton.heightAnchor constraintEqualToConstant:28],

            [_reconnectSpinner.centerXAnchor constraintEqualToAnchor:_reconnectButton.centerXAnchor],
            [_reconnectSpinner.centerYAnchor constraintEqualToAnchor:_reconnectButton.centerYAnchor],

            [_chevronView.trailingAnchor constraintEqualToAnchor:_cardView.trailingAnchor constant:-14],
            [_chevronView.centerYAnchor constraintEqualToAnchor:_cardView.centerYAnchor],
            [_chevronView.widthAnchor constraintEqualToConstant:10],
            [_chevronView.heightAnchor constraintEqualToConstant:16],
        ]];
    }
    return self;
}

- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    [UIView animateWithDuration:0.12 animations:^{
        self.cardView.alpha = highlighted ? 0.85 : 1.0;
    }];
}

- (void)reconnectButtonTapped {
    if (self.onReconnectTap) {
        self.onReconnectTap();
    }
}

- (void)configureWithDevice:(ThingSmartDeviceModel *)device
                     online:(BOOL)online
                   typeName:(NSString *)typeName
                reconnecting:(BOOL)reconnecting {
    self.nameLabel.text = device.name.length > 0 ? device.name : @"未命名设备";
    self.typeLabel.text = [NSString stringWithFormat:@"· %@", typeName];

    UIColor *onlineGreen = [UIColor colorWithRed:0x16/255.0 green:0xA3/255.0 blue:0x4A/255.0 alpha:1.0];
    UIColor *offlineGray = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    self.statusDot.backgroundColor = online ? onlineGreen : offlineGray;
    self.statusLabel.text = online ? @"在线" : @"离线";
    self.statusLabel.textColor = online ? onlineGreen : offlineGray;

    NSString *symbol = @"wave.3.right.circle";
    if ([typeName containsString:@"耳机"]) {
        symbol = @"airpodspro";
    } else if ([typeName containsString:@"录音卡"]) {
        symbol = @"creditcard";
    } else if ([typeName containsString:@"眼镜"]) {
        symbol = @"eyeglasses";
    }
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    self.iconImageView.image = [UIImage systemImageNamed:symbol withConfiguration:cfg] ?: [UIImage systemImageNamed:@"headphones" withConfiguration:cfg];
    self.iconImageView.tintColor = online ? brandBlue : offlineGray;
    self.iconBadge.backgroundColor = online
        ? [UIColor colorWithRed:0xEA/255.0 green:0xF2/255.0 blue:0xFF/255.0 alpha:1.0]
        : [UIColor colorWithRed:0xF1/255.0 green:0xF3/255.0 blue:0xF6/255.0 alpha:1.0];

    if (reconnecting) {
        self.reconnectButton.hidden = YES;
        [self.reconnectSpinner startAnimating];
    } else {
        [self.reconnectSpinner stopAnimating];
        self.reconnectButton.hidden = online;
    }
}

@end

#pragma mark - DeviceManagementViewController

@interface DeviceManagementViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;
@property (nonatomic, strong) NSMutableSet<NSString *> *reconnectingIds;
@property (nonatomic, assign) BOOL isRefreshing;
@property (nonatomic, strong) UILabel *toastLabel;
@end

@implementation DeviceManagementViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.devices = @[];
    self.reconnectingIds = [NSMutableSet set];

    __weak typeof(self) weakSelf = self;
    [self configureFamilyNavigationWithTitle:@"设备管理"
                                   leftTitle:nil
                                  leftAction:nil
                                  rightTitle:@"刷新"
                                 rightAction:^{
        [weakSelf refreshDevicesFromCloudShowFeedback:YES];
    }];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    [self styleFamilyTableView:self.tableView];
    self.tableView.rowHeight = 84;
    self.tableView.estimatedRowHeight = 84;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.tableView registerClass:[DeviceManagementCardCell class] forCellReuseIdentifier:@"DeviceManagementCardCell"];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(pullToRefreshTriggered) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = self.refreshControl;

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleCellLongPress:)];
    longPress.minimumPressDuration = 0.5;
    [self.tableView addGestureRecognizer:longPress];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.familyContentGuide.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.familyContentGuide.bottomAnchor],
    ]];

    // Show cached devices immediately, then sync from cloud.
    [self loadCachedDevices];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshDevicesFromCloudShowFeedback:NO];
}

#pragma mark - Loading

- (void)loadCachedDevices {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] getDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> *devices) {
        weakSelf.devices = devices ?: @[];
        [weakSelf.tableView reloadData];
    } failure:^(NSError *error) {
        (void)error;
    }];
}

- (void)pullToRefreshTriggered {
    [self refreshDevicesFromCloudShowFeedback:YES];
}

- (void)refreshDevicesFromCloudShowFeedback:(BOOL)showFeedback {
    if (self.isRefreshing) { return; }
    self.isRefreshing = YES;
    [self setFamilyNavigationRightEnabled:NO];
    [self.familyNavigationRightButton setTitle:@"刷新中..." forState:UIControlStateNormal];

    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] refreshDeviceListWithSuccess:^(NSArray<ThingSmartDeviceModel *> *devices) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isRefreshing = NO;
        [self setFamilyNavigationRightEnabled:YES];
        [self.familyNavigationRightButton setTitle:@"刷新" forState:UIControlStateNormal];
        [self.refreshControl endRefreshing];
        self.devices = devices ?: @[];
        [self.tableView reloadData];
        if (showFeedback) {
            [self showToast:[NSString stringWithFormat:@"已刷新（%lu 台设备）", (unsigned long)self.devices.count]];
        }
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        self.isRefreshing = NO;
        [self setFamilyNavigationRightEnabled:YES];
        [self.familyNavigationRightButton setTitle:@"刷新" forState:UIControlStateNormal];
        [self.refreshControl endRefreshing];
        if (showFeedback) {
            [self showToast:error.localizedDescription ?: @"刷新失败，请稍后重试"];
        }
    }];
}

#pragma mark - Reconnect

- (void)reconnectDevice:(ThingSmartDeviceModel *)device {
    if (!device || device.devId.length == 0) { return; }
    if ([self.reconnectingIds containsObject:device.devId]) { return; }

    [self.reconnectingIds addObject:device.devId];
    [self.tableView reloadData];
    [self showToast:[NSString stringWithFormat:@"正在回连 %@...", device.name ?: @"设备"]];

    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] reconnectDevice:device success:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        [self.reconnectingIds removeObject:device.devId];
        [self.tableView reloadData];
        [self showToast:[NSString stringWithFormat:@"%@ 已回连", device.name ?: @"设备"]];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [weakSelf refreshDevicesFromCloudShowFeedback:NO];
        });
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) { return; }
        [self.reconnectingIds removeObject:device.devId];
        [self.tableView reloadData];
        [self showToast:error.localizedDescription ?: @"回连失败，请确认设备在附近"];
    }];
}

#pragma mark - Toast

- (void)showToast:(NSString *)message {
    if (message.length == 0) { return; }
    [self.toastLabel removeFromSuperview];
    UILabel *label = [[UILabel alloc] init];
    label.text = message;
    label.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
    label.textColor = UIColor.whiteColor;
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 2;
    label.backgroundColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:0.90];
    label.layer.cornerRadius = 18;
    label.layer.masksToBounds = YES;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:label];
    self.toastLabel = label;

    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [label.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-28],
        [label.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-48],
        [label.heightAnchor constraintGreaterThanOrEqualToConstant:36],
    ]];
    // Padding via layout margins / attributed spaces
    label.text = [NSString stringWithFormat:@"  %@  ", message];

    label.alpha = 0;
    [UIView animateWithDuration:0.18 animations:^{
        label.alpha = 1;
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.2 animations:^{
            label.alpha = 0;
        } completion:^(BOOL finished) {
            (void)finished;
            if (self.toastLabel == label) {
                [label removeFromSuperview];
                self.toastLabel = nil;
            }
        }];
    });
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.devices.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 32;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 32)];
    UILabel *label = [[UILabel alloc] init];
    label.text = self.devices.count > 0
        ? [NSString stringWithFormat:@"%lu 台设备", (unsigned long)self.devices.count]
        : @"暂无设备";
    label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    label.textColor = [self familySecondaryTextColor];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20],
        [label.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
    ]];
    return header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    DeviceManagementCardCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DeviceManagementCardCell" forIndexPath:indexPath];
    ThingSmartDeviceModel *device = self.devices[indexPath.row];
    DeviceService *svc = [DeviceService sharedInstance];
    BOOL online = [svc isDeviceCurrentlyOnline:device];
    NSString *typeName = [svc displayTypeNameForDevice:device];
    BOOL reconnecting = (device.devId.length > 0 && [self.reconnectingIds containsObject:device.devId]);
    [cell configureWithDevice:device online:online typeName:typeName reconnecting:reconnecting];

    __weak typeof(self) weakSelf = self;
    cell.onReconnectTap = ^{
        [weakSelf reconnectDevice:device];
    };
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    ThingSmartDeviceModel *device = self.devices[indexPath.row];
    [self openDevicePanel:device];
}

- (void)handleCellLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) { return; }
    CGPoint point = [gesture locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath || indexPath.row >= self.devices.count) { return; }
    ThingSmartDeviceModel *device = self.devices[indexPath.row];
    [self showManageActionSheetForDevice:device];
}

- (void)openDevicePanel:(ThingSmartDeviceModel *)device {
    if (!device || device.devId.length == 0) {
        [self showToast:@"设备信息无效，无法打开面板"];
        return;
    }
    ThingSmartDevice *smartDevice = [ThingSmartDevice deviceWithDeviceId:device.devId];
    ThingSmartDeviceModel *targetModel = smartDevice.deviceModel ?: device;
    id<ThingPanelProtocol> impl = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingPanelProtocol)];
    if (!impl) {
        [self showFamilyMessageWithTitle:@"无法打开面板" message:@"当前未注册设备面板服务（ThingPanelProtocol）"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [impl gotoPanelViewControllerWithDevice:targetModel
                                      group:nil
                               initialProps:nil
                               contextProps:nil
                                 completion:^(NSError * _Nullable error) {
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf showToast:error.localizedDescription ?: @"打开设备面板失败"];
            });
        }
    }];
}

- (void)showManageActionSheetForDevice:(ThingSmartDeviceModel *)device {
    DeviceService *svc = [DeviceService sharedInstance];
    BOOL online = [svc isDeviceCurrentlyOnline:device];
    NSString *typeName = [svc displayTypeNameForDevice:device];
    __weak typeof(self) weakSelf = self;

    NSMutableArray<FamilyUIAction *> *actions = [NSMutableArray array];
    FamilyUIAction *openPanel = [FamilyUIAction actionWithTitle:@"打开设备面板" handler:^{
        [weakSelf openDevicePanel:device];
    }];
    FamilyUIAction *reconnect = [FamilyUIAction actionWithTitle:(online ? @"重新连接蓝牙" : @"主动回连蓝牙") handler:^{
        [weakSelf reconnectDevice:device];
    }];
    FamilyUIAction *rename = [FamilyUIAction actionWithTitle:@"修改设备名称" handler:^{
        [weakSelf renameDevice:device];
    }];
    FamilyUIAction *remove = [FamilyUIAction destructiveActionWithTitle:@"删除设备" handler:^{
        [weakSelf confirmRemoveDevice:device];
    }];
    [actions addObject:openPanel];
    [actions addObject:reconnect];
    [actions addObject:rename];
    [actions addObject:remove];

    NSString *subtitle = [NSString stringWithFormat:@"%@ · %@\nID: %@", typeName, online ? @"在线" : @"离线", device.devId ?: @"-"];
    [self showFamilyActionSheetWithTitle:(device.name.length > 0 ? device.name : @"设备")
                                 message:subtitle
                                 actions:actions];
}

- (void)renameDevice:(ThingSmartDeviceModel *)device {
    __weak typeof(self) weakSelf = self;
    [self showFamilyInputDialogWithTitle:@"设备名称"
                                 message:nil
                            placeholders:@[@"请输入设备名称"]
                           initialValues:@[device.name ?: @""]
                           keyboardTypes:nil
                            confirmTitle:@"保存"
                                 confirm:^(NSArray<NSString *> *values) {
        [[DeviceService sharedInstance] renameDevice:device toName:values.firstObject success:^{
            [weakSelf refreshDevicesFromCloudShowFeedback:YES];
        } failure:^(NSError *error) {
            [weakSelf showFamilyMessageWithTitle:@"保存失败" message:error.localizedDescription ?: @""];
        }];
    }];
}

- (void)confirmRemoveDevice:(ThingSmartDeviceModel *)device {
    __weak typeof(self) weakSelf = self;
    [self showFamilyConfirmationWithTitle:@"删除设备？"
                                  message:@"设备将从当前家庭解除绑定。"
                             confirmTitle:@"删除"
                              destructive:YES
                                  confirm:^{
        [[DeviceService sharedInstance] removeDevice:device success:^{
            [weakSelf refreshDevicesFromCloudShowFeedback:YES];
        } failure:^(NSError *error) {
            [weakSelf showFamilyMessageWithTitle:@"删除失败" message:error.localizedDescription ?: @""];
        }];
    }];
}

@end

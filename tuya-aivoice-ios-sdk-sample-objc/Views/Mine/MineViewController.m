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
#import <CoreBluetooth/CoreBluetooth.h>
#import <ThingAIVoiceDebugKit/ThingDiagnosticLogExporter.h>
#import <ThingAIVoiceDebugKit/ThingPerfusionViewController.h>
#import <ThingModuleManager/ThingModule.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>
#import <ThingSmartBaseKit/ThingSmartUser.h>
#import <ThingSmartDeviceCoreKit/ThingSmartBTService.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>
#import <ThingSmartNetworkKit/ThingSmartRequest.h>
#import <TUniAudioDetectManager/ThingAudioBenefitsManager.h>
#import <TUniAudioDetectManager/ThingAudioCloudSyncManager.h>

static NSString * const kMineBTEntryDefaultPID = @"hztiq4li";

#pragma mark - Bluetooth Entry Earphone Activation VC

@interface MineBTEntryActivationViewController : UIViewController <UITextFieldDelegate>

@property (nonatomic, assign) long long homeId;
@property (nonatomic, copy) NSArray<ThingSmartBTModel *> *connectedDevices;
@property (nonatomic, strong, nullable) ThingSmartBTModel *selectedDevice;
@property (nonatomic, assign) BOOL userEditedPID;
@property (nonatomic, assign) BOOL activating;

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIImageView *heroIconView;
@property (nonatomic, strong) UILabel *heroTitleLabel;
@property (nonatomic, strong) UILabel *heroSubtitleLabel;
@property (nonatomic, strong) UIControl *devicePickerRow;
@property (nonatomic, strong) UILabel *deviceNameLabel;
@property (nonatomic, strong) UILabel *deviceMacLabel;
@property (nonatomic, strong) UIImageView *deviceChevronView;
@property (nonatomic, strong) UIButton *rescanButton;

@property (nonatomic, strong) UILabel *homeValueLabel;
@property (nonatomic, strong) UITextField *pidTextField;
@property (nonatomic, strong) UILabel *pidHintLabel;

@property (nonatomic, strong) UIButton *activateButton;
@property (nonatomic, strong) UIActivityIndicatorView *loadingIndicator;

@end

@implementation MineBTEntryActivationViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"蓝牙耳机激活（入门版）";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.connectedDevices = @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"刷新"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(refreshAll)];
    [self setupUI];

    UITapGestureRecognizer *dismissTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    dismissTap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:dismissTap];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleAppWillEnterForeground)
                                                 name:UIApplicationWillEnterForegroundNotification
                                               object:nil];

    [self resolveHomeId];
    [self fetchActivatablePID];
    [self scanConnectedBluetoothDevices];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [AINativeTheme applyNavigationBarAppearance:self.navigationController.navigationBar];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self scanConnectedBluetoothDevices];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)handleAppWillEnterForeground {
    [self scanConnectedBluetoothDevices];
}

- (void)dismissKeyboard {
    [self.view endEditing:YES];
}

#pragma mark - UI

- (void)setupUI {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scrollView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = AINativeSpacingLG;
    [self.scrollView addSubview:stack];

    // 1. Connected BT Earphone Card
    UIView *deviceCard = [[UIView alloc] init];
    [AINativeTheme styleCardView:deviceCard cornerRadius:AINativeRadiusLG elevated:NO];
    [stack addArrangedSubview:deviceCard];

    UIView *iconBadge = [[UIView alloc] init];
    iconBadge.translatesAutoresizingMaskIntoConstraints = NO;
    iconBadge.backgroundColor = [AINativeTheme primaryTintColor];
    iconBadge.layer.cornerRadius = 32;
    [deviceCard addSubview:iconBadge];

    UIImageSymbolConfiguration *heroCfg = [UIImageSymbolConfiguration configurationWithPointSize:28 weight:UIFontWeightMedium];
    self.heroIconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"airpodspro" withConfiguration:heroCfg]];
    self.heroIconView.translatesAutoresizingMaskIntoConstraints = NO;
    self.heroIconView.tintColor = [AINativeTheme primaryColor];
    self.heroIconView.contentMode = UIViewContentModeScaleAspectFit;
    [iconBadge addSubview:self.heroIconView];

    self.heroTitleLabel = [[UILabel alloc] init];
    self.heroTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.heroTitleLabel.font = [AINativeTheme sectionTitleFont];
    self.heroTitleLabel.textColor = [AINativeTheme textPrimaryColor];
    self.heroTitleLabel.textAlignment = NSTextAlignmentCenter;
    self.heroTitleLabel.numberOfLines = 0;
    [deviceCard addSubview:self.heroTitleLabel];

    self.heroSubtitleLabel = [[UILabel alloc] init];
    self.heroSubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.heroSubtitleLabel.font = [AINativeTheme calloutFont];
    self.heroSubtitleLabel.textColor = [AINativeTheme textSecondaryColor];
    self.heroSubtitleLabel.textAlignment = NSTextAlignmentCenter;
    self.heroSubtitleLabel.numberOfLines = 0;
    [deviceCard addSubview:self.heroSubtitleLabel];

    self.devicePickerRow = [[UIControl alloc] init];
    self.devicePickerRow.translatesAutoresizingMaskIntoConstraints = NO;
    self.devicePickerRow.backgroundColor = [AINativeTheme subtleSurfaceColor];
    self.devicePickerRow.layer.cornerRadius = AINativeRadiusMD;
    [self.devicePickerRow addTarget:self action:@selector(openBTDevicePicker) forControlEvents:UIControlEventTouchUpInside];
    [deviceCard addSubview:self.devicePickerRow];

    self.deviceNameLabel = [[UILabel alloc] init];
    self.deviceNameLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.deviceNameLabel.font = [AINativeTheme cardTitleFont];
    self.deviceNameLabel.textColor = [AINativeTheme textPrimaryColor];
    self.deviceNameLabel.userInteractionEnabled = NO;
    [self.devicePickerRow addSubview:self.deviceNameLabel];

    self.deviceMacLabel = [[UILabel alloc] init];
    self.deviceMacLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.deviceMacLabel.font = [AINativeTheme captionFont];
    self.deviceMacLabel.textColor = [AINativeTheme textSecondaryColor];
    self.deviceMacLabel.userInteractionEnabled = NO;
    [self.devicePickerRow addSubview:self.deviceMacLabel];

    self.deviceChevronView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.up.chevron.down"]];
    self.deviceChevronView.translatesAutoresizingMaskIntoConstraints = NO;
    self.deviceChevronView.tintColor = [AINativeTheme arrowColor];
    self.deviceChevronView.contentMode = UIViewContentModeScaleAspectFit;
    self.deviceChevronView.userInteractionEnabled = NO;
    [self.devicePickerRow addSubview:self.deviceChevronView];

    self.rescanButton = [AINativeTheme pillButtonWithTitle:@"重新检测已连接蓝牙"
                                                  iconName:@"arrow.clockwise"
                                                     style:AINativeButtonStyleTint
                                                    height:38];
    self.rescanButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.rescanButton addTarget:self action:@selector(scanConnectedBluetoothDevices) forControlEvents:UIControlEventTouchUpInside];
    [deviceCard addSubview:self.rescanButton];

    [NSLayoutConstraint activateConstraints:@[
        [iconBadge.topAnchor constraintEqualToAnchor:deviceCard.topAnchor constant:24],
        [iconBadge.centerXAnchor constraintEqualToAnchor:deviceCard.centerXAnchor],
        [iconBadge.widthAnchor constraintEqualToConstant:64],
        [iconBadge.heightAnchor constraintEqualToConstant:64],

        [self.heroIconView.centerXAnchor constraintEqualToAnchor:iconBadge.centerXAnchor],
        [self.heroIconView.centerYAnchor constraintEqualToAnchor:iconBadge.centerYAnchor],
        [self.heroIconView.widthAnchor constraintEqualToConstant:34],
        [self.heroIconView.heightAnchor constraintEqualToConstant:34],

        [self.heroTitleLabel.topAnchor constraintEqualToAnchor:iconBadge.bottomAnchor constant:14],
        [self.heroTitleLabel.leadingAnchor constraintEqualToAnchor:deviceCard.leadingAnchor constant:20],
        [self.heroTitleLabel.trailingAnchor constraintEqualToAnchor:deviceCard.trailingAnchor constant:-20],

        [self.heroSubtitleLabel.topAnchor constraintEqualToAnchor:self.heroTitleLabel.bottomAnchor constant:6],
        [self.heroSubtitleLabel.leadingAnchor constraintEqualToAnchor:deviceCard.leadingAnchor constant:20],
        [self.heroSubtitleLabel.trailingAnchor constraintEqualToAnchor:deviceCard.trailingAnchor constant:-20],

        [self.devicePickerRow.topAnchor constraintEqualToAnchor:self.heroSubtitleLabel.bottomAnchor constant:16],
        [self.devicePickerRow.leadingAnchor constraintEqualToAnchor:deviceCard.leadingAnchor constant:16],
        [self.devicePickerRow.trailingAnchor constraintEqualToAnchor:deviceCard.trailingAnchor constant:-16],
        [self.devicePickerRow.heightAnchor constraintGreaterThanOrEqualToConstant:60],

        [self.deviceNameLabel.topAnchor constraintEqualToAnchor:self.devicePickerRow.topAnchor constant:10],
        [self.deviceNameLabel.leadingAnchor constraintEqualToAnchor:self.devicePickerRow.leadingAnchor constant:14],
        [self.deviceNameLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.deviceChevronView.leadingAnchor constant:-8],

        [self.deviceMacLabel.topAnchor constraintEqualToAnchor:self.deviceNameLabel.bottomAnchor constant:3],
        [self.deviceMacLabel.leadingAnchor constraintEqualToAnchor:self.deviceNameLabel.leadingAnchor],
        [self.deviceMacLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.deviceChevronView.leadingAnchor constant:-8],
        [self.deviceMacLabel.bottomAnchor constraintEqualToAnchor:self.devicePickerRow.bottomAnchor constant:-10],

        [self.deviceChevronView.trailingAnchor constraintEqualToAnchor:self.devicePickerRow.trailingAnchor constant:-14],
        [self.deviceChevronView.centerYAnchor constraintEqualToAnchor:self.devicePickerRow.centerYAnchor],
        [self.deviceChevronView.widthAnchor constraintEqualToConstant:14],
        [self.deviceChevronView.heightAnchor constraintEqualToConstant:18],

        [self.rescanButton.topAnchor constraintEqualToAnchor:self.devicePickerRow.bottomAnchor constant:12],
        [self.rescanButton.centerXAnchor constraintEqualToAnchor:deviceCard.centerXAnchor],
        [self.rescanButton.heightAnchor constraintEqualToConstant:38],
        [self.rescanButton.bottomAnchor constraintEqualToAnchor:deviceCard.bottomAnchor constant:-20],
    ]];

    // 2. Activation Params Card (Home ID + Product PID)
    UIView *configCard = [[UIView alloc] init];
    [AINativeTheme styleCardView:configCard cornerRadius:AINativeRadiusLG elevated:NO];
    [stack addArrangedSubview:configCard];

    UILabel *configSectionTitle = [[UILabel alloc] init];
    configSectionTitle.translatesAutoresizingMaskIntoConstraints = NO;
    configSectionTitle.text = @"激活参数";
    configSectionTitle.font = [AINativeTheme cardTitleFont];
    configSectionTitle.textColor = [AINativeTheme textPrimaryColor];
    [configCard addSubview:configSectionTitle];

    UILabel *homeKeyLabel = [[UILabel alloc] init];
    homeKeyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    homeKeyLabel.text = @"绑定家庭";
    homeKeyLabel.font = [AINativeTheme bodyFont];
    homeKeyLabel.textColor = [AINativeTheme textSecondaryColor];
    [configCard addSubview:homeKeyLabel];

    self.homeValueLabel = [[UILabel alloc] init];
    self.homeValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.homeValueLabel.text = @"正在获取…";
    self.homeValueLabel.font = [AINativeTheme bodyMediumFont];
    self.homeValueLabel.textColor = [AINativeTheme textPrimaryColor];
    self.homeValueLabel.textAlignment = NSTextAlignmentRight;
    [configCard addSubview:self.homeValueLabel];

    UIView *sep = [[UIView alloc] init];
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    sep.backgroundColor = [AINativeTheme hairlineColor];
    [configCard addSubview:sep];

    UILabel *pidTitleLabel = [[UILabel alloc] init];
    pidTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    pidTitleLabel.text = @"产品 PID（productKey）";
    pidTitleLabel.font = [AINativeTheme bodyMediumFont];
    pidTitleLabel.textColor = [AINativeTheme textPrimaryColor];
    [configCard addSubview:pidTitleLabel];

    self.pidTextField = [[UITextField alloc] init];
    self.pidTextField.translatesAutoresizingMaskIntoConstraints = NO;
    self.pidTextField.text = kMineBTEntryDefaultPID;
    self.pidTextField.placeholder = [NSString stringWithFormat:@"请输入入门版产品 PID（默认 %@）", kMineBTEntryDefaultPID];
    self.pidTextField.font = [AINativeTheme bodyFont];
    self.pidTextField.textColor = [AINativeTheme textPrimaryColor];
    self.pidTextField.backgroundColor = [AINativeTheme subtleSurfaceColor];
    self.pidTextField.layer.cornerRadius = AINativeRadiusSM;
    self.pidTextField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.pidTextField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.pidTextField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.pidTextField.returnKeyType = UIReturnKeyDone;
    self.pidTextField.delegate = self;
    self.pidTextField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    self.pidTextField.leftViewMode = UITextFieldViewModeAlways;
    [self.pidTextField addTarget:self action:@selector(pidTextDidChange) forControlEvents:UIControlEventEditingChanged];
    [configCard addSubview:self.pidTextField];

    self.pidHintLabel = [[UILabel alloc] init];
    self.pidHintLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.pidHintLabel.text = @"正在请求云端可激活 PID…";
    self.pidHintLabel.font = [AINativeTheme captionFont];
    self.pidHintLabel.textColor = [AINativeTheme textTertiaryColor];
    self.pidHintLabel.numberOfLines = 0;
    [configCard addSubview:self.pidHintLabel];

    [NSLayoutConstraint activateConstraints:@[
        [configSectionTitle.topAnchor constraintEqualToAnchor:configCard.topAnchor constant:16],
        [configSectionTitle.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],
        [configSectionTitle.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],

        [homeKeyLabel.topAnchor constraintEqualToAnchor:configSectionTitle.bottomAnchor constant:14],
        [homeKeyLabel.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],

        [self.homeValueLabel.centerYAnchor constraintEqualToAnchor:homeKeyLabel.centerYAnchor],
        [self.homeValueLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:homeKeyLabel.trailingAnchor constant:12],
        [self.homeValueLabel.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],

        [sep.topAnchor constraintEqualToAnchor:homeKeyLabel.bottomAnchor constant:14],
        [sep.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],
        [sep.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],
        [sep.heightAnchor constraintEqualToConstant:0.5],

        [pidTitleLabel.topAnchor constraintEqualToAnchor:sep.bottomAnchor constant:14],
        [pidTitleLabel.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],
        [pidTitleLabel.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],

        [self.pidTextField.topAnchor constraintEqualToAnchor:pidTitleLabel.bottomAnchor constant:8],
        [self.pidTextField.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],
        [self.pidTextField.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],
        [self.pidTextField.heightAnchor constraintEqualToConstant:44],

        [self.pidHintLabel.topAnchor constraintEqualToAnchor:self.pidTextField.bottomAnchor constant:8],
        [self.pidHintLabel.leadingAnchor constraintEqualToAnchor:configCard.leadingAnchor constant:16],
        [self.pidHintLabel.trailingAnchor constraintEqualToAnchor:configCard.trailingAnchor constant:-16],
        [self.pidHintLabel.bottomAnchor constraintEqualToAnchor:configCard.bottomAnchor constant:-16],
    ]];

    // 3. Activate CTA Button
    self.activateButton = [AINativeTheme pillButtonWithTitle:@"激活为入门版 AI 耳机"
                                                    iconName:@"checkmark.seal.fill"
                                                       style:AINativeButtonStylePrimary
                                                      height:50];
    self.activateButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.activateButton addTarget:self action:@selector(activateTapped) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.activateButton];

    self.loadingIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.loadingIndicator.translatesAutoresizingMaskIntoConstraints = NO;
    self.loadingIndicator.color = UIColor.whiteColor;
    self.loadingIndicator.hidesWhenStopped = YES;
    [self.activateButton addSubview:self.loadingIndicator];

    UILabel *footnote = [[UILabel alloc] init];
    footnote.text = @"说明：该流程通过 ThingSmartBTService 将手机当前已连接的普通蓝牙耳机激活为入门版（entry_version）AI 耳机，激活后即可在设备列表与对话翻译中使用。";
    footnote.font = [AINativeTheme captionFont];
    footnote.textColor = [AINativeTheme textTertiaryColor];
    footnote.numberOfLines = 0;
    [stack addArrangedSubview:footnote];

    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [stack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:16],
        [stack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-28],

        [self.activateButton.heightAnchor constraintEqualToConstant:50],
        [self.loadingIndicator.trailingAnchor constraintEqualToAnchor:self.activateButton.trailingAnchor constant:-18],
        [self.loadingIndicator.centerYAnchor constraintEqualToAnchor:self.activateButton.centerYAnchor],
    ]];
}

#pragma mark - Data

- (void)refreshAll {
    [self resolveHomeId];
    [self scanConnectedBluetoothDevices];
    if (!self.userEditedPID) {
        [self fetchActivatablePID];
    }
}

- (void)resolveHomeId {
    __weak typeof(self) weakSelf = self;
    [[DeviceService sharedInstance] resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.homeId = homeId;
            if (homeId > 0) {
                self.homeValueLabel.text = [NSString stringWithFormat:@"Home #%lld", homeId];
                self.homeValueLabel.textColor = [AINativeTheme textPrimaryColor];
            } else {
                self.homeValueLabel.text = error.localizedDescription ?: @"未选择家庭";
                self.homeValueLabel.textColor = [AINativeTheme dangerColor];
            }
            [self updateUIState];
        });
    }];
}

- (void)fetchActivatablePID {
    self.pidHintLabel.text = @"正在请求云端可激活 PID…";
    __weak typeof(self) weakSelf = self;
    ThingSmartRequest *request = [ThingSmartRequest new];
    [request requestWithApiName:@"m.thing.product.activatable.get"
                       postData:@{}
                        version:@"1.0"
                        success:^(id result) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            NSString *cloudPID = nil;
            if ([result isKindOfClass:[NSString class]]) {
                cloudPID = [(NSString *)result stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            } else if ([result isKindOfClass:[NSDictionary class]]) {
                NSDictionary *dict = (NSDictionary *)result;
                id raw = dict[@"id"] ?: dict[@"productKey"] ?: dict[@"pid"];
                if ([raw isKindOfClass:[NSString class]]) {
                    cloudPID = [(NSString *)raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                }
            }
            if (cloudPID.length > 0) {
                if (!self.userEditedPID) {
                    self.pidTextField.text = cloudPID;
                }
                self.pidHintLabel.text = [NSString stringWithFormat:@"已自动获取云端可激活 PID：%@（支持手动修改）", cloudPID];
            } else {
                if (!self.userEditedPID || [self.pidTextField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length == 0) {
                    self.pidTextField.text = kMineBTEntryDefaultPID;
                }
                self.pidHintLabel.text = [NSString stringWithFormat:@"云端未返回可激活 PID，已默认填充 %@（支持手动修改）", kMineBTEntryDefaultPID];
            }
            [self updateUIState];
        });
    } failure:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            if (!self.userEditedPID || [self.pidTextField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length == 0) {
                self.pidTextField.text = kMineBTEntryDefaultPID;
            }
            self.pidHintLabel.text = [NSString stringWithFormat:@"未获取到云端 PID（%@），已默认填充 %@（支持手动修改）",
                                      error.localizedDescription ?: @"请求失败", kMineBTEntryDefaultPID];
            [self updateUIState];
        });
    }];
}

- (void)scanConnectedBluetoothDevices {
    NSArray<ThingSmartBTModel *> *list = [[ThingSmartBTService shareInstance] getConnectedBluetoothDevices] ?: @[];
    self.connectedDevices = list;

    ThingSmartBTModel *matched = nil;
    if (self.selectedDevice) {
        for (ThingSmartBTModel *item in list) {
            if ((self.selectedDevice.mac.length > 0 && [item.mac isEqualToString:self.selectedDevice.mac]) ||
                (self.selectedDevice.name.length > 0 && [item.name isEqualToString:self.selectedDevice.name])) {
                matched = item;
                break;
            }
        }
    }
    self.selectedDevice = matched ?: list.firstObject;
    [self updateUIState];
}

- (void)updateUIState {
    BOOL btDenied = NO;
    if (@available(iOS 13.1, *)) {
        btDenied = (CBCentralManager.authorization == CBManagerAuthorizationDenied);
    }

    if (self.selectedDevice) {
        self.heroIconView.tintColor = [AINativeTheme primaryColor];
        self.heroTitleLabel.text = self.connectedDevices.count > 1
            ? [NSString stringWithFormat:@"已检测到 %lu 台已连接蓝牙设备", (unsigned long)self.connectedDevices.count]
            : @"已检测到已连接的蓝牙耳机";
        self.heroSubtitleLabel.text = @"确认下方设备与产品 PID 后，点击激活即可绑定为入门版 AI 耳机";
        self.devicePickerRow.hidden = NO;
        self.deviceNameLabel.text = self.selectedDevice.name.length > 0 ? self.selectedDevice.name : @"未命名蓝牙设备";
        NSMutableArray<NSString *> *metaParts = [NSMutableArray array];
        if (self.selectedDevice.mac.length > 0) {
            [metaParts addObject:[NSString stringWithFormat:@"MAC: %@", self.selectedDevice.mac]];
        }
        if (self.selectedDevice.type.length > 0) {
            [metaParts addObject:[NSString stringWithFormat:@"类型: %@", self.selectedDevice.type]];
        }
        self.deviceMacLabel.text = metaParts.count > 0 ? [metaParts componentsJoinedByString:@" · "] : @"系统已连接经典蓝牙设备";
        self.deviceChevronView.hidden = (self.connectedDevices.count <= 1);
    } else {
        self.heroIconView.tintColor = [AINativeTheme textTertiaryColor];
        self.heroTitleLabel.text = btDenied ? @"未开启蓝牙权限" : @"未检测到已连接的蓝牙耳机";
        self.heroSubtitleLabel.text = btDenied
            ? @"请先在 iOS 系统「设置」中为本应用开启蓝牙权限，并连接您的蓝牙耳机"
            : @"请先前往 iOS 系统「设置 → 蓝牙」连接普通蓝牙耳机，返回本页后点击重新检测";
        self.devicePickerRow.hidden = YES;
    }

    NSString *pid = [self.pidTextField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    BOOL canActivate = (!self.activating && self.selectedDevice != nil && self.homeId > 0 && pid.length > 0);
    self.activateButton.enabled = canActivate;
    self.activateButton.alpha = canActivate ? 1.0 : 0.45;
    if (self.activating) {
        [self.loadingIndicator startAnimating];
        [self.activateButton setTitle:@"正在激活…" forState:UIControlStateNormal];
    } else {
        [self.loadingIndicator stopAnimating];
        [self.activateButton setTitle:@"激活为入门版 AI 耳机" forState:UIControlStateNormal];
    }
}

#pragma mark - Actions

- (void)pidTextDidChange {
    self.userEditedPID = YES;
    [self updateUIState];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (void)openBTDevicePicker {
    [self dismissKeyboard];
    if (self.connectedDevices.count <= 1) { return; }
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray arrayWithCapacity:self.connectedDevices.count];
    __weak typeof(self) weakSelf = self;
    for (ThingSmartBTModel *bt in self.connectedDevices) {
        BOOL selected = (self.selectedDevice == bt) ||
            (self.selectedDevice.mac.length > 0 && [self.selectedDevice.mac isEqualToString:bt.mac]);
        NSString *sub = bt.mac.length > 0 ? [NSString stringWithFormat:@"MAC: %@", bt.mac] : bt.type;
        AINativeSelectionItem *item = [AINativeSelectionItem itemWithTitle:(bt.name.length > 0 ? bt.name : @"未命名蓝牙设备")
                                                                  subtitle:sub
                                                                  iconName:@"airpodspro"
                                                                  selected:selected
                                                                   handler:^{
            weakSelf.selectedDevice = bt;
            [weakSelf updateUIState];
        }];
        item.iconColor = [AINativeTheme primaryColor];
        [items addObject:item];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self
                                                     title:@"选择已连接的蓝牙设备"
                                                  subtitle:@"请选择要激活为入门版 AI 耳机的蓝牙设备"
                                                     items:items];
}

- (void)activateTapped {
    [self dismissKeyboard];
    if (self.activating) { return; }
    if (!self.selectedDevice) {
        [self showAlert:@"无法激活" message:@"请先在系统蓝牙中连接耳机后再刷新重试。"];
        return;
    }
    if (self.homeId <= 0) {
        [self showAlert:@"请先选择家庭" message:@"当前未获取到有效家庭 ID，请先在「我的 → 家庭管理」中创建或选择家庭。"];
        return;
    }
    NSString *pid = [self.pidTextField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (pid.length == 0) {
        pid = kMineBTEntryDefaultPID;
        self.pidTextField.text = pid;
    }

    ThingSmartBTModel *btModel = self.selectedDevice;
    ThingSmartBTActiveWithoutUUIDParam *params = [[ThingSmartBTActiveWithoutUUIDParam alloc] init];
    params.productKey = pid;
    params.btName = btModel.name ?: @"";
    params.homeId = self.homeId;
    params.mac = btModel.mac ?: @"";

    self.activating = YES;
    [self updateUIState];

    __weak typeof(self) weakSelf = self;
    [[ThingSmartBTService shareInstance] activeBTDeviceWithoutUUIDParams:params
                                                                 success:^(ThingSmartDeviceModel * _Nonnull deviceModel) {
        NSLog(@"[BTEntryActivation] Activated device devId=%@ name=%@ pid=%@", deviceModel.devId, deviceModel.name, pid);
        if (btModel.name.length > 0 && deviceModel.devId.length > 0) {
            [[ThingSmartBTService shareInstance] updateBTName:btModel.name
                                                        devId:deviceModel.devId
                                                      success:^{
                NSLog(@"[BTEntryActivation] updateBTName success for %@", deviceModel.devId);
            } failure:^(NSError *error) {
                NSLog(@"[BTEntryActivation] updateBTName failed (non-fatal): %@", error);
            }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.activating = NO;
            [self updateUIState];
            NSString *msg = [NSString stringWithFormat:@"设备名称：%@\ndevId：%@\nPID：%@",
                             btModel.name.length > 0 ? btModel.name : (deviceModel.name ?: @"-"),
                             deviceModel.devId ?: @"-",
                             pid];
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"激活成功"
                                                                           message:msg
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"查看设备列表" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                (void)action;
                DeviceManagementViewController *vc = [[DeviceManagementViewController alloc] init];
                vc.hidesBottomBarWhenPushed = YES;
                [self.navigationController pushViewController:vc animated:YES];
            }]];
            [alert addAction:[UIAlertAction actionWithTitle:@"完成" style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
                (void)action;
                [self.navigationController popViewControllerAnimated:YES];
            }]];
            [self presentViewController:alert animated:YES completion:nil];
        });
    } failure:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) { return; }
            self.activating = NO;
            [self updateUIState];
            NSString *msg = error.localizedDescription.length > 0
                ? [NSString stringWithFormat:@"%@（code: %ld）", error.localizedDescription, (long)error.code]
                : [NSString stringWithFormat:@"激活失败（code: %ld）", (long)error.code];
            [self showAlert:@"激活失败" message:msg];
        });
    }];
}

- (void)showAlert:(NSString *)title message:(nullable NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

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

- (void)openBTEntryActivation {
    if (![ThingSmartUser sharedInstance].isLogin) {
        [self showAlert:@"提示" message:@"请先登录后再激活蓝牙耳机"];
        return;
    }
    MineBTEntryActivationViewController *vc = [[MineBTEntryActivationViewController alloc] init];
    vc.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:vc animated:YES];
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
        case 0: return 4; // 设备列表 / 家庭管理 / 添加设备 / 蓝牙耳机激活（入门版）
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
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"添加设备 / 配网";
            iconName = @"plus.circle";
        } else {
            cell.textLabel.text = @"蓝牙耳机激活（入门版）";
            cell.detailTextLabel.text = @"普通蓝牙耳机";
            iconName = @"airpodspro";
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
        } else if (indexPath.row == 2) {
            [self openAddDeviceSheet:cell];
        } else {
            [self openBTEntryActivation];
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

//
//  AITranslateCallViewController.m
//  AIVoiceDemo
//

#import "AITranslateCallViewController.h"
#import "AINativeSelectionPopup.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "AITranslateComponents.h"
#import "NativeAudioService.h"
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

@interface AITCallLine : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic, assign) int channel;
@property (nonatomic, copy) NSString *originText;
@property (nonatomic, copy) NSString *translatedText;
@end

@implementation AITCallLine
@end

@interface AITranslateCallViewController () <UITableViewDataSource, ThingAudioRecordManagerDelegate>

@property (nonatomic, copy) NSArray<AITranslateLanguageOption *> *languages;
@property (nonatomic, copy) NSArray<ThingSmartDeviceModel *> *devices;
@property (nonatomic, strong, nullable) ThingSmartDeviceModel *selectedDevice;
@property (nonatomic, strong, nullable) AITranslateCapabilityCheckResult *capResult;

@property (nonatomic, copy) NSString *friendLang;
@property (nonatomic, copy) NSString *myLang;
@property (nonatomic, assign) ThingAudioRecordState recordState;
@property (nonatomic, copy, nullable) NSString *activeDeviceId;
@property (nonatomic, strong, nullable) NSTimer *timer;
@property (nonatomic, assign) long elapsedMs;

@property (nonatomic, strong) NSMutableArray<AITCallLine *> *lines;
@property (nonatomic, strong) NSMutableDictionary<NSString *, AITCallLine *> *lineByKey;

// UI
@property (nonatomic, strong) UILabel *deviceNameLabel;
@property (nonatomic, strong) UILabel *bleStatusLabel;
@property (nonatomic, strong) UILabel *btAudioStatusLabel;
@property (nonatomic, strong) UILabel *permStatusLabel;
@property (nonatomic, strong) UILabel *summaryStatusLabel;
@property (nonatomic, strong) AITranslateLangBarView *langBar;
@property (nonatomic, strong) AITranslatePulseIndicator *pulseIndicator;
@property (nonatomic, strong) UILabel *timerLabel;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIButton *actionButton;

@end

@implementation AITranslateCallViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"通话翻译";
    self.view.backgroundColor = [AITranslateStyle backgroundColor];

    AITranslateService *svc = [AITranslateService sharedInstance];
    self.friendLang = svc.callFriendLang;
    self.myLang = svc.callMyLang;
    self.languages = [svc fallbackLanguages];
    self.selectedDevice = self.preferredDevice;
    self.recordState = ThingAudioRecordStateUnknown;
    self.lines = [NSMutableArray array];
    self.lineByKey = [NSMutableDictionary dictionary];

    [self setupUI];
    [self loadDevicesAndCheck];

    __weak typeof(self) weakSelf = self;
    [svc fetchTranslationLanguagesWithCompletion:^(NSArray<AITranslateLanguageOption *> *languages) {
        weakSelf.languages = languages;
    }];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController || self.isBeingDismissed || self.navigationController.isBeingDismissed) {
        [self stopCallTranslation];
    }
}

- (void)dealloc {
    [self.timer invalidate];
    if (self.activeDeviceId.length > 0) {
        [[NativeAudioService sharedInstance] removeRecordListener:self deviceId:self.activeDeviceId];
    }
}

#pragma mark - UI

- (void)setupUI {
    // Capability & BT Status Card
    UIView *capCard = [[UIView alloc] init];
    [AITranslateStyle applyCardStyle:capCard cornerRadius:18];
    capCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:capCard];

    self.deviceNameLabel = [[UILabel alloc] init];
    self.deviceNameLabel.text = self.selectedDevice.name.length > 0 ? self.selectedDevice.name : @"未选择耳机";
    self.deviceNameLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.deviceNameLabel.textColor = [AITranslateStyle textPrimaryColor];

    UIButton *switchDevBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [switchDevBtn setTitle:@"切换设备" forState:UIControlStateNormal];
    switchDevBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    [switchDevBtn setTitleColor:[AITranslateStyle primaryColor] forState:UIControlStateNormal];
    switchDevBtn.backgroundColor = [AITranslateStyle primarySoftBgColor];
    switchDevBtn.layer.cornerRadius = 13;
    switchDevBtn.contentEdgeInsets = UIEdgeInsetsMake(4, 10, 4, 10);
    [switchDevBtn addTarget:self action:@selector(switchDeviceTapped) forControlEvents:UIControlEventTouchUpInside];

    UIButton *recheckBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    [recheckBtn setImage:[UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:symCfg] forState:UIControlStateNormal];
    recheckBtn.tintColor = [AITranslateStyle textSecondaryColor];
    [recheckBtn addTarget:self action:@selector(refreshCapabilities) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *devHeader = [[UIStackView alloc] initWithArrangedSubviews:@[self.deviceNameLabel, [UIView new], switchDevBtn, recheckBtn]];
    devHeader.axis = UILayoutConstraintAxisHorizontal;
    devHeader.alignment = UIStackViewAlignmentCenter;
    devHeader.spacing = 8;

    self.bleStatusLabel = [self badgeStatusLabel:@"BLE 检测中"];
    self.btAudioStatusLabel = [self badgeStatusLabel:@"蓝牙音频 检测中"];
    self.permStatusLabel = [self badgeStatusLabel:@"权限 检测中"];
    UIStackView *badgesRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.bleStatusLabel, self.btAudioStatusLabel, self.permStatusLabel]];
    badgesRow.axis = UILayoutConstraintAxisHorizontal;
    badgesRow.spacing = 8;
    badgesRow.distribution = UIStackViewDistributionFillEqually;

    self.summaryStatusLabel = [[UILabel alloc] init];
    self.summaryStatusLabel.text = @"正在执行通话翻译环境自检…";
    self.summaryStatusLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    self.summaryStatusLabel.textColor = [AITranslateStyle textSecondaryColor];
    self.summaryStatusLabel.numberOfLines = 0;

    UIStackView *capStack = [[UIStackView alloc] initWithArrangedSubviews:@[devHeader, badgesRow, self.summaryStatusLabel]];
    capStack.axis = UILayoutConstraintAxisVertical;
    capStack.spacing = 10;
    capStack.translatesAutoresizingMaskIntoConstraints = NO;
    [capCard addSubview:capStack];

    // Language bar
    self.langBar = [[AITranslateLangBarView alloc] init];
    self.langBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.langBar updateSourceCode:self.friendLang targetCode:self.myLang];
    __weak typeof(self) weakSelf = self;
    self.langBar.onTapSource = ^{ [weakSelf pickLanguageIsTarget:NO]; };
    self.langBar.onTapTarget = ^{ [weakSelf pickLanguageIsTarget:YES]; };
    self.langBar.onSwap = ^(NSString *newSrc, NSString *newDst) {
        weakSelf.friendLang = newSrc;
        weakSelf.myLang = newDst;
        [AITranslateService sharedInstance].callFriendLang = newSrc;
        [AITranslateService sharedInstance].callMyLang = newDst;
    };
    [self.view addSubview:self.langBar];

    // Transcript table
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.text = @"通话翻译需要连接支持通话传译的蓝牙耳机\n通话中点击「开始通话翻译」即可实时显示双语字幕";
    self.emptyLabel.font = [UIFont systemFontOfSize:14];
    self.emptyLabel.textColor = [AITranslateStyle textTertiaryColor];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 0;
    self.emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.emptyLabel];

    // Bottom dock
    UIView *dock = [[UIView alloc] init];
    dock.backgroundColor = [AITranslateStyle cardColor];
    dock.layer.cornerRadius = 24;
    dock.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    dock.layer.shadowColor = UIColor.blackColor.CGColor;
    dock.layer.shadowOpacity = 0.08;
    dock.layer.shadowRadius = 12;
    dock.layer.shadowOffset = CGSizeMake(0, -3);
    dock.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:dock];

    self.pulseIndicator = [[AITranslatePulseIndicator alloc] init];
    self.pulseIndicator.tintColorOverride = [AITranslateStyle purpleColor];
    self.timerLabel = [[UILabel alloc] init];
    self.timerLabel.text = @"00:00";
    self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightBold];
    self.timerLabel.textColor = [AITranslateStyle textPrimaryColor];

    self.actionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.actionButton setTitle:@"开始通话翻译" forState:UIControlStateNormal];
    [self.actionButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.actionButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    self.actionButton.backgroundColor = [AITranslateStyle purpleColor];
    self.actionButton.layer.cornerRadius = 24;
    [self.actionButton.heightAnchor constraintEqualToConstant:48].active = YES;
    [self.actionButton addTarget:self action:@selector(actionButtonTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *dockRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.pulseIndicator, self.timerLabel, self.actionButton]];
    dockRow.axis = UILayoutConstraintAxisHorizontal;
    dockRow.alignment = UIStackViewAlignmentCenter;
    dockRow.spacing = 12;
    dockRow.translatesAutoresizingMaskIntoConstraints = NO;
    [dock addSubview:dockRow];

    [NSLayoutConstraint activateConstraints:@[
        [capCard.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [capCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [capCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [capStack.topAnchor constraintEqualToAnchor:capCard.topAnchor constant:14],
        [capStack.leadingAnchor constraintEqualToAnchor:capCard.leadingAnchor constant:14],
        [capStack.trailingAnchor constraintEqualToAnchor:capCard.trailingAnchor constant:-14],
        [capStack.bottomAnchor constraintEqualToAnchor:capCard.bottomAnchor constant:-14],

        [self.langBar.topAnchor constraintEqualToAnchor:capCard.bottomAnchor constant:12],
        [self.langBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.langBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [dock.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [dock.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [dock.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [dockRow.topAnchor constraintEqualToAnchor:dock.topAnchor constant:14],
        [dockRow.leadingAnchor constraintEqualToAnchor:dock.leadingAnchor constant:20],
        [dockRow.trailingAnchor constraintEqualToAnchor:dock.trailingAnchor constant:-20],
        [dockRow.bottomAnchor constraintEqualToAnchor:dock.safeAreaLayoutGuide.bottomAnchor constant:-12],

        [self.tableView.topAnchor constraintEqualToAnchor:self.langBar.bottomAnchor constant:8],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:dock.topAnchor],

        [self.emptyLabel.centerXAnchor constraintEqualToAnchor:self.tableView.centerXAnchor],
        [self.emptyLabel.centerYAnchor constraintEqualToAnchor:self.tableView.centerYAnchor],
        [self.emptyLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:32],
        [self.emptyLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-32],
    ]];
}

- (UILabel *)badgeStatusLabel:(NSString *)text {
    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = text;
    lbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    lbl.textAlignment = NSTextAlignmentCenter;
    lbl.textColor = [AITranslateStyle textSecondaryColor];
    lbl.backgroundColor = [AITranslateStyle secondaryCardColor];
    lbl.layer.cornerRadius = 10;
    lbl.clipsToBounds = YES;
    [lbl.heightAnchor constraintEqualToConstant:26].active = YES;
    return lbl;
}

- (void)applyBadge:(UILabel *)label text:(NSString *)text ok:(BOOL)ok {
    label.text = text;
    UIColor *color = ok ? [AITranslateStyle successColor] : [AITranslateStyle warningColor];
    label.textColor = color;
    label.backgroundColor = [color colorWithAlphaComponent:0.12];
}

#pragma mark - Capabilities & Device

- (void)loadDevicesAndCheck {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchDevicesWithCompletion:^(NSArray<ThingSmartDeviceModel *> *devices) {
        weakSelf.devices = devices;
        if (!weakSelf.selectedDevice) {
            for (ThingSmartDeviceModel *d in devices) {
                if (d.isOnline) {
                    weakSelf.selectedDevice = d;
                    break;
                }
            }
            if (!weakSelf.selectedDevice && devices.count > 0) {
                weakSelf.selectedDevice = devices.firstObject;
            }
        }
        [weakSelf refreshCapabilities];
    }];
}

- (void)refreshCapabilities {
    self.deviceNameLabel.text = self.selectedDevice.name.length > 0 ? self.selectedDevice.name : @"未选择耳机";
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] checkCallTranslationCapabilityForDevice:self.selectedDevice completion:^(AITranslateCapabilityCheckResult *result) {
        weakSelf.capResult = result;
        [weakSelf applyBadge:weakSelf.bleStatusLabel text:result.deviceOnline ? @"BLE 在线" : @"BLE 离线" ok:result.deviceOnline];
        [weakSelf applyBadge:weakSelf.btAudioStatusLabel text:result.earphoneBTConnected ? @"BT 已连接" : @"BT 未连接" ok:result.earphoneBTConnected];
        BOOL permOK = result.micGranted && result.btPermissionGranted && result.aiAgreementAccepted;
        [weakSelf applyBadge:weakSelf.permStatusLabel text:permOK ? @"授权就绪" : @"待授权" ok:permOK];
        weakSelf.summaryStatusLabel.text = result.summaryMessage ?: @"";
        weakSelf.summaryStatusLabel.textColor = (result.deviceOnline && result.earphoneBTConnected && permOK)
            ? [AITranslateStyle successColor]
            : [AITranslateStyle warningColor];
    }];
}

- (void)switchDeviceTapped {
    __weak typeof(self) weakSelf = self;
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    for (ThingSmartDeviceModel *d in self.devices) {
        [items addObject:[AINativeSelectionItem itemWithTitle:(d.name.length > 0 ? d.name : @"未命名设备")
                                                    subtitle:(d.isOnline ? @"在线" : @"离线")
                                                    iconName:@"headphones"
                                                    selected:[d.devId isEqualToString:self.selectedDevice.devId]
                                                     handler:^{
            weakSelf.selectedDevice = d;
            [weakSelf refreshCapabilities];
        }]];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self title:@"选择通话翻译耳机" subtitle:nil items:items];
}

- (void)pickLanguageIsTarget:(BOOL)isTarget {
    __weak typeof(self) weakSelf = self;
    [AITranslateLanguagePickerViewController presentFrom:self
                                                   title:isTarget ? @"选择我的语言" : @"选择对方语言"
                                               languages:self.languages
                                            selectedCode:isTarget ? self.myLang : self.friendLang
                                              completion:^(AITranslateLanguageOption *selected) {
        if (isTarget) {
            weakSelf.myLang = selected.code;
            [AITranslateService sharedInstance].callMyLang = selected.code;
        } else {
            weakSelf.friendLang = selected.code;
            [AITranslateService sharedInstance].callFriendLang = selected.code;
        }
        [weakSelf.langBar updateSourceCode:weakSelf.friendLang targetCode:weakSelf.myLang];
    }];
}

#pragma mark - Start / Stop

- (void)actionButtonTapped {
    [AITranslateStyle triggerMediumHaptic];
    if (self.recordState == ThingAudioRecordStateOngoing) {
        [self stopCallTranslation];
        return;
    }
    if (!self.selectedDevice) {
        [AITranslateStyle showToastInView:self.view message:@"请先配对并选择支持通话翻译的耳机"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] requestMicrophonePermissionWithCompletion:^(BOOL granted) {
        if (!granted) {
            [AITranslateStyle showToastInView:weakSelf.view message:@"请在系统设置中允许麦克风权限"];
            return;
        }
        [weakSelf startCallTranslation];
    }];
}

- (void)startCallTranslation {
    NSString *devId = self.selectedDevice.devId;
    if (devId.length == 0) return;
    self.activeDeviceId = devId;
    [[NativeAudioService sharedInstance] addRecordListener:self deviceId:devId];

    ThingAudioRecordConfig *config = [[ThingAudioRecordConfig alloc] init];
    config.saveDataWhenError = YES;
    config.businessType = ThingAudioBusinessTypeTranslate;
    config.recordType = ThingAudioRecordTypeCallTranslate;
    config.transferType = ThingAudioRecordTransferTypeRealTime;
    config.audioSource = ThingEarPhonePro16KMono;
    config.needAsr = YES;
    config.needTranslate = YES;
    config.needTTS = YES;
    config.originalLanguage = self.friendLang;
    config.targetLanguage = self.myLang;
    config.audio3AConfig = [ThingAudio3AConfig optimalConfigForSupportTTS:YES];

    __weak typeof(self) weakSelf = self;
    [[NativeAudioService sharedInstance] startRecordingWithDeviceId:devId config:config success:^(ThingAudioRecordObject *task) {
        (void)task;
        weakSelf.recordState = ThingAudioRecordStateOngoing;
        weakSelf.elapsedMs = 0;
        weakSelf.timerLabel.text = @"00:00";
        [weakSelf.pulseIndicator startAnimating];
        [weakSelf.actionButton setTitle:@"结束通话翻译" forState:UIControlStateNormal];
        weakSelf.actionButton.backgroundColor = [AITranslateStyle dangerColor];
        [weakSelf.timer invalidate];
        weakSelf.timer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
            (void)timer;
            [weakSelf tickTimer];
        }];
    } failure:^(NSError *error) {
        NSString *msg = error.code == 10061 ? @"请先接通电话后再开启通话翻译" : (error.localizedDescription ?: @"启动通话翻译失败");
        [AITranslateStyle showToastInView:weakSelf.view message:msg];
    }];
}

- (void)stopCallTranslation {
    [self.timer invalidate];
    self.timer = nil;
    [self.pulseIndicator stopAnimating];
    if (self.activeDeviceId.length > 0) {
        [[NativeAudioService sharedInstance] stopRecordingWithDeviceId:self.activeDeviceId success:nil failure:nil];
    }
    self.recordState = ThingAudioRecordStateFinish;
    [self.actionButton setTitle:@"开始通话翻译" forState:UIControlStateNormal];
    self.actionButton.backgroundColor = [AITranslateStyle purpleColor];
}

- (void)tickTimer {
    self.elapsedMs += 1000;
    self.timerLabel.text = [AITranslateStyle formatDurationMilliseconds:self.elapsedMs];
}

#pragma mark - Listener

- (void)record:(NSString *)deviceId didFinishWithError:(NSError *)error {
    (void)deviceId;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self stopCallTranslation];
        if (error) {
            NSString *msg = error.code == 10022 ? @"通话已结束，翻译已自动停止" : (error.localizedDescription ?: @"通话翻译结束");
            [AITranslateStyle showToastInView:self.view message:msg];
        }
    });
}

- (void)record:(NSString *)deviceId onProcessResult:(ThingAudioRecordProcessResult *)result {
    (void)deviceId;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (result.text.length == 0 && result.translateText.length == 0) return;
        NSString *key = result.requestId.length > 0
            ? [NSString stringWithFormat:@"%@-%d", result.requestId, result.channel]
            : [NSString stringWithFormat:@"%lld-%d", result.asrId, result.channel];
        AITCallLine *line = self.lineByKey[key];
        if (!line) {
            line = [[AITCallLine alloc] init];
            line.key = key;
            line.channel = result.channel;
            line.originText = @"";
            line.translatedText = @"";
            self.lineByKey[key] = line;
            [self.lines addObject:line];
        }
        if (result.text.length > 0) line.originText = result.text;
        if (result.translateText.length > 0) line.translatedText = result.translateText;

        self.emptyLabel.hidden = YES;
        [self.tableView reloadData];
        NSIndexPath *last = [NSIndexPath indexPathForRow:(NSInteger)self.lines.count - 1 inSection:0];
        [self.tableView scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:YES];
    });
}

#pragma mark - TableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.lines.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *rid = @"AITCallCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:rid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid];
        cell.backgroundColor = UIColor.clearColor;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        UIView *card = [[UIView alloc] init];
        card.tag = 200;
        [AITranslateStyle applyCardStyle:card cornerRadius:14];
        card.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:card];

        UILabel *whoLbl = [[UILabel alloc] init];
        whoLbl.tag = 201;
        whoLbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];

        UILabel *origLbl = [[UILabel alloc] init];
        origLbl.tag = 202;
        origLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
        origLbl.textColor = [AITranslateStyle textPrimaryColor];
        origLbl.numberOfLines = 0;

        UILabel *transLbl = [[UILabel alloc] init];
        transLbl.tag = 203;
        transLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        transLbl.numberOfLines = 0;

        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[whoLbl, origLbl, transLbl]];
        stack.axis = UILayoutConstraintAxisVertical;
        stack.spacing = 4;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [card addSubview:stack];

        [NSLayoutConstraint activateConstraints:@[
            [card.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:6],
            [card.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [card.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
            [card.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-6],
            [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
            [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
            [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
            [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
        ]];
    }
    AITCallLine *line = self.lines[indexPath.row];
    BOOL isFriend = (line.channel == 0);
    UIColor *accent = isFriend ? [AITranslateStyle purpleColor] : [AITranslateStyle successColor];
    UILabel *who = (UILabel *)[cell.contentView viewWithTag:201];
    who.text = isFriend ? @"对方" : @"我";
    who.textColor = accent;
    ((UILabel *)[cell.contentView viewWithTag:202]).text = line.originText.length > 0 ? line.originText : @"识别中…";
    UILabel *trans = (UILabel *)[cell.contentView viewWithTag:203];
    trans.text = line.translatedText.length > 0 ? line.translatedText : @"翻译中…";
    trans.textColor = accent;
    return cell;
}

@end

//
//  MineCloudSyncViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "MineCloudSyncViewController.h"
#import "AINativeTheme.h"
#import <TUniAudioDetectManager/ThingAudioCloudSyncManager.h>

@interface MineCloudSyncViewController () <UITableViewDataSource, UITableViewDelegate, ThingAudioCloudSyncManagerDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong, nullable) ThingAudioCloudSyncSwitchConfig *switchConfig;
@property (nonatomic, assign) int64_t localCacheBytes;
@property (nonatomic, assign) BOOL isClearing;
@property (nonatomic, assign) BOOL isSyncingNow;

@end

@implementation MineCloudSyncViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"云同步设置";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];

    [[ThingAudioCloudSyncManager sharedInstance] addListener:self];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorColor = [AINativeTheme hairlineColor];
    self.tableView.tableHeaderView = [self buildHeroHeader];
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    [self loadData];
}

- (void)dealloc {
    [[ThingAudioCloudSyncManager sharedInstance] removeListener:self];
}

- (UIView *)buildHeroHeader {
    UIView *wrapper = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 168)];
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [AINativeTheme styleCardView:card cornerRadius:AINativeRadiusLG elevated:YES];
    [wrapper addSubview:card];

    UIImageView *iconView = [[UIImageView alloc] init];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:36 weight:UIFontWeightLight];
    iconView.image = [UIImage systemImageNamed:@"icloud.and.arrow.up" withConfiguration:cfg];
    iconView.tintColor = [AINativeTheme primaryColor];
    [card addSubview:iconView];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    titleLabel.text = @"录音与转写自动云端备份";
    titleLabel.font = [AINativeTheme cardTitleFont];
    titleLabel.textColor = [AINativeTheme textPrimaryColor];
    [card addSubview:titleLabel];

    UILabel *descLabel = [[UILabel alloc] init];
    descLabel.translatesAutoresizingMaskIntoConstraints = NO;
    descLabel.text = @"• 跨设备同步录音记录、转写文稿与总结\n• 清理本地缓存时自动保护未上传及进行中记录";
    descLabel.font = [AINativeTheme captionFont];
    descLabel.textColor = [AINativeTheme textSecondaryColor];
    descLabel.numberOfLines = 0;
    [card addSubview:descLabel];

    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:wrapper.topAnchor constant:12],
        [card.bottomAnchor constraintEqualToAnchor:wrapper.bottomAnchor constant:-6],
        [card.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor constant:20],
        [card.trailingAnchor constraintEqualToAnchor:wrapper.trailingAnchor constant:-20],

        [iconView.topAnchor constraintEqualToAnchor:card.topAnchor constant:20],
        [iconView.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],

        [titleLabel.topAnchor constraintEqualToAnchor:iconView.bottomAnchor constant:10],
        [titleLabel.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],

        [descLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:8],
        [descLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20],
        [descLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20],
    ]];
    return wrapper;
}

#pragma mark - Data

- (void)loadData {
    __weak typeof(self) weakSelf = self;
    ThingAudioCloudSyncManager *mgr = [ThingAudioCloudSyncManager sharedInstance];
    [mgr refreshConfigurationWithSuccess:^(ThingAudioCloudSyncSwitchConfig *config) {
        weakSelf.switchConfig = config;
        [weakSelf.tableView reloadData];
    } failure:^(NSError *error) {
        [mgr getConfigurationWithSuccess:^(ThingAudioCloudSyncSwitchConfig *config) {
            weakSelf.switchConfig = config;
            [weakSelf.tableView reloadData];
        } failure:nil];
    }];

    [self refreshCacheSize];
}

- (void)refreshCacheSize {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioCloudSyncManager sharedInstance] getLocalAudioSizeWithSuccess:^(int64_t bytes) {
        weakSelf.localCacheBytes = bytes;
        [weakSelf.tableView reloadData];
    } failure:nil];
}

#pragma mark - Actions

- (void)syncSwitchChanged:(UISwitch *)sender {
    BOOL targetEnabled = sender.isOn;
    ThingAudioCloudSyncType currentType = self.switchConfig ? self.switchConfig.syncType : ThingAudioCloudSyncTypeWiFi;

    if (!targetEnabled) {
        __weak typeof(self) weakSelf = self;
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"关闭云同步？"
                                                                         message:@"关闭后新录音将仅保存在本地，不会自动备份至云端。"
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
            [sender setOn:YES animated:YES];
        }]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            [weakSelf updateSwitchWithEnabled:NO syncType:currentType revertSwitch:sender];
        }]];
        [self presentViewController:confirm animated:YES completion:nil];
        return;
    }

    [self updateSwitchWithEnabled:YES syncType:ThingAudioCloudSyncTypeWiFi revertSwitch:sender];
}

- (void)wifiOnlySwitchChanged:(UISwitch *)sender {
    BOOL enabled = self.switchConfig ? self.switchConfig.enabled : YES;
    ThingAudioCloudSyncType targetType = sender.isOn ? ThingAudioCloudSyncTypeWiFi : ThingAudioCloudSyncTypeAll;
    [self updateSwitchWithEnabled:enabled syncType:targetType revertSwitch:sender];
}

- (void)updateSwitchWithEnabled:(BOOL)enabled
                       syncType:(ThingAudioCloudSyncType)syncType
                   revertSwitch:(UISwitch *)sender {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioCloudSyncManager sharedInstance] updateConfigurationWithEnabled:enabled
                                                                       syncType:syncType
                                                                        success:^(ThingAudioCloudSyncSwitchConfig *config, BOOL confirmed) {
        weakSelf.switchConfig = config;
        [weakSelf.tableView reloadData];
        if (!confirmed) {
            [weakSelf showAlert:@"已更新（本地）" message:@"云端保存已提交，但回查确认失败，稍后将自动同步。"];
        }
    } failure:^(NSError *error) {
        [sender setOn:!sender.isOn animated:YES];
        [weakSelf showAlert:@"更新失败" message:error.localizedDescription];
    }];
}

- (void)triggerManualSync {
    if (self.isSyncingNow) { return; }
    self.isSyncingNow = YES;
    [self.tableView reloadData];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioCloudSyncManager sharedInstance] startSyncWithCompletion:^(NSError * _Nullable error) {
        weakSelf.isSyncingNow = NO;
        [weakSelf.tableView reloadData];
        if (error) {
            [weakSelf showAlert:@"同步失败" message:error.localizedDescription];
        } else {
            [weakSelf showAlert:@"同步完成" message:@"云端记录与本地文件已更新。"];
            [weakSelf refreshCacheSize];
        }
    }];
}

- (void)confirmClearCache {
    if (self.isClearing) { return; }
    NSString *sizeStr = [AINativeTheme formattedByteSize:(unsigned long long)MAX(0, self.localCacheBytes)];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"清理本地音频缓存"
                                                                   message:[NSString stringWithFormat:@"当前本地缓存约 %@。仅删除已安全备份至云端的音频，未上传/仅本地/传输中的文件将被自动保护。", sizeStr]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"清理" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        weakSelf.isClearing = YES;
        [weakSelf.tableView reloadData];
        [[ThingAudioCloudSyncManager sharedInstance] clearLocalAudioCacheWithCompletion:^(ThingAudioCloudSyncCacheClearResult *result, NSError * _Nullable error) {
            weakSelf.isClearing = NO;
            [weakSelf refreshCacheSize];
            if (error) {
                [weakSelf showAlert:@"清理失败" message:error.localizedDescription];
            } else {
                NSString *freed = [AINativeTheme formattedByteSize:(unsigned long long)MAX(0, result.freedBytes)];
                NSString *msg = [NSString stringWithFormat:@"已清理 %ld 个文件（释放 %@），保护了 %ld 个未上传或进行中记录。", (long)result.deletedCount, freed, (long)result.protectedCount];
                [weakSelf showAlert:@"清理完成" message:msg];
            }
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showAlert:(NSString *)title message:(nullable NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - ThingAudioCloudSyncManagerDelegate

- (void)cloudSyncManager:(ThingAudioCloudSyncManager *)manager didUpdateSwitchConfig:(ThingAudioCloudSyncSwitchConfig *)config {
    self.switchConfig = config;
    [self.tableView reloadData];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return self.switchConfig.enabled ? 3 : 2;
    }
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"同步策略" : @"本地存储";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"CloudCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"CloudCell"];
    }
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    cell.textLabel.font = [AINativeTheme cardTitleFont];
    cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
    cell.detailTextLabel.font = [AINativeTheme captionFont];
    cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = @"开启云同步";
            if (self.switchConfig.modifyTime > 0) {
                NSDate *date = [NSDate dateWithTimeIntervalSince1970:self.switchConfig.modifyTime / 1000.0];
                NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
                fmt.dateFormat = @"yyyy-MM-dd HH:mm";
                cell.detailTextLabel.text = [NSString stringWithFormat:@"上次更新：%@", [fmt stringFromDate:date]];
            } else {
                cell.detailTextLabel.text = @"自动备份本地录音与数据";
            }
            UISwitch *toggle = [[UISwitch alloc] init];
            toggle.onTintColor = [AINativeTheme primaryColor];
            toggle.on = self.switchConfig.enabled;
            [toggle addTarget:self action:@selector(syncSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = toggle;
        } else if (self.switchConfig.enabled && indexPath.row == 1) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = @"仅在 Wi-Fi 下同步";
            cell.detailTextLabel.text = @"开启后避免消耗蜂窝流量";
            UISwitch *toggle = [[UISwitch alloc] init];
            toggle.onTintColor = [AINativeTheme primaryColor];
            toggle.on = (self.switchConfig.syncType == ThingAudioCloudSyncTypeWiFi);
            [toggle addTarget:self action:@selector(wifiOnlySwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = toggle;
        } else {
            cell.textLabel.text = self.isSyncingNow ? @"正在同步..." : @"立即同步";
            cell.textLabel.textColor = [AINativeTheme primaryColor];
            cell.detailTextLabel.text = @"上传待同步录音并拉取云端变更";
            if (self.isSyncingNow) {
                UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
                [spinner startAnimating];
                cell.accessoryView = spinner;
            } else {
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
        }
    } else {
        cell.textLabel.text = @"清理本地音频缓存";
        cell.detailTextLabel.text = @"仅清理已备份文件，保护未上传数据";
        if (self.isClearing) {
            UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            [spinner startAnimating];
            cell.accessoryView = spinner;
        } else {
            UILabel *sizeLabel = [[UILabel alloc] init];
            sizeLabel.text = [AINativeTheme formattedByteSize:(unsigned long long)MAX(0, self.localCacheBytes)];
            sizeLabel.font = [AINativeTheme numericFontOfSize:14 weight:UIFontWeightMedium];
            sizeLabel.textColor = [AINativeTheme textSecondaryColor];
            [sizeLabel sizeToFit];
            cell.accessoryView = sizeLabel;
        }
    }
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        NSInteger syncRow = self.switchConfig.enabled ? 2 : 1;
        if (indexPath.row == syncRow) {
            [self triggerManualSync];
        }
    } else {
        [self confirmClearCache];
    }
}

@end

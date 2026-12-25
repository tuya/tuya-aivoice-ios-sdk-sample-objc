//
//  MinePreferencesViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "MinePreferencesViewController.h"
#import "AINativeTheme.h"
#import <TUniAudioDetectManager/ThingAudioPreferenceManager.h>

@interface MinePreferencesViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) ThingAudioUserPreferences *preferences;
@property (nonatomic, copy) NSArray<ThingAudioHotwordItem *> *hotwords;
@property (nonatomic, copy) NSArray<ThingAudioIndustryOption *> *industries;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedIndustryCodes;
@property (nonatomic, assign) BOOL industryDirty;

@end

@implementation MinePreferencesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"转写偏好与词库";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.preferences = [[ThingAudioUserPreferences alloc] init];
    self.hotwords = @[];
    self.industries = @[];
    self.selectedIndustryCodes = [NSMutableSet set];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self
                                                                                           action:@selector(presentAddHotwordDialog)];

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

    [self loadAllData];
}

#pragma mark - Data Loading

- (void)loadAllData {
    __weak typeof(self) weakSelf = self;
    ThingAudioPreferenceManager *mgr = [ThingAudioPreferenceManager sharedInstance];

    [mgr getUserPreferencesWithSuccess:^(ThingAudioUserPreferences *preferences) {
        if (!weakSelf) { return; }
        weakSelf.preferences = preferences ?: [[ThingAudioUserPreferences alloc] init];
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
    } failure:^(NSError *error) {
        [weakSelf showToastWithTitle:@"加载偏好失败" message:error.localizedDescription];
    }];

    [mgr getPersonalHotwordsWithSuccess:^(NSArray<ThingAudioHotwordItem *> *hotwords) {
        if (!weakSelf) { return; }
        weakSelf.hotwords = hotwords ?: @[];
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:1] withRowAnimation:UITableViewRowAnimationNone];
    } failure:^(NSError *error) {
        NSLog(@"[MinePreferences] Failed to load hotwords: %@", error.localizedDescription);
    }];

    [mgr getIndustriesWithSuccess:^(NSArray<ThingAudioIndustryOption *> *industries) {
        if (!weakSelf) { return; }
        weakSelf.industries = industries ?: @[];
        [weakSelf.selectedIndustryCodes removeAllObjects];
        for (ThingAudioIndustryOption *opt in weakSelf.industries) {
            if (opt.selected && opt.industryCode.length > 0) {
                [weakSelf.selectedIndustryCodes addObject:opt.industryCode];
            }
        }
        weakSelf.industryDirty = NO;
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
    } failure:^(NSError *error) {
        NSLog(@"[MinePreferences] Failed to load industries: %@", error.localizedDescription);
    }];
}

#pragma mark - Preference Switches

- (void)preferenceSwitchChanged:(UISwitch *)sender {
    ThingAudioUserPreferences *prev = [ThingAudioUserPreferences new];
    prev.transcribeOptimizeEnabled = self.preferences.transcribeOptimizeEnabled;
    prev.usePersonalHotword = self.preferences.usePersonalHotword;
    prev.useIndustryHotword = self.preferences.useIndustryHotword;

    switch (sender.tag) {
        case 0: self.preferences.transcribeOptimizeEnabled = sender.isOn; break;
        case 1: self.preferences.usePersonalHotword = sender.isOn; break;
        case 2: self.preferences.useIndustryHotword = sender.isOn; break;
        default: return;
    }

    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] updateUserPreferences:self.preferences success:^(BOOL updated) {
        // Updated successfully
    } failure:^(NSError *error) {
        if (!weakSelf) { return; }
        weakSelf.preferences.transcribeOptimizeEnabled = prev.transcribeOptimizeEnabled;
        weakSelf.preferences.usePersonalHotword = prev.usePersonalHotword;
        weakSelf.preferences.useIndustryHotword = prev.useIndustryHotword;
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
        [weakSelf showToastWithTitle:@"更新失败" message:error.localizedDescription];
    }];
}

#pragma mark - Hotword CRUD

- (void)presentAddHotwordDialog {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"添加个人热词"
                                                                   message:@"多个词可用逗号或换行分隔"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"如：涂鸦智能, Ray 框架";
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"备注（可选）";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"添加" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *rawText = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *remark = [alert.textFields[1].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (rawText.length == 0) { return; }
        [[ThingAudioPreferenceManager sharedInstance] addPersonalHotwordsWithRawText:rawText remark:(remark.length > 0 ? remark : nil) success:^(ThingAudioHotwordAddResult *result) {
            NSString *msg = [NSString stringWithFormat:@"新增 %ld 个，忽略重复 %ld 个，剩余可添 %ld 个",
                             (long)result.added, (long)result.ignoredDuplicate, (long)result.remaining];
            [weakSelf showToastWithTitle:@"添加完成" message:msg];
            [weakSelf reloadHotwords];
        } failure:^(NSError *error) {
            [weakSelf showToastWithTitle:@"添加失败" message:error.localizedDescription];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)reloadHotwords {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] getPersonalHotwordsWithSuccess:^(NSArray<ThingAudioHotwordItem *> *hotwords) {
        weakSelf.hotwords = hotwords ?: @[];
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:1] withRowAnimation:UITableViewRowAnimationAutomatic];
    } failure:nil];
}

- (void)editHotword:(ThingAudioHotwordItem *)item {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:item.word
                                                                   message:@"修改热词备注"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"请输入备注";
        tf.text = item.remark ?: @"";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *newRemark = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        ThingAudioHotwordSaveDelta *delta = [[ThingAudioHotwordSaveDelta alloc] init];
        delta.updateHotwords = @[[ThingAudioHotwordItem itemWithWord:item.word remark:newRemark]];
        [[ThingAudioPreferenceManager sharedInstance] updatePersonalHotwordsWithDelta:delta success:^(BOOL updated) {
            [weakSelf reloadHotwords];
        } failure:^(NSError *error) {
            [weakSelf showToastWithTitle:@"保存失败" message:error.localizedDescription];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)deleteHotword:(ThingAudioHotwordItem *)item {
    if (item.word.length == 0) { return; }
    ThingAudioHotwordSaveDelta *delta = [[ThingAudioHotwordSaveDelta alloc] init];
    delta.deleteWords = @[item.word];
    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] updatePersonalHotwordsWithDelta:delta success:^(BOOL updated) {
        [weakSelf reloadHotwords];
    } failure:^(NSError *error) {
        [weakSelf showToastWithTitle:@"删除失败" message:error.localizedDescription];
    }];
}

#pragma mark - Industries Save

- (void)saveIndustries {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] updateIndustriesWithCodes:self.selectedIndustryCodes.allObjects success:^(BOOL updated) {
        weakSelf.industryDirty = NO;
        [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
        [weakSelf showToastWithTitle:@"保存成功" message:@"行业偏好已更新"];
    } failure:^(NSError *error) {
        [weakSelf showToastWithTitle:@"保存失败" message:error.localizedDescription];
    }];
}

#pragma mark - Helpers

- (void)showToastWithTitle:(NSString *)title message:(nullable NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 3;
        case 1: return MAX(1, (NSInteger)self.hotwords.count);
        case 2: return (NSInteger)self.industries.count + (self.industryDirty ? 1 : 0);
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"转写优化策略";
        case 1: return [NSString stringWithFormat:@"个人热词 (%lu)", (unsigned long)self.hotwords.count];
        case 2: return [NSString stringWithFormat:@"行业偏好（已选 %lu）", (unsigned long)self.selectedIndustryCodes.count];
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"PrefSwitchCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"PrefSwitchCell"];
        }
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [AINativeTheme cardBackgroundColor];
        cell.textLabel.font = [AINativeTheme cardTitleFont];
        cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
        cell.detailTextLabel.font = [AINativeTheme captionFont];
        cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];

        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.onTintColor = [AINativeTheme primaryColor];
        toggle.tag = indexPath.row;
        [toggle addTarget:self action:@selector(preferenceSwitchChanged:) forControlEvents:UIControlEventValueChanged];

        if (indexPath.row == 0) {
            cell.textLabel.text = @"口语化与可读性优化";
            cell.detailTextLabel.text = @"去除口头禅、优化断句与标点";
            toggle.on = self.preferences.transcribeOptimizeEnabled;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"启用个人热词";
            cell.detailTextLabel.text = @"提升人名、产品名等专有词识别率";
            toggle.on = self.preferences.usePersonalHotword;
        } else {
            cell.textLabel.text = @"启用行业热词";
            cell.detailTextLabel.text = @"结合所选行业术语优化转写结果";
            toggle.on = self.preferences.useIndustryHotword;
        }
        cell.accessoryView = toggle;
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"PrefItemCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"PrefItemCell"];
    }
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    cell.textLabel.font = [AINativeTheme bodyMediumFont];
    cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
    cell.textLabel.textAlignment = NSTextAlignmentLeft;
    cell.detailTextLabel.font = [AINativeTheme captionFont];
    cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 1) {
        if (self.hotwords.count == 0) {
            cell.textLabel.text = @"暂无个人热词";
            cell.textLabel.textColor = [AINativeTheme textTertiaryColor];
            cell.detailTextLabel.text = @"点击右上角 + 添加";
        } else {
            ThingAudioHotwordItem *item = self.hotwords[indexPath.row];
            cell.textLabel.text = item.word;
            cell.detailTextLabel.text = item.remark.length > 0 ? item.remark : @"点击编辑备注，左滑删除";
        }
    } else if (indexPath.section == 2) {
        if (indexPath.row == (NSInteger)self.industries.count) {
            cell.textLabel.text = @"保存行业偏好";
            cell.textLabel.textColor = [AINativeTheme primaryColor];
            cell.textLabel.textAlignment = NSTextAlignmentCenter;
            cell.detailTextLabel.text = nil;
        } else {
            ThingAudioIndustryOption *opt = self.industries[indexPath.row];
            cell.textLabel.text = opt.name ?: opt.industryCode;
            cell.textLabel.textAlignment = NSTextAlignmentLeft;
            cell.detailTextLabel.text = opt.industryCode;
            BOOL selected = [self.selectedIndustryCodes containsObject:opt.industryCode ?: @""];
            cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            cell.tintColor = [AINativeTheme primaryColor];
        }
    }
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (indexPath.section == 1 && self.hotwords.count > 0);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.section == 1 && indexPath.row < (NSInteger)self.hotwords.count) {
        [self deleteHotword:self.hotwords[indexPath.row]];
    }
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        if (self.hotwords.count == 0) {
            [self presentAddHotwordDialog];
        } else {
            [self editHotword:self.hotwords[indexPath.row]];
        }
    } else if (indexPath.section == 2) {
        if (indexPath.row == (NSInteger)self.industries.count) {
            [self saveIndustries];
            return;
        }
        ThingAudioIndustryOption *opt = self.industries[indexPath.row];
        if (opt.industryCode.length == 0) { return; }
        if ([self.selectedIndustryCodes containsObject:opt.industryCode]) {
            [self.selectedIndustryCodes removeObject:opt.industryCode];
        } else {
            [self.selectedIndustryCodes addObject:opt.industryCode];
        }
        self.industryDirty = YES;
        [tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
    }
}

@end

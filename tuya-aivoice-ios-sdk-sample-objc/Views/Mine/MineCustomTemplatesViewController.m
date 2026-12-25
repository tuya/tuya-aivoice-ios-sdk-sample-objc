//
//  MineCustomTemplatesViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "MineCustomTemplatesViewController.h"
#import "AINativeTheme.h"
#import <TUniAudioDetectManager/ThingAudioConfigurationManager.h>
#import <TUniAudioDetectManager/ThingAudioPreferenceManager.h>

@interface MineTemplateEditorViewController : UIViewController

@property (nonatomic, strong, nullable) ThingAudioSummaryTemplateInfo *existingTemplate;
@property (nonatomic, copy, nullable) void (^onSaved)(void);
@property (nonatomic, strong) UITextField *nameField;
@property (nonatomic, strong) UITextView *promptTextView;
@property (nonatomic, strong) UILabel *polishQuotaLabel;
@property (nonatomic, strong) UIButton *polishButton;
@property (nonatomic, strong) UIButton *saveButton;

@end

@implementation MineTemplateEditorViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.title = self.existingTemplate ? @"编辑模板" : @"新建模板";

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(close)];

    UILabel *nameTitle = [[UILabel alloc] init];
    nameTitle.translatesAutoresizingMaskIntoConstraints = NO;
    nameTitle.text = @"模板名称";
    nameTitle.font = [AINativeTheme captionMediumFont];
    nameTitle.textColor = [AINativeTheme textSecondaryColor];
    [self.view addSubview:nameTitle];

    self.nameField = [[UITextField alloc] init];
    self.nameField.translatesAutoresizingMaskIntoConstraints = NO;
    self.nameField.backgroundColor = [AINativeTheme cardBackgroundColor];
    self.nameField.layer.cornerRadius = AINativeRadiusMD;
    self.nameField.font = [AINativeTheme bodyFont];
    self.nameField.textColor = [AINativeTheme textPrimaryColor];
    self.nameField.placeholder = @"如：周报纪要";
    self.nameField.text = self.existingTemplate.templateName ?: @"";
    self.nameField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 1)];
    self.nameField.leftViewMode = UITextFieldViewModeAlways;
    [self.view addSubview:self.nameField];

    UILabel *promptTitle = [[UILabel alloc] init];
    promptTitle.translatesAutoresizingMaskIntoConstraints = NO;
    promptTitle.text = @"总结提示词 (Prompt)";
    promptTitle.font = [AINativeTheme captionMediumFont];
    promptTitle.textColor = [AINativeTheme textSecondaryColor];
    [self.view addSubview:promptTitle];

    self.polishQuotaLabel = [[UILabel alloc] init];
    self.polishQuotaLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.polishQuotaLabel.font = [AINativeTheme captionFont];
    self.polishQuotaLabel.textColor = [AINativeTheme textTertiaryColor];
    self.polishQuotaLabel.text = @"";
    [self.view addSubview:self.polishQuotaLabel];

    self.promptTextView = [[UITextView alloc] init];
    self.promptTextView.translatesAutoresizingMaskIntoConstraints = NO;
    self.promptTextView.backgroundColor = [AINativeTheme cardBackgroundColor];
    self.promptTextView.layer.cornerRadius = AINativeRadiusMD;
    self.promptTextView.font = [AINativeTheme bodyFont];
    self.promptTextView.textColor = [AINativeTheme textPrimaryColor];
    self.promptTextView.textContainerInset = UIEdgeInsetsMake(12, 10, 12, 10);
    self.promptTextView.text = self.existingTemplate.prompt ?: @"";
    [self.view addSubview:self.promptTextView];

    self.polishButton = [AINativeTheme pillButtonWithTitle:@"AI 优化提示词"
                                                  iconName:@"sparkles"
                                                     style:AINativeButtonStyleTint
                                                    height:44];
    [self.polishButton addTarget:self action:@selector(polishPrompt) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.polishButton];

    self.saveButton = [AINativeTheme pillButtonWithTitle:@"保存模板"
                                                iconName:nil
                                                   style:AINativeButtonStylePrimary
                                                  height:48];
    [self.saveButton addTarget:self action:@selector(saveTemplate) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.saveButton];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [nameTitle.topAnchor constraintEqualToAnchor:safe.topAnchor constant:20],
        [nameTitle.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],

        [self.nameField.topAnchor constraintEqualToAnchor:nameTitle.bottomAnchor constant:8],
        [self.nameField.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.nameField.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.nameField.heightAnchor constraintEqualToConstant:46],

        [promptTitle.topAnchor constraintEqualToAnchor:self.nameField.bottomAnchor constant:20],
        [promptTitle.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.polishQuotaLabel.centerYAnchor constraintEqualToAnchor:promptTitle.centerYAnchor],
        [self.polishQuotaLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],

        [self.promptTextView.topAnchor constraintEqualToAnchor:promptTitle.bottomAnchor constant:8],
        [self.promptTextView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.promptTextView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.promptTextView.heightAnchor constraintEqualToConstant:180],

        [self.polishButton.topAnchor constraintEqualToAnchor:self.promptTextView.bottomAnchor constant:14],
        [self.polishButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],

        [self.saveButton.topAnchor constraintEqualToAnchor:self.polishButton.bottomAnchor constant:24],
        [self.saveButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.saveButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
    ]];

    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] getPromptOptimizeCountWithSuccess:^(ThingAudioPromptPolishCount *count) {
        if (!weakSelf) { return; }
        weakSelf.polishQuotaLabel.text = [NSString stringWithFormat:@"AI 优化已用 %ld/%ld", (long)count.usedCount, (long)count.totalCount];
    } failure:nil];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)polishPrompt {
    NSString *text = [self.promptTextView.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (text.length == 0) { return; }
    self.polishButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [[ThingAudioPreferenceManager sharedInstance] optimizeTemplatePrompt:text success:^(ThingAudioPromptPolishResult *result) {
        weakSelf.polishButton.enabled = YES;
        if (result.polishedPrompt.length > 0) {
            weakSelf.promptTextView.text = result.polishedPrompt;
        }
    } failure:^(NSError *error) {
        weakSelf.polishButton.enabled = YES;
        [weakSelf showAlert:@"AI 优化失败" message:error.localizedDescription];
    }];
}

- (void)saveTemplate {
    NSString *name = [self.nameField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *prompt = [self.promptTextView.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (name.length == 0 || prompt.length == 0) {
        [self showAlert:@"请完善信息" message:@"模板名称和提示词不能为空"];
        return;
    }
    self.saveButton.enabled = NO;
    __weak typeof(self) weakSelf = self;

    if (self.existingTemplate.templateId.length > 0) {
        ThingAudioCustomTemplateUpdateRequest *req = [[ThingAudioCustomTemplateUpdateRequest alloc] init];
        req.templateId = self.existingTemplate.templateId;
        req.templateName = name;
        req.prompt = prompt;
        req.icon = self.existingTemplate.objectKey ?: self.existingTemplate.icon;
        [[ThingAudioPreferenceManager sharedInstance] updateCustomTemplateWithRequest:req success:^{
            weakSelf.saveButton.enabled = YES;
            if (weakSelf.onSaved) { weakSelf.onSaved(); }
            [weakSelf dismissViewControllerAnimated:YES completion:nil];
        } failure:^(NSError *error) {
            weakSelf.saveButton.enabled = YES;
            [weakSelf showAlert:@"保存失败" message:error.localizedDescription];
        }];
    } else {
        ThingAudioCustomTemplateCreateRequest *req = [[ThingAudioCustomTemplateCreateRequest alloc] init];
        req.templateName = name;
        req.prompt = prompt;
        [[ThingAudioPreferenceManager sharedInstance] createCustomTemplateWithRequest:req success:^(ThingAudioCustomTemplateCreateResult *result) {
            weakSelf.saveButton.enabled = YES;
            if (weakSelf.onSaved) { weakSelf.onSaved(); }
            [weakSelf dismissViewControllerAnimated:YES completion:nil];
        } failure:^(NSError *error) {
            weakSelf.saveButton.enabled = YES;
            [weakSelf showAlert:@"创建失败" message:error.localizedDescription];
        }];
    }
}

- (void)showAlert:(NSString *)title message:(nullable NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

@interface MineCustomTemplatesViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateInfo *> *customTemplates;
@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateInfo *> *recommendedTemplates;

@end

@implementation MineCustomTemplatesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"自定义总结模板";
    self.view.backgroundColor = [AINativeTheme pageBackgroundColor];
    self.customTemplates = @[];
    self.recommendedTemplates = @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self
                                                                                           action:@selector(createTemplate)];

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

    [self loadTemplates];
}

- (void)loadTemplates {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioConfigurationManager sharedInstance] getRecommendedSummaryTemplatesWithSuccess:^(NSArray<ThingAudioSummaryTemplateCategory *> *categories) {
        if (!weakSelf) { return; }
        NSMutableArray<ThingAudioSummaryTemplateInfo *> *custom = [NSMutableArray array];
        NSMutableArray<ThingAudioSummaryTemplateInfo *> *recommended = [NSMutableArray array];
        for (ThingAudioSummaryTemplateCategory *cat in categories ?: @[]) {
            for (ThingAudioSummaryTemplateInfo *tpl in cat.templates ?: @[]) {
                if (tpl.customize) {
                    [custom addObject:tpl];
                } else {
                    [recommended addObject:tpl];
                }
            }
        }
        weakSelf.customTemplates = [custom copy];
        weakSelf.recommendedTemplates = [recommended copy];
        [weakSelf.tableView reloadData];
    } failure:^(NSError *error) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"加载模板失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [weakSelf presentViewController:alert animated:YES completion:nil];
    }];
}

- (void)createTemplate {
    [self openEditorWithTemplate:nil];
}

- (void)openEditorWithTemplate:(nullable ThingAudioSummaryTemplateInfo *)tpl {
    MineTemplateEditorViewController *editor = [[MineTemplateEditorViewController alloc] init];
    editor.existingTemplate = tpl;
    __weak typeof(self) weakSelf = self;
    editor.onSaved = ^{
        [weakSelf loadTemplates];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:editor];
    [AINativeTheme applyNavigationBarAppearance:nav.navigationBar];
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) {
        return MAX(1, (NSInteger)self.customTemplates.count);
    }
    return (NSInteger)self.recommendedTemplates.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"我的自定义模板" : @"推荐模板（只读参考）";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TplCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TplCell"];
    }
    cell.backgroundColor = [AINativeTheme cardBackgroundColor];
    cell.textLabel.font = [AINativeTheme cardTitleFont];
    cell.textLabel.textColor = [AINativeTheme textPrimaryColor];
    cell.detailTextLabel.font = [AINativeTheme captionFont];
    cell.detailTextLabel.textColor = [AINativeTheme textSecondaryColor];
    cell.detailTextLabel.numberOfLines = 2;

    if (indexPath.section == 0) {
        if (self.customTemplates.count == 0) {
            cell.textLabel.text = @"暂无自定义模板";
            cell.textLabel.textColor = [AINativeTheme textTertiaryColor];
            cell.detailTextLabel.text = @"点击右上角 + 创建专属总结提示词";
            cell.accessoryType = UITableViewCellAccessoryNone;
        } else {
            ThingAudioSummaryTemplateInfo *tpl = self.customTemplates[indexPath.row];
            cell.textLabel.text = tpl.templateName ?: @"未命名模板";
            cell.detailTextLabel.text = tpl.prompt.length > 0 ? tpl.prompt : tpl.templateDesc;
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else {
        ThingAudioSummaryTemplateInfo *tpl = self.recommendedTemplates[indexPath.row];
        cell.textLabel.text = tpl.templateName ?: @"模板";
        cell.detailTextLabel.text = tpl.templateDesc.length > 0 ? tpl.templateDesc : tpl.prompt;
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (indexPath.section == 0 && self.customTemplates.count > 0);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.section == 0 && indexPath.row < (NSInteger)self.customTemplates.count) {
        ThingAudioSummaryTemplateInfo *tpl = self.customTemplates[indexPath.row];
        if (tpl.templateId.length == 0) { return; }
        __weak typeof(self) weakSelf = self;
        [[ThingAudioPreferenceManager sharedInstance] deleteCustomTemplateWithId:tpl.templateId success:^{
            [weakSelf loadTemplates];
        } failure:^(NSError *error) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"删除失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
            [weakSelf presentViewController:alert animated:YES completion:nil];
        }];
    }
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (self.customTemplates.count == 0) {
            [self createTemplate];
        } else {
            [self openEditorWithTemplate:self.customTemplates[indexPath.row]];
        }
    }
}

@end

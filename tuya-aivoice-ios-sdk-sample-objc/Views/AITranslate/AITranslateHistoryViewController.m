//
//  AITranslateHistoryViewController.m
//  AIVoiceDemo
//

#import "AITranslateHistoryViewController.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "AITranslateHistoryDetailViewController.h"

static int const kHistoryPageSize = 20;

@interface AITranslateHistoryViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UIScrollView *filterScrollView;
@property (nonatomic, strong) UIStackView *filterStack;
@property (nonatomic, copy) NSArray<UIButton *> *filterButtons;
@property (nonatomic, assign) int selectedFilterRecordType; // 0 = all (note: matches SDK behavior), or specific type
@property (nonatomic, assign) BOOL filteringAll;

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIView *batchToolbar;
@property (nonatomic, strong) UIButton *selectAllButton;
@property (nonatomic, strong) UIButton *batchDeleteButton;

@property (nonatomic, strong) NSMutableArray<ThingAudioRecordTranslateFile *> *items;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *selectedFileIds;
@property (nonatomic, assign) BOOL selectMode;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) BOOL hasMore;

@end

@implementation AITranslateHistoryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"翻译历史";
    self.view.backgroundColor = [AITranslateStyle backgroundColor];
    self.items = [NSMutableArray array];
    self.selectedFileIds = [NSMutableSet set];
    self.filteringAll = YES;
    self.hasMore = YES;

    [self setupNavBar];
    [self setupUI];
    [self reloadHistory];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
}

- (void)setupNavBar {
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:self.selectMode ? @"完成" : @"多选"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(toggleSelectMode)];
}

- (void)setupUI {
    self.filterScrollView = [[UIScrollView alloc] init];
    self.filterScrollView.showsHorizontalScrollIndicator = NO;
    self.filterScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.filterScrollView];

    self.filterStack = [[UIStackView alloc] init];
    self.filterStack.axis = UILayoutConstraintAxisHorizontal;
    self.filterStack.spacing = 8;
    self.filterStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.filterScrollView addSubview:self.filterStack];

    NSArray<NSDictionary *> *filters = @[
        @{@"title": @"全部", @"all": @YES, @"type": @0},
        @{@"title": @"文本", @"all": @NO, @"type": @(AITranslateRecordTypeText)},
        @{@"title": @"同声传译", @"all": @NO, @"type": @(ThingAudioRecordTypeSimultaneousInterpretation)},
        @{@"title": @"面对面", @"all": @NO, @"type": @(ThingAudioRecordTypeFaceToFace)},
        @{@"title": @"通话翻译", @"all": @NO, @"type": @(ThingAudioRecordTypeCallTranslate)},
    ];
    NSMutableArray *buttons = [NSMutableArray array];
    for (NSUInteger i = 0; i < filters.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = (NSInteger)i;
        [btn setTitle:filters[i][@"title"] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        btn.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        btn.layer.cornerRadius = 16;
        [btn.heightAnchor constraintEqualToConstant:32].active = YES;
        [btn addTarget:self action:@selector(filterTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.filterStack addArrangedSubview:btn];
        [buttons addObject:btn];
    }
    self.filterButtons = buttons;
    [self updateFilterAppearance];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.backgroundColor = [AITranslateStyle backgroundColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.separatorColor = [AITranslateStyle hairlineColor];
    self.tableView.allowsMultipleSelectionDuringEditing = YES;
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    UIRefreshControl *refresh = [[UIRefreshControl alloc] init];
    [refresh addTarget:self action:@selector(reloadHistory) forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = refresh;
    [self.view addSubview:self.tableView];

    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.text = @"暂无匹配的翻译记录";
    self.emptyLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    self.emptyLabel.textColor = [AITranslateStyle textTertiaryColor];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.hidden = YES;
    self.emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.emptyLabel];

    self.batchToolbar = [[UIView alloc] init];
    self.batchToolbar.backgroundColor = [AITranslateStyle cardColor];
    self.batchToolbar.hidden = YES;
    self.batchToolbar.layer.shadowColor = UIColor.blackColor.CGColor;
    self.batchToolbar.layer.shadowOpacity = 0.08;
    self.batchToolbar.layer.shadowRadius = 10;
    self.batchToolbar.layer.shadowOffset = CGSizeMake(0, -2);
    self.batchToolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.batchToolbar];

    self.selectAllButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.selectAllButton setTitle:@"全选" forState:UIControlStateNormal];
    [self.selectAllButton setTitleColor:[AITranslateStyle primaryColor] forState:UIControlStateNormal];
    self.selectAllButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [self.selectAllButton addTarget:self action:@selector(selectAllTapped) forControlEvents:UIControlEventTouchUpInside];

    self.batchDeleteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.batchDeleteButton setTitle:@"删除 (0)" forState:UIControlStateNormal];
    [self.batchDeleteButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.batchDeleteButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    self.batchDeleteButton.backgroundColor = [AITranslateStyle dangerColor];
    self.batchDeleteButton.layer.cornerRadius = 18;
    self.batchDeleteButton.contentEdgeInsets = UIEdgeInsetsMake(0, 22, 0, 22);
    [self.batchDeleteButton.heightAnchor constraintEqualToConstant:36].active = YES;
    [self.batchDeleteButton addTarget:self action:@selector(batchDeleteTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *toolbarRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.selectAllButton, [UIView new], self.batchDeleteButton]];
    toolbarRow.axis = UILayoutConstraintAxisHorizontal;
    toolbarRow.alignment = UIStackViewAlignmentCenter;
    toolbarRow.translatesAutoresizingMaskIntoConstraints = NO;
    [self.batchToolbar addSubview:toolbarRow];

    [NSLayoutConstraint activateConstraints:@[
        [self.filterScrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.filterScrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.filterScrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.filterScrollView.heightAnchor constraintEqualToConstant:40],
        [self.filterStack.topAnchor constraintEqualToAnchor:self.filterScrollView.topAnchor constant:4],
        [self.filterStack.leadingAnchor constraintEqualToAnchor:self.filterScrollView.contentLayoutGuide.leadingAnchor constant:16],
        [self.filterStack.trailingAnchor constraintEqualToAnchor:self.filterScrollView.contentLayoutGuide.trailingAnchor constant:-16],
        [self.filterStack.bottomAnchor constraintEqualToAnchor:self.filterScrollView.bottomAnchor constant:-4],

        [self.tableView.topAnchor constraintEqualToAnchor:self.filterScrollView.bottomAnchor constant:4],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.emptyLabel.centerXAnchor constraintEqualToAnchor:self.tableView.centerXAnchor],
        [self.emptyLabel.centerYAnchor constraintEqualToAnchor:self.tableView.centerYAnchor],

        [self.batchToolbar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.batchToolbar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.batchToolbar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [toolbarRow.topAnchor constraintEqualToAnchor:self.batchToolbar.topAnchor constant:12],
        [toolbarRow.leadingAnchor constraintEqualToAnchor:self.batchToolbar.leadingAnchor constant:20],
        [toolbarRow.trailingAnchor constraintEqualToAnchor:self.batchToolbar.trailingAnchor constant:-20],
        [toolbarRow.bottomAnchor constraintEqualToAnchor:self.batchToolbar.safeAreaLayoutGuide.bottomAnchor constant:-10],
    ]];
}

#pragma mark - Filtering

- (void)filterTapped:(UIButton *)sender {
    [AITranslateStyle triggerLightHaptic];
    NSInteger idx = sender.tag;
    switch (idx) {
        case 0:
            self.filteringAll = YES;
            self.selectedFilterRecordType = 0;
            break;
        case 1:
            self.filteringAll = NO;
            self.selectedFilterRecordType = (int)AITranslateRecordTypeText;
            break;
        case 2:
            self.filteringAll = NO;
            self.selectedFilterRecordType = (int)ThingAudioRecordTypeSimultaneousInterpretation;
            break;
        case 3:
            self.filteringAll = NO;
            self.selectedFilterRecordType = (int)ThingAudioRecordTypeFaceToFace;
            break;
        case 4:
            self.filteringAll = NO;
            self.selectedFilterRecordType = (int)ThingAudioRecordTypeCallTranslate;
            break;
        default:
            break;
    }
    [self updateFilterAppearance];
    [self reloadHistory];
}

- (void)updateFilterAppearance {
    NSInteger activeIdx = 0;
    if (!self.filteringAll) {
        if (self.selectedFilterRecordType == (int)AITranslateRecordTypeText) activeIdx = 1;
        else if (self.selectedFilterRecordType == (int)ThingAudioRecordTypeSimultaneousInterpretation) activeIdx = 2;
        else if (self.selectedFilterRecordType == (int)ThingAudioRecordTypeFaceToFace) activeIdx = 3;
        else if (self.selectedFilterRecordType == (int)ThingAudioRecordTypeCallTranslate) activeIdx = 4;
    }
    for (NSUInteger i = 0; i < self.filterButtons.count; i++) {
        UIButton *btn = self.filterButtons[i];
        BOOL active = ((NSInteger)i == activeIdx);
        btn.backgroundColor = active ? [AITranslateStyle primaryColor] : [AITranslateStyle cardColor];
        [btn setTitleColor:active ? UIColor.whiteColor : [AITranslateStyle textSecondaryColor] forState:UIControlStateNormal];
        btn.layer.borderWidth = active ? 0 : (1.0 / UIScreen.mainScreen.scale);
        btn.layer.borderColor = [AITranslateStyle hairlineColor].CGColor;
    }
}

#pragma mark - Loading & Pagination

- (void)reloadHistory {
    self.hasMore = YES;
    [self loadPageWithLastFileId:0 append:NO];
}

- (void)loadMoreIfNeeded {
    if (self.loading || !self.hasMore || self.items.count == 0) return;
    ThingAudioRecordTranslateFile *last = self.items.lastObject;
    [self loadPageWithLastFileId:last.fileId append:YES];
}

- (void)loadPageWithLastFileId:(long long)lastFileId append:(BOOL)append {
    if (self.loading) return;
    self.loading = YES;
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchHistoryWithRecordType:self.filteringAll ? 0 : self.selectedFilterRecordType
                                                         lastFileId:lastFileId
                                                           pageSize:kHistoryPageSize
                                                            success:^(NSArray<ThingAudioRecordTranslateFile *> *list) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.loading = NO;
        [self.tableView.refreshControl endRefreshing];
        if (!append) {
            [self.items removeAllObjects];
        }
        // Client-side filter fallback for recordType filtering when SDK ignores recordType=0 vs specific
        NSArray<ThingAudioRecordTranslateFile *> *filtered = list;
        if (!self.filteringAll) {
            NSMutableArray *tmp = [NSMutableArray array];
            for (ThingAudioRecordTranslateFile *f in list) {
                if ((int)f.recordType == self.selectedFilterRecordType ||
                    (self.selectedFilterRecordType == (int)ThingAudioRecordTypeSimultaneousInterpretation && f.recordType == ThingAudioRecordTypeMeet)) {
                    [tmp addObject:f];
                }
            }
            filtered = tmp;
        }
        [self.items addObjectsFromArray:filtered];
        self.hasMore = (list.count >= kHistoryPageSize);
        self.emptyLabel.hidden = (self.items.count > 0);
        [self.tableView reloadData];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.loading = NO;
        [self.tableView.refreshControl endRefreshing];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"加载翻译历史失败"];
    }];
}

#pragma mark - Multi-select & Batch Delete

- (void)toggleSelectMode {
    self.selectMode = !self.selectMode;
    [self.selectedFileIds removeAllObjects];
    [self.tableView setEditing:self.selectMode animated:YES];
    self.batchToolbar.hidden = !self.selectMode;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, self.selectMode ? 76 : 0, 0);
    [self setupNavBar];
    [self updateBatchToolbar];
}

- (void)selectAllTapped {
    BOOL allSelected = (self.items.count > 0 && self.selectedFileIds.count == self.items.count);
    [self.selectedFileIds removeAllObjects];
    if (!allSelected) {
        for (NSUInteger i = 0; i < self.items.count; i++) {
            [self.selectedFileIds addObject:@(self.items[i].fileId)];
            [self.tableView selectRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)i inSection:0] animated:NO scrollPosition:UITableViewScrollPositionNone];
        }
    } else {
        for (NSUInteger i = 0; i < self.items.count; i++) {
            [self.tableView deselectRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)i inSection:0] animated:NO];
        }
    }
    [self updateBatchToolbar];
}

- (void)updateBatchToolbar {
    NSUInteger count = self.selectedFileIds.count;
    [self.batchDeleteButton setTitle:[NSString stringWithFormat:@"删除 (%lu)", (unsigned long)count] forState:UIControlStateNormal];
    self.batchDeleteButton.enabled = (count > 0);
    self.batchDeleteButton.alpha = count > 0 ? 1.0 : 0.45;
    BOOL allSelected = (self.items.count > 0 && count == self.items.count);
    [self.selectAllButton setTitle:allSelected ? @"取消全选" : @"全选" forState:UIControlStateNormal];
}

- (void)batchDeleteTapped {
    if (self.selectedFileIds.count == 0) return;
    NSArray<NSNumber *> *ids = self.selectedFileIds.allObjects;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"确认删除"
                                                                   message:[NSString stringWithFormat:@"确定删除选中的 %lu 条翻译记录吗？", (unsigned long)ids.count]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        (void)action;
        [[AITranslateService sharedInstance] batchDeleteHistoryWithFileIds:ids success:^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            [AITranslateStyle showToastInView:self.view message:@"已删除"];
            if (self.selectMode) [self toggleSelectMode];
            [self reloadHistory];
        } failure:^(NSError *error) {
            [AITranslateStyle showToastInView:weakSelf.view message:error.localizedDescription ?: @"删除失败"];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)sendFileToNote:(ThingAudioRecordTranslateFile *)file {
    [[AITranslateService sharedInstance] sendTranslationToNoteWithFileId:file.fileId success:^(ThingAudioRecordTranslateFileMoveToNoteResult *result) {
        file.noteFileId = result.fileId;
        [AITranslateStyle showToastInView:self.view message:@"已发送到 AI 笔记"];
        [self.tableView reloadData];
    } failure:^(NSError *error) {
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"发送失败"];
    }];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *rid = @"AITranslateHistoryCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:rid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:rid];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.numberOfLines = 1;
        cell.detailTextLabel.numberOfLines = 2;
        cell.tintColor = [AITranslateStyle primaryColor];
    }
    ThingAudioRecordTranslateFile *file = self.items[indexPath.row];
    UIColor *tint = [AITranslateStyle recordTypeTintColor:file.recordType];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightSemibold];
    cell.imageView.image = [UIImage systemImageNamed:[AITranslateStyle recordTypeSymbolName:file.recordType] withConfiguration:cfg];
    cell.imageView.tintColor = tint;

    NSString *title = file.originalText.length > 0 ? file.originalText : (file.name.length > 0 ? file.name : [AITranslateStyle recordTypeDisplayName:file.recordType]);
    cell.textLabel.text = title;
    cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    cell.textLabel.textColor = [AITranslateStyle textPrimaryColor];

    NSMutableArray<NSString *> *metaParts = [NSMutableArray array];
    [metaParts addObject:[AITranslateStyle recordTypeDisplayName:file.recordType]];
    if (file.duration > 0) [metaParts addObject:[AITranslateStyle formatDurationMilliseconds:file.duration]];
    [metaParts addObject:[NSString stringWithFormat:@"%@→%@",
                          [[AITranslateService sharedInstance] languageNameForCode:file.originalLanguage],
                          [[AITranslateService sharedInstance] languageNameForCode:file.targetLanguage]]];
    if (file.noteFileId > 0) [metaParts addObject:@"已转笔记"];
    NSString *metaLine = [metaParts componentsJoinedByString:@" · "];
    cell.detailTextLabel.text = file.targetText.length > 0 ? [NSString stringWithFormat:@"%@\n%@", file.targetText, metaLine] : metaLine;
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cell.detailTextLabel.textColor = [AITranslateStyle textSecondaryColor];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    ThingAudioRecordTranslateFile *file = self.items[indexPath.row];
    if (self.selectMode) {
        [self.selectedFileIds addObject:@(file.fileId)];
        [self updateBatchToolbar];
        return;
    }
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    AITranslateHistoryDetailViewController *vc = [[AITranslateHistoryDetailViewController alloc] init];
    vc.translateFile = file;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)tableView:(UITableView *)tableView didDeselectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.selectMode) return;
    ThingAudioRecordTranslateFile *file = self.items[indexPath.row];
    [self.selectedFileIds removeObject:@(file.fileId)];
    [self updateBatchToolbar];
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)cell;
    if (indexPath.row >= (NSInteger)self.items.count - 3) {
        [self loadMoreIfNeeded];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.selectMode) return nil;
    ThingAudioRecordTranslateFile *file = self.items[indexPath.row];
    __weak typeof(self) weakSelf = self;

    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"删除" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
        (void)action; (void)sourceView;
        [[AITranslateService sharedInstance] batchDeleteHistoryWithFileIds:@[@(file.fileId)] success:^{
            [weakSelf.items removeObject:file];
            [weakSelf.tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
            weakSelf.emptyLabel.hidden = (weakSelf.items.count > 0);
            completionHandler(YES);
        } failure:^(NSError *error) {
            [AITranslateStyle showToastInView:weakSelf.view message:error.localizedDescription ?: @"删除失败"];
            completionHandler(NO);
        }];
    }];

    NSMutableArray *actions = [NSMutableArray arrayWithObject:del];
    if (file.recordType != AITranslateRecordTypeText && file.noteFileId == 0) {
        UIContextualAction *toNote = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"转笔记" handler:^(UIContextualAction * _Nonnull action, UIView * _Nonnull sourceView, void (^ _Nonnull completionHandler)(BOOL)) {
            (void)action; (void)sourceView;
            [weakSelf sendFileToNote:file];
            completionHandler(YES);
        }];
        toNote.backgroundColor = [AITranslateStyle primaryColor];
        [actions addObject:toNote];
    }
    return [UISwipeActionsConfiguration configurationWithActions:actions];
}

@end

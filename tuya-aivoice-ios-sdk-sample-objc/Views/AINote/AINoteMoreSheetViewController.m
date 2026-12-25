//
//  AINoteMoreSheetViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteMoreSheetViewController.h"

@interface AINoteMoreSheetViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSArray<NSDictionary *> *sections;
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation AINoteMoreSheetViewController

+ (void)presentFromViewController:(UIViewController *)host
                     canTranslate:(BOOL)canTranslate
                   onSelectAction:(void (^)(AINoteMoreAction action))onSelectAction {
    AINoteMoreSheetViewController *vc = [[AINoteMoreSheetViewController alloc] init];
    vc.canTranslate = canTranslate;
    vc.onSelectAction = onSelectAction;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = vc.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[[UISheetPresentationControllerDetent largeDetent]];
            sheet.prefersGrabberVisible = NO;
            sheet.preferredCornerRadius = 24;
        }
    }
    [host presentViewController:vc animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0xF5/255.0 green:0xF6/255.0 blue:0xF8/255.0 alpha:1.0];

    self.sections = @[
        @{
            @"title": @"分享",
            @"items": @[
                @{@"title": @"分享链接", @"icon": @"square.and.arrow.up", @"action": @(AINoteMoreActionShareLink)},
                @{@"title": @"导出", @"icon": @"arrow.up.doc", @"action": @(AINoteMoreActionExport)},
            ],
        },
        @{
            @"title": @"内容管理",
            @"items": @[
                @{@"title": @"移至文件夹", @"icon": @"folder", @"action": @(AINoteMoreActionMoveFolder)},
                @{@"title": @"编辑", @"icon": @"square.and.pencil", @"action": @(AINoteMoreActionEdit)},
                @{@"title": @"查找替换", @"icon": @"magnifyingglass", @"action": @(AINoteMoreActionFindReplace)},
                @{@"title": @"翻译转写", @"icon": @"globe", @"action": @(AINoteMoreActionTranslate), @"muted": @(!self.canTranslate)},
                @{@"title": @"重新转写", @"icon": @"doc.text.magnifyingglass", @"action": @(AINoteMoreActionRetranscribe)},
                @{@"title": @"重新总结", @"icon": @"sparkles", @"action": @(AINoteMoreActionResummarize)},
            ],
        },
        @{
            @"title": @"删除",
            @"items": @[
                @{@"title": @"移除本地音频", @"icon": @"xmark.circle", @"action": @(AINoteMoreActionRemoveLocalAudio), @"danger": @YES},
                @{@"title": @"删除", @"icon": @"trash", @"action": @(AINoteMoreActionDelete), @"danger": @YES},
            ],
        },
    ];

    UIView *header = [[UIView alloc] init];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = @"更多";
    titleLbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    titleLbl.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *xCfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium];
    [closeBtn setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:xCfg] forState:UIControlStateNormal];
    closeBtn.tintColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
    [closeBtn addTarget:self action:@selector(handleClose) forControlEvents:UIControlEventTouchUpInside];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;

    [header addSubview:titleLbl];
    [header addSubview:closeBtn];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF5/255.0 alpha:1.0];
    self.tableView.rowHeight = 52;
    self.tableView.sectionHeaderHeight = 32;
    self.tableView.sectionFooterHeight = 4;
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [header.heightAnchor constraintEqualToConstant:56],

        [titleLbl.centerXAnchor constraintEqualToAnchor:header.centerXAnchor],
        [titleLbl.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],

        [closeBtn.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-12],
        [closeBtn.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [closeBtn.widthAnchor constraintEqualToConstant:40],
        [closeBtn.heightAnchor constraintEqualToConstant:40],

        [self.tableView.topAnchor constraintEqualToAnchor:header.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (void)handleClose {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - UITableViewDataSource / Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *items = self.sections[section][@"items"];
    return (NSInteger)items.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sections[section][@"title"];
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 32;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"MoreActionCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"MoreActionCell"];
        cell.backgroundColor = UIColor.whiteColor;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    NSDictionary *item = self.sections[indexPath.section][@"items"][indexPath.row];
    BOOL isDanger = [item[@"danger"] boolValue];
    BOOL isMuted = [item[@"muted"] boolValue];

    UIColor *tint = isDanger
        ? [UIColor colorWithRed:0xE5/255.0 green:0x39/255.0 blue:0x35/255.0 alpha:1.0]
        : (isMuted ? [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0]
                   : [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0]);

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightRegular];
    cell.imageView.image = [UIImage systemImageNamed:item[@"icon"] withConfiguration:cfg];
    cell.imageView.tintColor = tint;
    cell.textLabel.text = item[@"title"];
    cell.textLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
    cell.textLabel.textColor = tint;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *item = self.sections[indexPath.section][@"items"][indexPath.row];
    AINoteMoreAction action = (AINoteMoreAction)[item[@"action"] integerValue];
    void (^cb)(AINoteMoreAction) = self.onSelectAction;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) { cb(action); }
    }];
}

@end

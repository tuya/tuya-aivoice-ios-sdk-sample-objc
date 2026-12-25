//
//  MainTabBarController.m
//  AIVoiceDemo
//

#import "MainTabBarController.h"
#import "AINativeTheme.h"
#import "AINoteHomeViewController.h"
#import "AITranslateHomeViewController.h"
#import "EmotionChatViewController.h"
#import "MineViewController.h"
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>
#import <ThingSmartBaseKit/ThingSmartUser.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>
#import <ThingModuleManager/ThingModule.h>
#import <ThingSmartBizCore/ThingSmartBizCore.h>

@interface MainTabBarController () <ThingFamilyProtocol>

@property (nonatomic, strong, nullable) ThingSmartHomeModel *currentHome;
@property (nonatomic, strong, nullable) ThingSmartHome *home;

@end

@implementation MainTabBarController

- (void)viewDidLoad {
    [super viewDidLoad];

    [AINativeTheme applyTabBarAppearance:self.tabBar];

    // Tab 1: AI Note
    AINoteHomeViewController *noteVC = [[AINoteHomeViewController alloc] init];
    noteVC.title = @"AI Note";
    UINavigationController *noteNav = [[UINavigationController alloc] initWithRootViewController:noteVC];
    [AINativeTheme applyNavigationBarAppearance:noteNav.navigationBar];
    noteNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"AI Note"
                                                       image:[UIImage systemImageNamed:@"note.text"]
                                               selectedImage:[UIImage systemImageNamed:@"note.text"]];
    noteNav.tabBarItem.tag = 0;

    // Tab 2: AI Translate
    AITranslateHomeViewController *translateVC = [[AITranslateHomeViewController alloc] init];
    translateVC.title = @"AI Translate";
    UINavigationController *translateNav = [[UINavigationController alloc] initWithRootViewController:translateVC];
    [AINativeTheme applyNavigationBarAppearance:translateNav.navigationBar];
    translateNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"AI Translate"
                                                            image:[UIImage systemImageNamed:@"translate"]
                                                    selectedImage:[UIImage systemImageNamed:@"translate"]];
    if (!translateNav.tabBarItem.image) {
        translateNav.tabBarItem.image = [UIImage systemImageNamed:@"globe"];
        translateNav.tabBarItem.selectedImage = [UIImage systemImageNamed:@"globe"];
    }
    translateNav.tabBarItem.tag = 1;

    // Tab 3: AI 心声
    EmotionChatViewController *emotionVC = [[EmotionChatViewController alloc] init];
#if DEBUG
    // 情绪树洞专用测试设备。临时使用已知小程序 ID 排查 token 参数错误。
    EmotionAgentConfiguration *emotionConfiguration = [EmotionAgentConfiguration new];
    emotionConfiguration.deviceId = @"vdevo179327539385299";
    emotionConfiguration.productId = @"bjgihalp";
    emotionConfiguration.ownerId = @"232689934";
    emotionConfiguration.useDeviceIdentity = YES;
    emotionConfiguration.solutionCode = @"pj_1d5cbc108341d000";
    emotionConfiguration.miniProgramId = @"ty4vobytj7zrp9norh";
    emotionVC.agentConfiguration = emotionConfiguration;
#endif
    UINavigationController *emotionNav = [[UINavigationController alloc] initWithRootViewController:emotionVC];
    emotionNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"AI 心声"
                                                          image:[UIImage systemImageNamed:@"bubble.left.and.bubble.right"]
                                                  selectedImage:[UIImage systemImageNamed:@"bubble.left.and.bubble.right.fill"]];
    emotionNav.tabBarItem.tag = 2;

    // Tab 4: 我的
    MineViewController *mineVC = [[MineViewController alloc] init];
    mineVC.title = @"我的";
    UINavigationController *mineNav = [[UINavigationController alloc] initWithRootViewController:mineVC];
    [AINativeTheme applyNavigationBarAppearance:mineNav.navigationBar];
    mineNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"我的"
                                                       image:[UIImage systemImageNamed:@"person"]
                                               selectedImage:[UIImage systemImageNamed:@"person.fill"]];
    mineNav.tabBarItem.tag = 3;

    self.viewControllers = @[noteNav, translateNav, emotionNav, mineNav];

    [self bootstrapCurrentHome];
}

#pragma mark - Home / Family Bootstrap

- (void)bootstrapCurrentHome {
    if (![ThingSmartUser sharedInstance].isLogin) {
        return;
    }
    ThingSmartHomeManager *manager = [ThingSmartHomeManager new];
    __weak typeof(self) weakSelf = self;
    [manager getHomeListWithSuccess:^(NSArray<ThingSmartHomeModel *> *homes) {
        ThingSmartHomeModel *homeModel = homes.firstObject;
        if (!homeModel || homeModel.homeId <= 0) {
            [weakSelf createDefaultHome];
            return;
        }
        weakSelf.currentHome = homeModel;
        weakSelf.home = [ThingSmartHome homeWithHomeId:homeModel.homeId];
        [weakSelf.home getHomeDataWithSuccess:^(ThingSmartHomeModel *homeDetail) {
            weakSelf.currentHome = homeDetail;
            [weakSelf syncCurrentFamilyContext];
        } failure:^(NSError *error) {
            [weakSelf syncCurrentFamilyContext];
        }];
    } failure:^(NSError *error) {
        NSLog(@"[MainTabBar] Failed to load home list: %@", error.localizedDescription);
    }];
}

- (void)createDefaultHome {
    ThingSmartHomeManager *manager = [ThingSmartHomeManager new];
    __weak typeof(self) weakSelf = self;
    [manager addHomeWithName:@"我的家庭"
                     geoName:@"杭州"
                       rooms:@[@"客厅"]
                    latitude:30.27
                   longitude:120.15
                     success:^(long long homeId) {
        [weakSelf bootstrapCurrentHome];
    } failure:^(NSError *error) {
        NSLog(@"[MainTabBar] Failed to create default home: %@", error.localizedDescription);
    }];
}

- (void)syncCurrentFamilyContext {
    long long homeId = self.currentHome.homeId;
    if (homeId <= 0) {
        return;
    }
    id<ThingFamilyProtocol> moduleFamily = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
    if (moduleFamily && [moduleFamily respondsToSelector:@selector(updateCurrentFamilyId:)]) {
        [moduleFamily updateCurrentFamilyId:homeId];
    }
    // Preserve ThingSmartBizCore lookup fallback used by legacy bundles.
    id<ThingFamilyProtocol> existingBizFamily = [[ThingSmartBizCore sharedInstance] serviceOfProtocol:@protocol(ThingFamilyProtocol)];
    if (!existingBizFamily || existingBizFamily == self) {
        [[ThingSmartBizCore sharedInstance] registerService:@protocol(ThingFamilyProtocol) withInstance:self];
    }
}

#pragma mark - ThingFamilyProtocol

- (long long)currentFamilyId {
    return self.currentHome.homeId;
}

@end

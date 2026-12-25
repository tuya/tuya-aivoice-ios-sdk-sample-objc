//
//  AINoteMoreSheetViewController.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity grouped "更多" bottom sheet matching AI Note mini-app:
//  分享 (分享链接 / 导出), 内容管理 (移至文件夹 / 编辑 / 查找替换 / 翻译转写 / 重新转写 / 重新总结),
//  and 删除 (移除本地音频 / 删除).
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, AINoteMoreAction) {
    AINoteMoreActionShareLink = 0,
    AINoteMoreActionExport,
    AINoteMoreActionMoveFolder,
    AINoteMoreActionEdit,
    AINoteMoreActionFindReplace,
    AINoteMoreActionTranslate,
    AINoteMoreActionRetranscribe,
    AINoteMoreActionResummarize,
    AINoteMoreActionRemoveLocalAudio,
    AINoteMoreActionDelete,
};

@interface AINoteMoreSheetViewController : UIViewController

@property (nonatomic, assign) BOOL canTranslate;
@property (nonatomic, copy, nullable) void (^onSelectAction)(AINoteMoreAction action);

+ (void)presentFromViewController:(UIViewController *)host
                     canTranslate:(BOOL)canTranslate
                   onSelectAction:(void (^)(AINoteMoreAction action))onSelectAction;

@end

NS_ASSUME_NONNULL_END

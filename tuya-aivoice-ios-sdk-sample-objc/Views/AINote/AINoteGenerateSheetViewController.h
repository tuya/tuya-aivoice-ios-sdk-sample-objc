//
//  AINoteGenerateSheetViewController.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity 3-step generation & template picker flow matching AI Note mini-app:
//  Step 1: 生成转写与总结 (智能匹配 / 自定义)
//  Step 2: 选择模板 (horizontal template cards + language/speaker/image-text switches)
//  Step 3: 更多模板 (模板推荐 / 我的模板 grouped 2-column grid)
//

#import <UIKit/UIKit.h>
#import <TUniAudioDetectManager/ThingAudioConfigurationModels.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteGenerateOptions : NSObject
@property (nonatomic, assign) BOOL isSmartMatch;
@property (nonatomic, copy, nullable) NSString *templateCode;
@property (nonatomic, copy, nullable) NSString *templateName;
@property (nonatomic, copy, nullable) NSString *summaryLanguage; // nil or @"" = auto
@property (nonatomic, assign) BOOL distinguishSpeaker;
@property (nonatomic, assign) BOOL enableImageTextSummary;
@end

@interface AINoteGenerateSheetViewController : UIViewController

@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateCategory *> *templateCategories;
@property (nonatomic, copy, nullable) void (^onConfirmGenerate)(AINoteGenerateOptions *options);

- (instancetype)initWithInitialTemplateStep:(BOOL)openTemplateStep
                         templateCategories:(NSArray<ThingAudioSummaryTemplateCategory *> *)categories;

+ (void)presentFromViewController:(UIViewController *)host
              initialTemplateStep:(BOOL)openTemplateStep
               templateCategories:(NSArray<ThingAudioSummaryTemplateCategory *> *)categories
                        onConfirm:(void (^)(AINoteGenerateOptions *options))onConfirm;

@end

NS_ASSUME_NONNULL_END

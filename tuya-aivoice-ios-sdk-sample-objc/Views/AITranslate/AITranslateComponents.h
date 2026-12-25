//
//  AITranslateComponents.h
//  AIVoiceDemo
//
//  Shared high-fidelity UI components for AI Translate screens.
//

#import <UIKit/UIKit.h>
#import "AITranslateService.h"

NS_ASSUME_NONNULL_BEGIN

#pragma mark - Language Bar

@interface AITranslateLangBarView : UIView

@property (nonatomic, copy) NSString *sourceCode;
@property (nonatomic, copy) NSString *targetCode;
@property (nonatomic, copy, nullable) void (^onTapSource)(void);
@property (nonatomic, copy, nullable) void (^onTapTarget)(void);
@property (nonatomic, copy, nullable) void (^onSwap)(NSString *newSource, NSString *newTarget);

- (void)updateSourceCode:(NSString *)sourceCode targetCode:(NSString *)targetCode;
- (void)setCompactStyle:(BOOL)compact;

@end

#pragma mark - Mode Hero Card

@interface AITranslateModeCard : UIControl

@property (nonatomic, copy, nullable) NSString *badgeText;

- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                   symbolName:(NSString *)symbolName
                    tintColor:(UIColor *)tintColor
                    badgeText:(nullable NSString *)badgeText;

@end

#pragma mark - Pulsing Recording Indicator

@interface AITranslatePulseIndicator : UIView

@property (nonatomic, assign, getter=isAnimating) BOOL animating;
@property (nonatomic, strong) UIColor *tintColorOverride;

- (void)startAnimating;
- (void)stopAnimating;

@end

#pragma mark - Searchable Language Picker Sheet

@interface AITranslateLanguagePickerViewController : UIViewController

+ (void)presentFrom:(UIViewController *)presenter
              title:(NSString *)title
          languages:(NSArray<AITranslateLanguageOption *> *)languages
       selectedCode:(NSString *)selectedCode
         completion:(void (^)(AITranslateLanguageOption *selected))completion;

@end

NS_ASSUME_NONNULL_END

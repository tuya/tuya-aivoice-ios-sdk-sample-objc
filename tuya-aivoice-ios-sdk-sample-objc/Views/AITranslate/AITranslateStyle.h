//
//  AITranslateStyle.h
//  AIVoiceDemo
//
//  Design tokens and reusable UI helpers matching AITranslate mini-app visual system.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AITranslateStyle : NSObject

#pragma mark - Brand Colors
+ (UIColor *)primaryColor;          // #3678E3
+ (UIColor *)primaryLightColor;     // #6395F6
+ (UIColor *)primaryLighterColor;   // #D6E6FF / dark #1A3A6E
+ (UIColor *)primaryLightestColor;  // #E8EFFF / dark #1A2A4E
+ (UIColor *)primarySoftBgColor;    // rgba(54,120,227,0.10)

#pragma mark - Semantic Colors
+ (UIColor *)successColor;          // #01B05C
+ (UIColor *)warningColor;          // #FFB534
+ (UIColor *)dangerColor;           // #FF4444
+ (UIColor *)dangerSoftBgColor;     // rgba(255,68,68,0.10)
+ (UIColor *)purpleColor;           // #515AFF
+ (UIColor *)orangeAccentColor;     // #FF8A2B

#pragma mark - Neutral Colors
+ (UIColor *)backgroundColor;       // #F6F7FB / dark #000000
+ (UIColor *)cardColor;             // #FFFFFF / dark #1C1C1E
+ (UIColor *)secondaryCardColor;    // #F0F2F5 / dark #2C2C2E
+ (UIColor *)textPrimaryColor;      // rgba(0,0,0,0.9) / dark white 0.92
+ (UIColor *)textSecondaryColor;    // rgba(0,0,0,0.65) / dark white 0.68
+ (UIColor *)textTertiaryColor;     // rgba(0,0,0,0.45) / dark white 0.45
+ (UIColor *)hairlineColor;         // #DCE5F8 / dark white 0.12

#pragma mark - Surface & View Styling
+ (void)applyCardStyle:(UIView *)view cornerRadius:(CGFloat)radius;
+ (void)applyElevatedCardStyle:(UIView *)view cornerRadius:(CGFloat)radius;
+ (void)applyPillStyle:(UIView *)view backgroundColor:(UIColor *)bgColor borderColor:(nullable UIColor *)borderColor;
+ (CAGradientLayer *)primaryGradientLayerWithFrame:(CGRect)frame;
+ (CAGradientLayer *)softBlueCardGradientLayerWithFrame:(CGRect)frame;

#pragma mark - Utilities
+ (NSString *)formatDurationMilliseconds:(long)durationMs;
+ (NSString *)formatTimestampSeconds:(long long)timestampSec;
+ (nullable UIImage *)generateQRCodeImageFromString:(NSString *)string size:(CGFloat)size;
+ (void)showToastInView:(UIView *)view message:(NSString *)message;
+ (void)triggerLightHaptic;
+ (void)triggerMediumHaptic;
+ (NSString *)recordTypeDisplayName:(NSUInteger)recordType;
+ (NSString *)recordTypeSymbolName:(NSUInteger)recordType;
+ (UIColor *)recordTypeTintColor:(NSUInteger)recordType;

@end

NS_ASSUME_NONNULL_END

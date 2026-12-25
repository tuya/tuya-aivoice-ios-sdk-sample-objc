//
//  AINativeTheme.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Shared Native UI design tokens and reusable styling helpers matching the
//  AINote / AITranslate visual language.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Standard spacing scale (pt).
typedef NS_ENUM(NSInteger, AINativeSpacing) {
    AINativeSpacingXS = 4,
    AINativeSpacingSM = 8,
    AINativeSpacingMD = 12,
    AINativeSpacingLG = 16,
    AINativeSpacingXL = 20,
    AINativeSpacingXXL = 24,
};

/// Standard corner radius scale (pt).
typedef NS_ENUM(NSInteger, AINativeRadius) {
    AINativeRadiusSM = 8,
    AINativeRadiusMD = 12,
    AINativeRadiusLG = 16,
    AINativeRadiusXL = 20,
    AINativeRadiusSheet = 24,
};

/// Button style variants for pill/rounded CTAs.
typedef NS_ENUM(NSInteger, AINativeButtonStyle) {
    AINativeButtonStylePrimary = 0,
    AINativeButtonStyleSecondary,
    AINativeButtonStyleTint,
    AINativeButtonStyleDestructive,
    AINativeButtonStyleGhost,
};

@interface AINativeTheme : NSObject

#pragma mark - Colors (Light/Dark Adaptive)

/// Main page backdrop (#F5F7FA light / #0D0F14 dark).
+ (UIColor *)pageBackgroundColor;
/// Elevated card surface (#FFFFFF light / #1A1D24 dark).
+ (UIColor *)cardBackgroundColor;
/// Secondary subtle fill surface (#F0F2F7 light / #252932 dark).
+ (UIColor *)subtleSurfaceColor;
/// Pressed/hover overlay fill.
+ (UIColor *)pressedSurfaceColor;

/// Primary brand blue (#2A7EFC).
+ (UIColor *)primaryColor;
/// Secondary lighter brand blue (#5B9BFF / #92BAFF).
+ (UIColor *)primaryLightColor;
/// Soft tinted brand blue fill (10% alpha).
+ (UIColor *)primaryTintColor;

/// Secondary accent teal for Translate / active flows (#0FA98E).
+ (UIColor *)accentTealColor;
/// Soft teal tint fill.
+ (UIColor *)accentTealTintColor;

/// Semantic colors.
+ (UIColor *)successColor;
+ (UIColor *)warningColor;
+ (UIColor *)dangerColor;
+ (UIColor *)dangerTintColor;

/// Text hierarchy.
+ (UIColor *)textPrimaryColor;
+ (UIColor *)textSecondaryColor;
+ (UIColor *)textTertiaryColor;
+ (UIColor *)textDisabledColor;
+ (UIColor *)arrowColor;

/// Separators & subtle borders.
+ (UIColor *)hairlineColor;
+ (UIColor *)borderColor;

/// Signature benefit card gradient colors (#2A7EFC -> #92BAFF).
+ (NSArray<UIColor *> *)benefitGradientColors;
/// Secondary dark-blue hero gradient (#1E5BF2 -> #4D94FF).
+ (NSArray<UIColor *> *)noteHeroGradientColors;
/// Teal-green hero gradient for AI Translate (#0DA68D -> #38C9A9).
+ (NSArray<UIColor *> *)translateHeroGradientColors;

#pragma mark - Typography

+ (UIFont *)displayFont;          // 28 Bold
+ (UIFont *)largeTitleFont;       // 24 Bold
+ (UIFont *)titleFont;            // 20 Semibold
+ (UIFont *)sectionTitleFont;     // 17 Semibold
+ (UIFont *)cardTitleFont;        // 16 Semibold
+ (UIFont *)bodyFont;             // 15 Regular
+ (UIFont *)bodyMediumFont;       // 15 Medium
+ (UIFont *)calloutFont;          // 14 Regular
+ (UIFont *)captionFont;          // 12 Regular
+ (UIFont *)captionMediumFont;    // 12 Medium
+ (UIFont *)badgeFont;            // 11 Semibold
+ (UIFont *)numericFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;

#pragma mark - Styling Helpers

/// Applies standard rounded card surface with optional subtle shadow.
+ (void)styleCardView:(UIView *)view cornerRadius:(CGFloat)cornerRadius elevated:(BOOL)elevated;

/// Applies a diagonal CAGradientLayer to a container view. Call again on layoutSubviews if bounds change.
+ (CAGradientLayer *)applyGradientToView:(UIView *)view
                                  colors:(NSArray<UIColor *> *)colors
                              startPoint:(CGPoint)startPoint
                                endPoint:(CGPoint)endPoint
                            cornerRadius:(CGFloat)cornerRadius;

/// Creates a styled pill button.
+ (UIButton *)pillButtonWithTitle:(NSString *)title
                        iconName:(nullable NSString *)systemIconName
                           style:(AINativeButtonStyle)style
                          height:(CGFloat)height;

/// Applies pill button styling to an existing button.
+ (void)stylePillButton:(UIButton *)button style:(AINativeButtonStyle)style height:(CGFloat)height;

/// Creates a compact rounded status badge/chip label wrapped in a container view.
+ (UIView *)badgeViewWithText:(NSString *)text
                    textColor:(UIColor *)textColor
              backgroundColor:(UIColor *)backgroundColor;

/// Creates a clean section header label with AINote-style padding.
+ (UIView *)sectionHeaderViewWithTitle:(NSString *)title;

/// Presents a sleek modal bottom sheet wrapping the given content view controller.
+ (void)presentBottomSheet:(UIViewController *)contentVC
        fromViewController:(UIViewController *)presenter
            detentHeight:(CGFloat)height;

/// Formats byte count into human-readable KB / MB / GB string.
+ (NSString *)formattedByteSize:(unsigned long long)bytes;

/// Formats seconds into mm:ss or hh:mm:ss.
+ (NSString *)formattedDuration:(NSTimeInterval)seconds;

/// Configures a clean white opaque UITabBarAppearance matching the theme.
+ (void)applyTabBarAppearance:(UITabBar *)tabBar;

/// Configures a clean UINavigationBarAppearance matching the theme.
+ (void)applyNavigationBarAppearance:(UINavigationBar *)navigationBar;

@end

NS_ASSUME_NONNULL_END

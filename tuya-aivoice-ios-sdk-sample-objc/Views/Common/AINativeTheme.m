//
//  AINativeTheme.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINativeTheme.h"

static UIColor *AINativeDynamicColor(UIColor *light, UIColor *dark) {
    if (@available(iOS 13.0, *)) {
        return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
            return (traits.userInterfaceStyle == UIUserInterfaceStyleDark) ? dark : light;
        }];
    }
    return light;
}

static UIColor *AINativeRGB(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

static NSString * const kAINativeGradientLayerName = @"AINativeThemeGradientLayer";

@implementation AINativeTheme

#pragma mark - Colors

+ (UIColor *)pageBackgroundColor {
    return AINativeDynamicColor(AINativeRGB(245, 247, 250, 1.0), AINativeRGB(13, 15, 20, 1.0));
}

+ (UIColor *)cardBackgroundColor {
    return AINativeDynamicColor(UIColor.whiteColor, AINativeRGB(26, 29, 36, 1.0));
}

+ (UIColor *)subtleSurfaceColor {
    return AINativeDynamicColor(AINativeRGB(240, 242, 247, 1.0), AINativeRGB(37, 41, 50, 1.0));
}

+ (UIColor *)pressedSurfaceColor {
    return AINativeDynamicColor(AINativeRGB(232, 236, 244, 1.0), AINativeRGB(48, 53, 64, 1.0));
}

+ (UIColor *)primaryColor {
    return AINativeRGB(42, 126, 252, 1.0); // #2A7EFC
}

+ (UIColor *)primaryLightColor {
    return AINativeRGB(146, 186, 255, 1.0); // #92BAFF
}

+ (UIColor *)primaryTintColor {
    return AINativeDynamicColor(AINativeRGB(42, 126, 252, 0.10), AINativeRGB(77, 148, 255, 0.18));
}

+ (UIColor *)accentTealColor {
    return AINativeRGB(15, 169, 142, 1.0); // #0FA98E
}

+ (UIColor *)accentTealTintColor {
    return AINativeDynamicColor(AINativeRGB(15, 169, 142, 0.10), AINativeRGB(56, 201, 169, 0.18));
}

+ (UIColor *)successColor {
    return AINativeRGB(30, 168, 97, 1.0);
}

+ (UIColor *)warningColor {
    return AINativeRGB(245, 158, 11, 1.0);
}

+ (UIColor *)dangerColor {
    return AINativeRGB(240, 76, 76, 1.0); // #F04C4C
}

+ (UIColor *)dangerTintColor {
    return AINativeDynamicColor(AINativeRGB(240, 76, 76, 0.10), AINativeRGB(240, 76, 76, 0.18));
}

+ (UIColor *)textPrimaryColor {
    return AINativeDynamicColor(AINativeRGB(24, 28, 36, 1.0), AINativeRGB(242, 244, 248, 1.0));
}

+ (UIColor *)textSecondaryColor {
    return AINativeDynamicColor(AINativeRGB(98, 107, 122, 1.0), AINativeRGB(168, 176, 192, 1.0));
}

+ (UIColor *)textTertiaryColor {
    return AINativeDynamicColor(AINativeRGB(140, 148, 162, 1.0), AINativeRGB(122, 130, 145, 1.0));
}

+ (UIColor *)textDisabledColor {
    return AINativeDynamicColor(AINativeRGB(186, 192, 202, 1.0), AINativeRGB(82, 88, 100, 1.0));
}

+ (UIColor *)arrowColor {
    return AINativeDynamicColor(AINativeRGB(180, 186, 198, 1.0), AINativeRGB(110, 118, 132, 1.0));
}

+ (UIColor *)hairlineColor {
    return AINativeDynamicColor(AINativeRGB(234, 237, 242, 1.0), AINativeRGB(42, 46, 56, 1.0));
}

+ (UIColor *)borderColor {
    return AINativeDynamicColor(AINativeRGB(224, 229, 236, 1.0), AINativeRGB(50, 56, 68, 1.0));
}

+ (NSArray<UIColor *> *)benefitGradientColors {
    return @[AINativeRGB(42, 126, 252, 1.0), AINativeRGB(146, 186, 255, 1.0)];
}

+ (NSArray<UIColor *> *)noteHeroGradientColors {
    return @[AINativeRGB(30, 91, 242, 1.0), AINativeRGB(77, 148, 255, 1.0)];
}

+ (NSArray<UIColor *> *)translateHeroGradientColors {
    return @[AINativeRGB(13, 166, 141, 1.0), AINativeRGB(56, 201, 169, 1.0)];
}

#pragma mark - Typography

+ (UIFont *)displayFont {
    return [UIFont systemFontOfSize:28 weight:UIFontWeightBold];
}

+ (UIFont *)largeTitleFont {
    return [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
}

+ (UIFont *)titleFont {
    return [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
}

+ (UIFont *)sectionTitleFont {
    return [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
}

+ (UIFont *)cardTitleFont {
    return [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
}

+ (UIFont *)bodyFont {
    return [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
}

+ (UIFont *)bodyMediumFont {
    return [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
}

+ (UIFont *)calloutFont {
    return [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
}

+ (UIFont *)captionFont {
    return [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
}

+ (UIFont *)captionMediumFont {
    return [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
}

+ (UIFont *)badgeFont {
    return [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
}

+ (UIFont *)numericFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    return [UIFont monospacedDigitSystemFontOfSize:size weight:weight];
}

#pragma mark - Styling Helpers

+ (void)styleCardView:(UIView *)view cornerRadius:(CGFloat)cornerRadius elevated:(BOOL)elevated {
    view.backgroundColor = [self cardBackgroundColor];
    view.layer.cornerRadius = cornerRadius;
    if (elevated) {
        view.layer.masksToBounds = NO;
        view.layer.shadowColor = [UIColor colorWithWhite:0 alpha:1.0].CGColor;
        view.layer.shadowOffset = CGSizeMake(0, 4);
        view.layer.shadowRadius = 12;
        view.layer.shadowOpacity = 0.05;
    } else {
        view.layer.masksToBounds = YES;
        view.layer.shadowOpacity = 0.0;
    }
}

+ (CAGradientLayer *)applyGradientToView:(UIView *)view
                                  colors:(NSArray<UIColor *> *)colors
                              startPoint:(CGPoint)startPoint
                                endPoint:(CGPoint)endPoint
                            cornerRadius:(CGFloat)cornerRadius {
    CAGradientLayer *gradient = nil;
    for (CALayer *sublayer in view.layer.sublayers) {
        if ([sublayer.name isEqualToString:kAINativeGradientLayerName] && [sublayer isKindOfClass:[CAGradientLayer class]]) {
            gradient = (CAGradientLayer *)sublayer;
            break;
        }
    }
    if (!gradient) {
        gradient = [CAGradientLayer layer];
        gradient.name = kAINativeGradientLayerName;
        [view.layer insertSublayer:gradient atIndex:0];
    }
    NSMutableArray *cgColors = [NSMutableArray arrayWithCapacity:colors.count];
    for (UIColor *c in colors) {
        [cgColors addObject:(__bridge id)c.CGColor];
    }
    gradient.colors = cgColors;
    gradient.startPoint = startPoint;
    gradient.endPoint = endPoint;
    gradient.cornerRadius = cornerRadius;
    gradient.frame = view.bounds;
    return gradient;
}

+ (UIButton *)pillButtonWithTitle:(NSString *)title
                        iconName:(nullable NSString *)systemIconName
                           style:(AINativeButtonStyle)style
                          height:(CGFloat)height {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setTitle:title forState:UIControlStateNormal];
    if (systemIconName.length > 0) {
        UIImageSymbolConfiguration *symConfig = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
        UIImage *img = [UIImage systemImageNamed:systemIconName withConfiguration:symConfig];
        [button setImage:img forState:UIControlStateNormal];
        button.imageEdgeInsets = UIEdgeInsetsMake(0, -4, 0, 4);
        button.titleEdgeInsets = UIEdgeInsetsMake(0, 4, 0, -4);
    }
    [self stylePillButton:button style:style height:height];
    [button.heightAnchor constraintEqualToConstant:height].active = YES;
    return button;
}

+ (void)stylePillButton:(UIButton *)button style:(AINativeButtonStyle)style height:(CGFloat)height {
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    button.layer.cornerRadius = height * 0.5;
    button.layer.masksToBounds = YES;
    button.layer.borderWidth = 0;
    button.contentEdgeInsets = UIEdgeInsetsMake(0, 18, 0, 18);

    switch (style) {
        case AINativeButtonStylePrimary:
            button.backgroundColor = [self primaryColor];
            [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
            button.tintColor = UIColor.whiteColor;
            break;
        case AINativeButtonStyleSecondary:
            button.backgroundColor = [self subtleSurfaceColor];
            [button setTitleColor:[self textPrimaryColor] forState:UIControlStateNormal];
            button.tintColor = [self textPrimaryColor];
            break;
        case AINativeButtonStyleTint:
            button.backgroundColor = [self primaryTintColor];
            [button setTitleColor:[self primaryColor] forState:UIControlStateNormal];
            button.tintColor = [self primaryColor];
            break;
        case AINativeButtonStyleDestructive:
            button.backgroundColor = [self dangerTintColor];
            [button setTitleColor:[self dangerColor] forState:UIControlStateNormal];
            button.tintColor = [self dangerColor];
            break;
        case AINativeButtonStyleGhost:
            button.backgroundColor = UIColor.clearColor;
            button.layer.borderWidth = 1.0;
            button.layer.borderColor = [self borderColor].CGColor;
            [button setTitleColor:[self textPrimaryColor] forState:UIControlStateNormal];
            button.tintColor = [self textPrimaryColor];
            break;
    }
}

+ (UIView *)badgeViewWithText:(NSString *)text
                    textColor:(UIColor *)textColor
              backgroundColor:(UIColor *)backgroundColor {
    UIView *container = [[UIView alloc] init];
    container.translatesAutoresizingMaskIntoConstraints = NO;
    container.backgroundColor = backgroundColor;
    container.layer.cornerRadius = 10;
    container.layer.masksToBounds = YES;

    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = [self badgeFont];
    label.textColor = textColor;
    label.textAlignment = NSTextAlignmentCenter;
    [container addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:container.topAnchor constant:3],
        [label.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-3],
        [label.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:8],
        [label.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-8],
    ]];
    return container;
}

+ (UIView *)sectionHeaderViewWithTitle:(NSString *)title {
    UIView *container = [[UIView alloc] init];
    container.backgroundColor = UIColor.clearColor;

    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = title;
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    label.textColor = [self textSecondaryColor];
    [container addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:4],
        [label.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-4],
        [label.topAnchor constraintEqualToAnchor:container.topAnchor constant:12],
        [label.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-6],
    ]];
    return container;
}

+ (void)presentBottomSheet:(UIViewController *)contentVC
        fromViewController:(UIViewController *)presenter
            detentHeight:(CGFloat)height {
    contentVC.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = contentVC.sheetPresentationController;
        if (sheet) {
            if (@available(iOS 16.0, *)) {
                UISheetPresentationControllerDetent *customDetent = [UISheetPresentationControllerDetent customDetentWithIdentifier:@"AINativeCustomDetent" resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> _Nonnull context) {
                    return MIN(height, context.maximumDetentValue);
                }];
                sheet.detents = @[customDetent, [UISheetPresentationControllerDetent largeDetent]];
            } else {
                sheet.detents = @[[UISheetPresentationControllerDetent mediumDetent], [UISheetPresentationControllerDetent largeDetent]];
            }
            sheet.prefersGrabberVisible = YES;
            sheet.preferredCornerRadius = AINativeRadiusSheet;
        }
    }
    [presenter presentViewController:contentVC animated:YES completion:nil];
}

+ (NSString *)formattedByteSize:(unsigned long long)bytes {
    if (bytes < 1024) {
        return [NSString stringWithFormat:@"%llu B", bytes];
    } else if (bytes < 1024 * 1024) {
        return [NSString stringWithFormat:@"%.0f KB", (double)bytes / 1024.0];
    } else if (bytes < 1024ULL * 1024ULL * 1024ULL) {
        return [NSString stringWithFormat:@"%.1f MB", (double)bytes / (1024.0 * 1024.0)];
    }
    return [NSString stringWithFormat:@"%.2f GB", (double)bytes / (1024.0 * 1024.0 * 1024.0)];
}

+ (NSString *)formattedDuration:(NSTimeInterval)seconds {
    if (seconds < 0) {
        seconds = 0;
    }
    NSInteger total = (NSInteger)llround(seconds);
    NSInteger hours = total / 3600;
    NSInteger minutes = (total % 3600) / 60;
    NSInteger secs = total % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%02ld:%02ld:%02ld", (long)hours, (long)minutes, (long)secs];
    }
    return [NSString stringWithFormat:@"%02ld:%02ld", (long)minutes, (long)secs];
}

+ (void)applyTabBarAppearance:(UITabBar *)tabBar {
    if (@available(iOS 13.0, *)) {
        UITabBarAppearance *appearance = [[UITabBarAppearance alloc] init];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = [self cardBackgroundColor];
        appearance.shadowColor = [self hairlineColor];

        NSDictionary *normalAttrs = @{NSForegroundColorAttributeName: [self textTertiaryColor], NSFontAttributeName: [UIFont systemFontOfSize:10 weight:UIFontWeightMedium]};
        NSDictionary *selectedAttrs = @{NSForegroundColorAttributeName: [self primaryColor], NSFontAttributeName: [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold]};

        appearance.stackedLayoutAppearance.normal.iconColor = [self textTertiaryColor];
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = normalAttrs;
        appearance.stackedLayoutAppearance.selected.iconColor = [self primaryColor];
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = selectedAttrs;

        tabBar.standardAppearance = appearance;
        if (@available(iOS 15.0, *)) {
            tabBar.scrollEdgeAppearance = appearance;
        }
    }
    tabBar.tintColor = [self primaryColor];
    tabBar.unselectedItemTintColor = [self textTertiaryColor];
}

+ (void)applyNavigationBarAppearance:(UINavigationBar *)navigationBar {
    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = [self pageBackgroundColor];
        appearance.shadowColor = UIColor.clearColor;
        appearance.titleTextAttributes = @{
            NSForegroundColorAttributeName: [self textPrimaryColor],
            NSFontAttributeName: [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold],
        };
        appearance.largeTitleTextAttributes = @{
            NSForegroundColorAttributeName: [self textPrimaryColor],
            NSFontAttributeName: [UIFont systemFontOfSize:28 weight:UIFontWeightBold],
        };
        navigationBar.standardAppearance = appearance;
        navigationBar.scrollEdgeAppearance = appearance;
        if (@available(iOS 15.0, *)) {
            navigationBar.compactAppearance = appearance;
            navigationBar.compactScrollEdgeAppearance = appearance;
        }
    }
    navigationBar.tintColor = [self primaryColor];
}

@end

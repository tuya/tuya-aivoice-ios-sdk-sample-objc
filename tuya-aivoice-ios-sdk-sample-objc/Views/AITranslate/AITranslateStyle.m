//
//  AITranslateStyle.m
//  AIVoiceDemo
//

#import "AITranslateStyle.h"
#import <CoreImage/CoreImage.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

static UIColor *AITDynamicColor(UIColor *light, UIColor *dark) {
    return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
    }];
}

static UIColor *AITRGBA(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

@implementation AITranslateStyle

#pragma mark - Brand Colors

+ (UIColor *)primaryColor {
    return AITRGBA(0x36, 0x78, 0xE3, 1.0);
}

+ (UIColor *)primaryLightColor {
    return AITRGBA(0x63, 0x95, 0xF6, 1.0);
}

+ (UIColor *)primaryLighterColor {
    return AITDynamicColor(AITRGBA(0xD6, 0xE6, 0xFF, 1.0), AITRGBA(0x1A, 0x3A, 0x6E, 1.0));
}

+ (UIColor *)primaryLightestColor {
    return AITDynamicColor(AITRGBA(0xE8, 0xEF, 0xFF, 1.0), AITRGBA(0x1A, 0x2A, 0x4E, 1.0));
}

+ (UIColor *)primarySoftBgColor {
    return AITRGBA(0x36, 0x78, 0xE3, 0.10);
}

#pragma mark - Semantic Colors

+ (UIColor *)successColor {
    return AITRGBA(0x01, 0xB0, 0x5C, 1.0);
}

+ (UIColor *)warningColor {
    return AITRGBA(0xFF, 0xB5, 0x34, 1.0);
}

+ (UIColor *)dangerColor {
    return AITRGBA(0xFF, 0x44, 0x44, 1.0);
}

+ (UIColor *)dangerSoftBgColor {
    return AITRGBA(0xFF, 0x44, 0x44, 0.10);
}

+ (UIColor *)purpleColor {
    return AITRGBA(0x51, 0x5A, 0xFF, 1.0);
}

+ (UIColor *)orangeAccentColor {
    return AITRGBA(0xFF, 0x8A, 0x2B, 1.0);
}

#pragma mark - Neutral Colors

+ (UIColor *)backgroundColor {
    return AITDynamicColor(AITRGBA(0xF6, 0xF7, 0xFB, 1.0), UIColor.systemBackgroundColor);
}

+ (UIColor *)cardColor {
    return AITDynamicColor(UIColor.whiteColor, UIColor.secondarySystemBackgroundColor);
}

+ (UIColor *)secondaryCardColor {
    return AITDynamicColor(AITRGBA(0xF0, 0xF2, 0xF5, 1.0), UIColor.tertiarySystemBackgroundColor);
}

+ (UIColor *)textPrimaryColor {
    return AITDynamicColor(AITRGBA(0x00, 0x00, 0x00, 0.90), AITRGBA(0xFF, 0xFF, 0xFF, 0.92));
}

+ (UIColor *)textSecondaryColor {
    return AITDynamicColor(AITRGBA(0x00, 0x00, 0x00, 0.65), AITRGBA(0xFF, 0xFF, 0xFF, 0.68));
}

+ (UIColor *)textTertiaryColor {
    return AITDynamicColor(AITRGBA(0x00, 0x00, 0x00, 0.45), AITRGBA(0xFF, 0xFF, 0xFF, 0.45));
}

+ (UIColor *)hairlineColor {
    return AITDynamicColor(AITRGBA(0xDC, 0xE5, 0xF8, 1.0), AITRGBA(0xFF, 0xFF, 0xFF, 0.12));
}

#pragma mark - Surface & View Styling

+ (void)applyCardStyle:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self cardColor];
    view.layer.cornerRadius = radius;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    view.layer.shadowColor = UIColor.blackColor.CGColor;
    view.layer.shadowOpacity = 0.04;
    view.layer.shadowRadius = 10.0;
    view.layer.shadowOffset = CGSizeMake(0, 3);
}

+ (void)applyElevatedCardStyle:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self cardColor];
    view.layer.cornerRadius = radius;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    view.layer.shadowColor = [self primaryColor].CGColor;
    view.layer.shadowOpacity = 0.10;
    view.layer.shadowRadius = 16.0;
    view.layer.shadowOffset = CGSizeMake(0, 6);
}

+ (void)applyPillStyle:(UIView *)view backgroundColor:(UIColor *)bgColor borderColor:(nullable UIColor *)borderColor {
    view.backgroundColor = bgColor;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    if (borderColor) {
        view.layer.borderColor = borderColor.CGColor;
        view.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale;
    } else {
        view.layer.borderWidth = 0;
    }
}

+ (CAGradientLayer *)primaryGradientLayerWithFrame:(CGRect)frame {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = frame;
    layer.colors = @[
        (id)AITRGBA(0x28, 0x6B, 0xD8, 1.0).CGColor,
        (id)AITRGBA(0x60, 0x93, 0xE5, 1.0).CGColor,
    ];
    layer.startPoint = CGPointMake(0.0, 0.5);
    layer.endPoint = CGPointMake(1.0, 0.5);
    return layer;
}

+ (CAGradientLayer *)softBlueCardGradientLayerWithFrame:(CGRect)frame {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = frame;
    layer.colors = @[
        (id)[AITDynamicColor(AITRGBA(0xEA, 0xF2, 0xFF, 1.0), AITRGBA(0x16, 0x24, 0x3D, 1.0)) CGColor],
        (id)[AITDynamicColor(UIColor.whiteColor, UIColor.secondarySystemBackgroundColor) CGColor],
    ];
    layer.startPoint = CGPointMake(0.0, 0.0);
    layer.endPoint = CGPointMake(0.0, 0.55);
    return layer;
}

#pragma mark - Utilities

+ (NSString *)formatDurationMilliseconds:(long)durationMs {
    long totalSeconds = MAX(0, durationMs / 1000);
    long hours = totalSeconds / 3600;
    long minutes = (totalSeconds % 3600) / 60;
    long seconds = totalSeconds % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%02ld:%02ld:%02ld", hours, minutes, seconds];
    }
    return [NSString stringWithFormat:@"%02ld:%02ld", minutes, seconds];
}

+ (NSString *)formatTimestampSeconds:(long long)timestampSec {
    if (timestampSec <= 0) {
        return @"";
    }
    NSTimeInterval seconds = timestampSec > 10000000000LL ? (timestampSec / 1000.0) : (double)timestampSec;
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:seconds];
    static NSDateFormatter *todayFormatter = nil;
    static NSDateFormatter *fullFormatter = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        todayFormatter = [[NSDateFormatter alloc] init];
        todayFormatter.dateFormat = @"HH:mm";
        fullFormatter = [[NSDateFormatter alloc] init];
        fullFormatter.dateFormat = @"MM-dd HH:mm";
    });
    if ([[NSCalendar currentCalendar] isDateInToday:date]) {
        return [NSString stringWithFormat:@"今天 %@", [todayFormatter stringFromDate:date]];
    }
    if ([[NSCalendar currentCalendar] isDateInYesterday:date]) {
        return [NSString stringWithFormat:@"昨天 %@", [todayFormatter stringFromDate:date]];
    }
    return [fullFormatter stringFromDate:date];
}

+ (nullable UIImage *)generateQRCodeImageFromString:(NSString *)string size:(CGFloat)size {
    if (string.length == 0 || size <= 0) {
        return nil;
    }
    NSData *data = [string dataUsingEncoding:NSUTF8StringEncoding];
    CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [filter setValue:data forKey:@"inputMessage"];
    [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *outputImage = filter.outputImage;
    if (!outputImage) {
        return nil;
    }
    CGFloat extentWidth = CGRectGetWidth(outputImage.extent);
    CGFloat scale = extentWidth > 0 ? (size * UIScreen.mainScreen.scale) / extentWidth : 10.0;
    CIImage *scaledImage = [outputImage imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)];
    CIContext *context = [CIContext contextWithOptions:nil];
    CGImageRef cgImage = [context createCGImage:scaledImage fromRect:scaledImage.extent];
    if (!cgImage) {
        return nil;
    }
    UIImage *qrImage = [UIImage imageWithCGImage:cgImage scale:UIScreen.mainScreen.scale orientation:UIImageOrientationUp];
    CGImageRelease(cgImage);
    return qrImage;
}

+ (void)showToastInView:(UIView *)view message:(NSString *)message {
    if (!view || message.length == 0) {
        return;
    }
    UILabel *toast = [[UILabel alloc] init];
    toast.text = message;
    toast.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    toast.textColor = UIColor.whiteColor;
    toast.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.86];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.numberOfLines = 2;
    toast.layer.cornerRadius = 18;
    toast.clipsToBounds = YES;
    toast.alpha = 0.0;
    toast.translatesAutoresizingMaskIntoConstraints = NO;
    [view addSubview:toast];

    UILabel *sizingLabel = toast;
    CGSize fit = [sizingLabel sizeThatFits:CGSizeMake(view.bounds.size.width - 80, 100)];
    CGFloat width = MIN(view.bounds.size.width - 48, MAX(100, fit.width + 32));
    CGFloat height = MAX(36, fit.height + 16);

    [NSLayoutConstraint activateConstraints:@[
        [toast.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [toast.bottomAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.bottomAnchor constant:-72],
        [toast.widthAnchor constraintEqualToConstant:width],
        [toast.heightAnchor constraintGreaterThanOrEqualToConstant:height],
    ]];

    [UIView animateWithDuration:0.22 animations:^{
        toast.alpha = 1.0;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.25 animations:^{
                toast.alpha = 0.0;
            } completion:^(BOOL done) {
                [toast removeFromSuperview];
            }];
        });
    }];
}

+ (void)triggerLightHaptic {
    UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gen impactOccurred];
}

+ (void)triggerMediumHaptic {
    UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [gen impactOccurred];
}

+ (NSString *)recordTypeDisplayName:(NSUInteger)recordType {
    switch (recordType) {
        case ThingAudioRecordTypeCall:
            return @"通话录音";
        case ThingAudioRecordTypeMeet:
        case ThingAudioRecordTypeSimultaneousInterpretation:
            return @"同声传译";
        case ThingAudioRecordTypeFaceToFace:
            return @"面对面翻译";
        case ThingAudioRecordTypePhoneAndBluetoothBudsMode:
            return @"手机耳机";
        case ThingAudioRecordTypeCallTranslate:
            return @"通话翻译";
        case 4: // Text translation record type in AITranslate mini-app
            return @"文本翻译";
        default:
            return @"翻译记录";
    }
}

+ (NSString *)recordTypeSymbolName:(NSUInteger)recordType {
    switch (recordType) {
        case ThingAudioRecordTypeMeet:
        case ThingAudioRecordTypeSimultaneousInterpretation:
            return @"waveform.and.mic";
        case ThingAudioRecordTypeFaceToFace:
            return @"person.2.wave.2.fill";
        case ThingAudioRecordTypePhoneAndBluetoothBudsMode:
            return @"airpodspro";
        case ThingAudioRecordTypeCall:
        case ThingAudioRecordTypeCallTranslate:
            return @"phone.badge.waveform.fill";
        case 4:
            return @"textformat.abc";
        default:
            return @"globe";
    }
}

+ (UIColor *)recordTypeTintColor:(NSUInteger)recordType {
    switch (recordType) {
        case ThingAudioRecordTypeMeet:
        case ThingAudioRecordTypeSimultaneousInterpretation:
            return [self primaryColor];
        case ThingAudioRecordTypeFaceToFace:
            return [self successColor];
        case ThingAudioRecordTypeCall:
        case ThingAudioRecordTypeCallTranslate:
            return [self purpleColor];
        case 4:
            return [self orangeAccentColor];
        default:
            return [self primaryLightColor];
    }
}

@end

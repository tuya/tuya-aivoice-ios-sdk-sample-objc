//
//  AINoteTheme.m
//  tuya-aivoice-ios-sdk-sample-objc
//

#import "AINoteTheme.h"

static UIColor *ANColorHex(NSUInteger hex, CGFloat alpha) {
    CGFloat r = ((hex >> 16) & 0xFF) / 255.0;
    CGFloat g = ((hex >> 8) & 0xFF) / 255.0;
    CGFloat b = (hex & 0xFF) / 255.0;
    return [UIColor colorWithRed:r green:g blue:b alpha:alpha];
}

@implementation AINoteTheme

#pragma mark - Colors

+ (UIColor *)primaryColor { return ANColorHex(0x3678E3, 1.0); }
+ (UIColor *)primaryDarkColor { return ANColorHex(0x286BD8, 1.0); }
+ (UIColor *)primaryLightColor { return ANColorHex(0x6395F6, 1.0); }
+ (UIColor *)primarySoftBgColor { return ANColorHex(0x3678E3, 0.10); }
+ (UIColor *)primaryBorderColor { return ANColorHex(0xD6E6FF, 1.0); }

+ (UIColor *)pageBackgroundColor { return ANColorHex(0xF6F7FB, 1.0); }
+ (UIColor *)cardBackgroundColor { return UIColor.whiteColor; }
+ (UIColor *)subtleSurfaceColor { return ANColorHex(0xF2F4F6, 1.0); }
+ (UIColor *)separatorColor { return ANColorHex(0xE4E8ED, 1.0); }
+ (UIColor *)borderColor { return [UIColor colorWithWhite:0.0 alpha:0.08]; }

+ (UIColor *)textPrimaryColor { return [UIColor colorWithWhite:0.0 alpha:0.90]; }
+ (UIColor *)textSecondaryColor { return [UIColor colorWithWhite:0.0 alpha:0.60]; }
+ (UIColor *)textTertiaryColor { return [UIColor colorWithWhite:0.0 alpha:0.50]; }
+ (UIColor *)textDisabledColor { return [UIColor colorWithWhite:0.0 alpha:0.30]; }

+ (UIColor *)successColor { return ANColorHex(0x00B25C, 1.0); }
+ (UIColor *)successSoftBgColor { return ANColorHex(0x00B25C, 0.10); }
+ (UIColor *)warningColor { return ANColorHex(0xF48B1B, 1.0); }
+ (UIColor *)warningSoftBgColor { return ANColorHex(0xF48B1B, 0.10); }
+ (UIColor *)dangerColor { return ANColorHex(0xFF4444, 1.0); }
+ (UIColor *)dangerSoftBgColor { return ANColorHex(0xFF4444, 0.10); }
+ (UIColor *)generatingColor { return ANColorHex(0x6A5ACD, 1.0); }
+ (UIColor *)generatingSoftBgColor { return ANColorHex(0x6A5ACD, 0.10); }

+ (UIColor *)speakerColorForIndex:(NSInteger)index {
    static NSArray<UIColor *> *palette = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        palette = @[
            ANColorHex(0xFF9A3C, 1.0),
            ANColorHex(0x14B031, 1.0),
            ANColorHex(0x515AFF, 1.0),
            ANColorHex(0xF71BB5, 1.0),
            ANColorHex(0x1BB2F7, 1.0),
            ANColorHex(0xA25104, 1.0),
            ANColorHex(0x0B02AC, 1.0),
            ANColorHex(0xFF5555, 1.0),
            ANColorHex(0x0078B0, 1.0),
            ANColorHex(0x00B0AA, 1.0),
        ];
    });
    NSInteger safeIdx = labs(index) % palette.count;
    return palette[safeIdx];
}

+ (UIColor *)waveformStartColor { return ANColorHex(0x3CAAFF, 1.0); }
+ (UIColor *)waveformEndColor { return ANColorHex(0xA259FF, 1.0); }
+ (UIColor *)waveformInactiveColor { return ANColorHex(0xD8D8D8, 1.0); }

#pragma mark - Styling Helpers

+ (void)applyCardShadow:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self cardBackgroundColor];
    view.layer.cornerRadius = radius;
    view.layer.shadowColor = UIColor.blackColor.CGColor;
    view.layer.shadowOpacity = 0.05;
    view.layer.shadowOffset = CGSizeMake(0, 3);
    view.layer.shadowRadius = 10;
    view.layer.masksToBounds = NO;
}

+ (UIView *)makePillWithText:(NSString *)text
                   textColor:(UIColor *)textColor
             backgroundColor:(UIColor *)bgColor
                    iconName:(nullable NSString *)sfSymbolName {
    UIView *pill = [[UIView alloc] init];
    pill.backgroundColor = bgColor;
    pill.layer.cornerRadius = 9;
    pill.layer.masksToBounds = YES;
    pill.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 3;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    if (sfSymbolName.length > 0) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:9 weight:UIImageSymbolWeightSemibold];
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sfSymbolName withConfiguration:cfg]];
        icon.tintColor = textColor;
        icon.contentMode = UIViewContentModeScaleAspectFit;
        [stack addArrangedSubview:icon];
    }

    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightMedium];
    label.textColor = textColor;
    [stack addArrangedSubview:label];

    [pill addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:pill.topAnchor constant:2.5],
        [stack.bottomAnchor constraintEqualToAnchor:pill.bottomAnchor constant:-2.5],
        [stack.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:6.5],
        [stack.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-6.5],
    ]];
    return pill;
}

+ (void)configureBadgeLabel:(UILabel *)label
                       text:(NSString *)text
                  textColor:(UIColor *)textColor
            backgroundColor:(UIColor *)bgColor {
    label.text = [NSString stringWithFormat:@" %@ ", text];
    label.textColor = textColor;
    label.backgroundColor = bgColor;
    label.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightMedium];
    label.layer.cornerRadius = 5;
    label.layer.masksToBounds = YES;
}

+ (void)stylePrimaryButton:(UIButton *)button title:(NSString *)title {
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    button.backgroundColor = [self primaryColor];
    button.layer.cornerRadius = 12;
    button.layer.masksToBounds = YES;
}

+ (void)styleSecondaryButton:(UIButton *)button title:(NSString *)title {
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[self primaryColor] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    button.backgroundColor = [self primarySoftBgColor];
    button.layer.cornerRadius = 12;
    button.layer.masksToBounds = YES;
}

#pragma mark - Formatting Helpers

+ (NSString *)formatDurationMs:(long long)durationMs {
    if (durationMs < 0) { durationMs = 0; }
    long long totalSeconds = durationMs / 1000;
    long long hours = totalSeconds / 3600;
    long long minutes = (totalSeconds % 3600) / 60;
    long long seconds = totalSeconds % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%02lld:%02lld:%02lld", hours, minutes, seconds];
    }
    return [NSString stringWithFormat:@"%02lld:%02lld", minutes, seconds];
}

+ (NSString *)formatCompactDurationMs:(long long)durationMs {
    if (durationMs < 0) { durationMs = 0; }
    long long totalSeconds = durationMs / 1000;
    long long hours = totalSeconds / 3600;
    long long minutes = (totalSeconds % 3600) / 60;
    long long seconds = totalSeconds % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%lldh %lldm %llds", hours, minutes, seconds];
    }
    if (minutes > 0) {
        return [NSString stringWithFormat:@"%lldm %llds", minutes, seconds];
    }
    return [NSString stringWithFormat:@"%llds", seconds];
}

+ (NSString *)formatFullDateTimeTimestamp:(long long)timestamp {
    if (timestamp <= 0) { return @"--"; }
    NSTimeInterval seconds = timestamp > 100000000000LL ? (timestamp / 1000.0) : (double)timestamp;
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:seconds];
    static NSDateFormatter *fullSlashFmt = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fullSlashFmt = [[NSDateFormatter alloc] init];
        fullSlashFmt.dateFormat = @"yyyy/MM/dd HH:mm:ss";
    });
    return [fullSlashFmt stringFromDate:date];
}

+ (NSString *)formatDateTimestamp:(long long)timestamp {
    if (timestamp <= 0) { return @"--"; }
    NSTimeInterval seconds = timestamp > 100000000000LL ? (timestamp / 1000.0) : (double)timestamp;
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:seconds];
    static NSDateFormatter *todayFmt = nil;
    static NSDateFormatter *yearFmt = nil;
    static NSDateFormatter *fullFmt = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        todayFmt = [[NSDateFormatter alloc] init];
        todayFmt.dateFormat = @"HH:mm";
        yearFmt = [[NSDateFormatter alloc] init];
        yearFmt.dateFormat = @"MM-dd HH:mm";
        fullFmt = [[NSDateFormatter alloc] init];
        fullFmt.dateFormat = @"yyyy-MM-dd HH:mm";
    });
    NSCalendar *cal = [NSCalendar currentCalendar];
    if ([cal isDateInToday:date]) {
        return [NSString stringWithFormat:@"今天 %@", [todayFmt stringFromDate:date]];
    }
    if ([cal isDateInYesterday:date]) {
        return [NSString stringWithFormat:@"昨天 %@", [todayFmt stringFromDate:date]];
    }
    NSInteger nowYear = [cal component:NSCalendarUnitYear fromDate:[NSDate date]];
    NSInteger dateYear = [cal component:NSCalendarUnitYear fromDate:date];
    return [(nowYear == dateYear ? yearFmt : fullFmt) stringFromDate:date];
}

+ (NSString *)formatRecycleRemainFromExpireAt:(long long)expireAt {
    if (expireAt <= 0) { return @"即将清理"; }
    NSTimeInterval expireSec = expireAt > 100000000000LL ? (expireAt / 1000.0) : (double)expireAt;
    NSTimeInterval diff = expireSec - [[NSDate date] timeIntervalSince1970];
    if (diff < 3600) {
        return @"不足 1 小时";
    }
    if (diff >= 86400) {
        NSInteger days = (NSInteger)ceil(diff / 86400.0);
        return [NSString stringWithFormat:@"剩余 %ld 天", (long)days];
    }
    NSInteger hours = (NSInteger)ceil(diff / 3600.0);
    return [NSString stringWithFormat:@"剩余 %ld 小时", (long)hours];
}

+ (NSString *)formatBytes:(int64_t)bytes {
    if (bytes <= 0) { return @"0 B"; }
    if (bytes < 1024) { return [NSString stringWithFormat:@"%lld B", bytes]; }
    if (bytes < 1024 * 1024) { return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0]; }
    if (bytes < 1024 * 1024 * 1024) { return [NSString stringWithFormat:@"%.1f MB", bytes / (1024.0 * 1024.0)]; }
    return [NSString stringWithFormat:@"%.2f GB", bytes / (1024.0 * 1024.0 * 1024.0)];
}

#pragma mark - Source & Status Display Helpers

+ (NSString *)sourceTitleForFile:(ThingAudioRecordFile *)file {
    if (file.recordType == ThingAudioRecordTypeImport) {
        return @"导入";
    }
    if (file.recordType == ThingAudioRecordTypeCall) {
        return @"通话";
    }
    switch (file.source) {
        case ThingFileMergeRecordOnly:
        case ThingFileMergeImportOnly:
            return @"合并";
        case ThingFilePCSource:
            return @"PC";
        case ThingNote16KMono:
        case ThingNote16KStereo:
            return @"录音卡";
        case ThingEarPhonePro16KMono:
        case ThingEarPhonePro16KStereo:
        case ThingEarPhonePro32KMono:
        case ThingEarPhoneProDouble16KMono:
            return @"耳机";
        case ThingSystemBlueTooth16KMono:
            return file.deviceId.length > 0 ? @"耳机" : @"手机";
        case ThingSystemMic16KMono:
            return file.deviceId.length > 0 ? @"设备" : @"手机";
        case ThingFileImportMP3:
        case ThingFileImportM4A:
        case ThingFileImportWAV:
        case ThingFileImportWMA:
        case ThingFileImportAMR:
        case ThingFileImportAAC:
        case ThingFileImportMP4:
        case ThingFileImport3GP:
        case ThingFileImportMOV:
        case ThingFileImportAVI:
        case ThingFileImportMPEG:
            return @"导入";
        default:
            return @"手机";
    }
}

+ (NSString *)sourceIconNameForFile:(ThingAudioRecordFile *)file {
    NSString *title = [self sourceTitleForFile:file];
    if ([title isEqualToString:@"导入"]) { return @"square.and.arrow.down"; }
    if ([title isEqualToString:@"合并"]) { return @"rectangle.stack.badge.plus"; }
    if ([title isEqualToString:@"录音卡"]) { return @"creditcard.fill"; }
    if ([title isEqualToString:@"耳机"]) { return @"airpodspro"; }
    if ([title isEqualToString:@"PC"]) { return @"desktopcomputer"; }
    if ([title isEqualToString:@"通话"]) { return @"phone.fill"; }
    if ([title isEqualToString:@"设备"]) { return @"wave.3.right.circle.fill"; }
    return @"iphone";
}

+ (UIColor *)sourceTintColorForFile:(ThingAudioRecordFile *)file {
    NSString *title = [self sourceTitleForFile:file];
    if ([title isEqualToString:@"导入"]) { return ANColorHex(0x8673FF, 1.0); }
    if ([title isEqualToString:@"合并"]) { return ANColorHex(0x3DCAD4, 1.0); }
    if ([title isEqualToString:@"录音卡"]) { return ANColorHex(0xF48B1B, 1.0); }
    if ([title isEqualToString:@"耳机"]) { return ANColorHex(0x00B25C, 1.0); }
    if ([title isEqualToString:@"PC"]) { return ANColorHex(0x515AFF, 1.0); }
    if ([title isEqualToString:@"通话"]) { return ANColorHex(0x14B031, 1.0); }
    return [self primaryColor];
}

+ (NSString *)transferStatusTitle:(int)status {
    switch (status) {
        case 1: return @"转写中";
        case 2: return @"已转写";
        case 3: return @"转写失败";
        default: return @"待转写";
    }
}

+ (UIColor *)transferStatusColor:(int)status {
    switch (status) {
        case 1: return [self generatingColor];
        case 2: return [self primaryColor];
        case 3: return [self dangerColor];
        default: return [self textTertiaryColor];
    }
}

+ (UIColor *)transferStatusBgColor:(int)status {
    switch (status) {
        case 1: return [self generatingSoftBgColor];
        case 2: return [self primarySoftBgColor];
        case 3: return [self dangerSoftBgColor];
        default: return [self subtleSurfaceColor];
    }
}

+ (NSString *)summaryStatusTitle:(int)status {
    switch (status) {
        case 2: return @"总结中";
        case 3: return @"已总结";
        case 4: return @"总结失败";
        default: return @"待总结";
    }
}

+ (UIColor *)summaryStatusColor:(int)status {
    switch (status) {
        case 2: return [self generatingColor];
        case 3: return [self successColor];
        case 4: return [self dangerColor];
        default: return [self warningColor];
    }
}

+ (UIColor *)summaryStatusBgColor:(int)status {
    switch (status) {
        case 2: return [self generatingSoftBgColor];
        case 3: return [self successSoftBgColor];
        case 4: return [self dangerSoftBgColor];
        default: return [self warningSoftBgColor];
    }
}

+ (NSString *)translateStatusTitle:(int)status {
    switch (status) {
        case 2: return @"翻译中";
        case 3: return @"已译";
        case 4: return @"翻译失败";
        default: return @"未翻译";
    }
}

+ (UIColor *)translateStatusColor:(int)status {
    switch (status) {
        case 2: return [self generatingColor];
        case 3: return ANColorHex(0x00B0AA, 1.0);
        case 4: return [self dangerColor];
        default: return [self textTertiaryColor];
    }
}

+ (NSString *)cloudSyncIconName:(NSInteger)cloudSyncStatus {
    switch (cloudSyncStatus) {
        case 5: return @"icloud.and.arrow.up";
        case 10: return @"checkmark.icloud.fill";
        case 15: return @"icloud.and.arrow.down";
        case 20: return @"icloud.fill";
        case -10:
        case -20: return @"exclamationmark.icloud.fill";
        default: return @"";
    }
}

+ (UIColor *)cloudSyncIconColor:(NSInteger)cloudSyncStatus {
    switch (cloudSyncStatus) {
        case 5:
        case 15: return [self primaryColor];
        case 10:
        case 20: return [self successColor];
        case -10:
        case -20: return [self dangerColor];
        default: return [self textDisabledColor];
    }
}

+ (NSArray<NSString *> *)parseTagsJSON:(nullable NSString *)tagsJSON {
    if (tagsJSON.length == 0) { return @[]; }
    NSData *data = [tagsJSON dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) { return @[]; }
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:[NSArray class]]) { return @[]; }
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    for (id entry in (NSArray *)obj) {
        if ([entry isKindOfClass:[NSString class]] && [(NSString *)entry length] > 0) {
            [result addObject:entry];
        } else if ([entry isKindOfClass:[NSDictionary class]]) {
            NSString *name = entry[@"name"] ?: entry[@"tag"] ?: entry[@"label"];
            if ([name isKindOfClass:[NSString class]] && name.length > 0) {
                [result addObject:name];
            }
        }
    }
    return [result copy];
}

+ (NSArray<NSNumber *> *)parseAmplitudes:(nullable NSString *)amplitudes maxBars:(NSUInteger)maxBars {
    if (amplitudes.length == 0 || maxBars == 0) { return @[]; }
    NSArray<NSString *> *parts = [amplitudes componentsSeparatedByString:@","];
    NSMutableArray<NSNumber *> *raw = [NSMutableArray arrayWithCapacity:parts.count];
    double maxVal = 0.001;
    for (NSString *p in parts) {
        NSString *trimmed = [p stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (trimmed.length == 0) { continue; }
        double v = fabs(trimmed.doubleValue);
        if (v > maxVal) { maxVal = v; }
        [raw addObject:@(v)];
    }
    if (raw.count == 0) { return @[]; }

    NSMutableArray<NSNumber *> *sampled = [NSMutableArray arrayWithCapacity:maxBars];
    if (raw.count <= maxBars) {
        for (NSNumber *n in raw) {
            double norm = MAX(0.12, MIN(1.0, n.doubleValue / maxVal));
            [sampled addObject:@(norm)];
        }
    } else {
        double bucket = (double)raw.count / (double)maxBars;
        for (NSUInteger i = 0; i < maxBars; i++) {
            NSUInteger start = (NSUInteger)floor(i * bucket);
            NSUInteger end = (NSUInteger)MIN(raw.count, MAX(start + 1, (NSUInteger)floor((i + 1) * bucket)));
            double peak = 0;
            for (NSUInteger j = start; j < end; j++) {
                peak = MAX(peak, raw[j].doubleValue);
            }
            double norm = MAX(0.12, MIN(1.0, peak / maxVal));
            [sampled addObject:@(norm)];
        }
    }
    return [sampled copy];
}

@end

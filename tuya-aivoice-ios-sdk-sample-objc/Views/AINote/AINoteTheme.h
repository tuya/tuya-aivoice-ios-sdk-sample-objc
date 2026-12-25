//
//  AINoteTheme.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity visual design tokens and domain formatting helpers
//  matching /Users/linxin/Developer/TuyaSmart/MiniAPP/AINote/src/variables.less.
//

#import <UIKit/UIKit.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteTheme : NSObject

#pragma mark - Colors (from AINote/src/variables.less)

/// #3678E3 brand primary blue
+ (UIColor *)primaryColor;
/// #286BD8 pressed / dark primary blue
+ (UIColor *)primaryDarkColor;
/// #6395F6 lighter accent blue
+ (UIColor *)primaryLightColor;
/// rgba(54, 120, 227, 0.10) pill / tinted background
+ (UIColor *)primarySoftBgColor;
/// #D6E6FF border / soft highlight
+ (UIColor *)primaryBorderColor;

/// #F6F7FB page background (--color-bg-b1 / --color-bg-page)
+ (UIColor *)pageBackgroundColor;
/// #FFFFFF card & nav surface (--color-bg-b2 / --color-bg-b3)
+ (UIColor *)cardBackgroundColor;
/// #F2F4F6 subtle chip / input background
+ (UIColor *)subtleSurfaceColor;
/// #E4E8ED divider / bottom bar track
+ (UIColor *)separatorColor;
/// rgba(0, 0, 0, 0.08) hairline border
+ (UIColor *)borderColor;

/// rgba(0, 0, 0, 0.90) primary heading & body text
+ (UIColor *)textPrimaryColor;
/// rgba(0, 0, 0, 0.60) secondary text
+ (UIColor *)textSecondaryColor;
/// rgba(0, 0, 0, 0.50) tertiary metadata text
+ (UIColor *)textTertiaryColor;
/// rgba(0, 0, 0, 0.30) disabled / placeholder text
+ (UIColor *)textDisabledColor;

/// #00B25C / #4CAF50 success status
+ (UIColor *)successColor;
+ (UIColor *)successSoftBgColor;
/// #FFB534 warning / VIP gold
+ (UIColor *)warningColor;
+ (UIColor *)warningSoftBgColor;
/// #FF4444 danger / recording dot
+ (UIColor *)dangerColor;
+ (UIColor *)dangerSoftBgColor;
/// #6A5ACD AI generating / processing status
+ (UIColor *)generatingColor;
+ (UIColor *)generatingSoftBgColor;

/// Speaker color palette matching AINote/src/pages/detail/enum.ts SpeakerColor enum
+ (UIColor *)speakerColorForIndex:(NSInteger)index;

/// Waveform colors
+ (UIColor *)waveformStartColor;
+ (UIColor *)waveformEndColor;
+ (UIColor *)waveformInactiveColor;

#pragma mark - Styling Helpers

+ (void)applyCardShadow:(UIView *)view cornerRadius:(CGFloat)radius;
+ (UIView *)makePillWithText:(NSString *)text
                   textColor:(UIColor *)textColor
             backgroundColor:(UIColor *)bgColor
                    iconName:(nullable NSString *)sfSymbolName;
+ (void)configureBadgeLabel:(UILabel *)label
                       text:(NSString *)text
                  textColor:(UIColor *)textColor
            backgroundColor:(UIColor *)bgColor;
+ (void)stylePrimaryButton:(UIButton *)button title:(NSString *)title;
+ (void)styleSecondaryButton:(UIButton *)button title:(NSString *)title;

#pragma mark - Formatting Helpers

/// Format milliseconds as MM:SS (or HH:MM:SS when >= 1 hour).
+ (NSString *)formatDurationMs:(long long)durationMs;
/// Format milliseconds compactly like "28s", "37m 5s", "1h 48m 21s".
+ (NSString *)formatCompactDurationMs:(long long)durationMs;
/// Format Unix seconds (or ms if > 1e12) into friendly date/time string.
+ (NSString *)formatDateTimestamp:(long long)timestamp;
/// Format Unix seconds (or ms if > 1e12) as "yyyy/MM/dd HH:mm:ss".
+ (NSString *)formatFullDateTimeTimestamp:(long long)timestamp;
/// Format recycle bin expiration remaining text (e.g. "剩余 29 天").
+ (NSString *)formatRecycleRemainFromExpireAt:(long long)expireAt;
/// Format byte count into KB/MB/GB.
+ (NSString *)formatBytes:(int64_t)bytes;

#pragma mark - Source & Status Display Helpers

+ (NSString *)sourceTitleForFile:(ThingAudioRecordFile *)file;
+ (NSString *)sourceIconNameForFile:(ThingAudioRecordFile *)file;
+ (UIColor *)sourceTintColorForFile:(ThingAudioRecordFile *)file;

+ (NSString *)transferStatusTitle:(int)status;
+ (UIColor *)transferStatusColor:(int)status;
+ (UIColor *)transferStatusBgColor:(int)status;

+ (NSString *)summaryStatusTitle:(int)status;
+ (UIColor *)summaryStatusColor:(int)status;
+ (UIColor *)summaryStatusBgColor:(int)status;

+ (NSString *)translateStatusTitle:(int)status;
+ (UIColor *)translateStatusColor:(int)status;

+ (NSString *)cloudSyncIconName:(NSInteger)cloudSyncStatus;
+ (UIColor *)cloudSyncIconColor:(NSInteger)cloudSyncStatus;

/// Parse tags JSON array string stored in ThingAudioRecordFile.tags.
+ (NSArray<NSString *> *)parseTagsJSON:(nullable NSString *)tagsJSON;
/// Parse comma-separated amplitudes string into normalized 0..1 CGFloat NSNumbers.
+ (NSArray<NSNumber *> *)parseAmplitudes:(nullable NSString *)amplitudes maxBars:(NSUInteger)maxBars;

@end

NS_ASSUME_NONNULL_END

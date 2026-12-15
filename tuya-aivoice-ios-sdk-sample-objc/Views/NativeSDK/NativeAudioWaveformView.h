//
//  NativeAudioWaveformView.h
//  AIVoiceDemo
//
//  Reusable O(1) ring-buffer waveform view with CoreAnimation implicit actions disabled.
//  Supports both live streaming amplitude updates and static full-recording rendering.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface NativeAudioWaveformView : UIView

/// Maximum number of bars kept in live streaming mode. Defaults to 240.
@property (nonatomic, assign) NSUInteger maxBarCount;
/// Tint color of waveform bars. Defaults to systemBlueColor.
@property (nonatomic, strong) UIColor *barColor;
/// Minimum normalized bar height ratio (0..1). Defaults to 0.06.
@property (nonatomic, assign) double floorRatio;
/// Maximum height ratio relative to view height. Defaults to 0.96.
@property (nonatomic, assign) CGFloat heightRatio;
/// Horizontal spacing between bars. Defaults to 2.0.
@property (nonatomic, assign) CGFloat barSpacing;
/// Minimum bar width. Defaults to 3.0.
@property (nonatomic, assign) CGFloat minBarWidth;
/// Maximum bar width (0 = unbounded). Defaults to 0.
@property (nonatomic, assign) CGFloat maxBarWidth;
/// When YES, bars align from the right edge (live recording). When NO, bars align from the left edge (static detail).
@property (nonatomic, assign) BOOL rightAligned;

/// Append a single live amplitude sample in O(1) amortized time.
- (void)appendAmplitude:(double)amplitude;

/// Replace waveform with static amplitudes parsed from a comma-separated string.
- (void)setStaticAmplitudesString:(nullable NSString *)rawAmplitudes;

/// Replace waveform with pre-normalized static amplitude values.
- (void)setStaticAmplitudes:(NSArray<NSNumber *> *)values;

/// Clear all samples and hide active bars.
- (void)reset;

@end

NS_ASSUME_NONNULL_END

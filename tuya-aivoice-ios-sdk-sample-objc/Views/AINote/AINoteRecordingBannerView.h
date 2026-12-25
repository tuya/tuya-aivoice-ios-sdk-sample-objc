//
//  AINoteRecordingBannerView.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Floating active recording banner shown on AI Note Home when a task is active.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteRecordingBannerView : UIView

@property (nonatomic, copy, nullable) void (^onTap)(void);

- (void)updateWithRecording:(BOOL)isRecording
                     paused:(BOOL)isPaused
                 durationMs:(long long)durationMs
                 deviceName:(nullable NSString *)deviceName;

@end

NS_ASSUME_NONNULL_END

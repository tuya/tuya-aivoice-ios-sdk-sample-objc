//
//  AINoteRecordingViewController.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity Native AI Note Recording screen with real-time waveform,
//  availability pre-check, language picker, channel switcher, and live ASR stream.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteRecordingViewController : UIViewController

- (instancetype)initWithDeviceId:(nullable NSString *)deviceId
                      deviceName:(nullable NSString *)deviceName;

- (instancetype)initWithDeviceId:(nullable NSString *)deviceId
                      deviceName:(nullable NSString *)deviceName
           initialTranscriptMode:(BOOL)initialTranscriptMode;

@end

NS_ASSUME_NONNULL_END

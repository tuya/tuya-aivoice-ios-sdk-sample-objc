//
//  AITranslateCallViewController.h
//  AIVoiceDemo
//
//  Call Translation view controller with device capability / Bluetooth check,
//  language bar, live bilingual call transcript, and start/stop controls.
//

#import <UIKit/UIKit.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AITranslateCallViewController : UIViewController

@property (nonatomic, strong, nullable) ThingSmartDeviceModel *preferredDevice;

@end

NS_ASSUME_NONNULL_END

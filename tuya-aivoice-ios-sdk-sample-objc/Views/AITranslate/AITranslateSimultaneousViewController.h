//
//  AITranslateSimultaneousViewController.h
//  AIVoiceDemo
//
//  Simultaneous Interpretation view controller with live bilingual transcript,
//  TTS toggle, Start/Pause/Stop controls, and Live Share Room QR sheet.
//

#import <UIKit/UIKit.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AITranslateSimultaneousViewController : UIViewController

@property (nonatomic, strong, nullable) ThingSmartDeviceModel *preferredDevice;

@end

NS_ASSUME_NONNULL_END

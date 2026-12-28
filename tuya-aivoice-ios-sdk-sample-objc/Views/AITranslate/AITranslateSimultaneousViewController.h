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
/// When YES, runs AI Note call recording (ThingAudioRecordTypeCall + AudioSource.proCall)
/// with the same UI as Simultaneous Interpretation plus 【自己】/【对方】 ASR speaker tags.
@property (nonatomic, assign) BOOL callRecordingMode;
/// Optional list of Pro earphone devices available for switching in callRecordingMode.
@property (nonatomic, copy, nullable) NSArray<ThingSmartDeviceModel *> *availableProDevices;

@end

NS_ASSUME_NONNULL_END

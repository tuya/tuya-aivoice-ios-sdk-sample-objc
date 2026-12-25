//
//  AITranslateFaceToFaceViewController.h
//  AIVoiceDemo
//
//  High-fidelity Face-to-Face dual-speaker translation screen with optional 180-degree
//  split-screen flip mode, dual f2fChannel controls, TTS playback modes, and Send-to-AI-Note.
//

#import <UIKit/UIKit.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AITranslateFaceToFaceViewController : UIViewController

@property (nonatomic, strong, nullable) ThingSmartDeviceModel *preferredDevice;

@end

NS_ASSUME_NONNULL_END

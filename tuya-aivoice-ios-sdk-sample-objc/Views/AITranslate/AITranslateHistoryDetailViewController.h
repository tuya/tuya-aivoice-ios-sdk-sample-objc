//
//  AITranslateHistoryDetailViewController.h
//  AIVoiceDemo
//
//  Translation history detail view with audio player, waveform, bilingual transcript,
//  and Send-to-AI-Note action.
//

#import <UIKit/UIKit.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

NS_ASSUME_NONNULL_BEGIN

@interface AITranslateHistoryDetailViewController : UIViewController

@property (nonatomic, strong) ThingAudioRecordTranslateFile *translateFile;

@end

NS_ASSUME_NONNULL_END

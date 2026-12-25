//
//  AINoteDetailViewController.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity AI Note Detail screen with audio player bar, waveform,
//  segmented tabs (转写 / 总结 / 译文 / 行动项), inline editing, template re-summarize,
//  tags, share link & export sheet, AI feedback, and folder move.
//

#import <UIKit/UIKit.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteDetailViewController : UIViewController

- (instancetype)initWithRecordId:(NSString *)recordId
                            file:(nullable ThingAudioRecordFile *)file;

@end

NS_ASSUME_NONNULL_END

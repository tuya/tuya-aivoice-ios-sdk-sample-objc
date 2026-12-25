//
//  AINoteFileCell.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity AI Note card cell displaying title, unread dot, date/duration,
//  source badge, AI status pills, waveform preview, tags, and cloud sync icon.
//

#import <UIKit/UIKit.h>
#import <ThingAudioRecordInterface/ThingAudioRecordInterface.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINoteFileCell : UITableViewCell

+ (NSString *)reuseIdentifier;

- (void)configureWithFile:(ThingAudioRecordFile *)file
             recycleMode:(BOOL)recycleMode
            selectionMode:(BOOL)selectionMode
                 selected:(BOOL)isSelected
            searchSnippet:(nullable NSString *)searchSnippet;

@end

NS_ASSUME_NONNULL_END

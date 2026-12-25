//
//  AINoteToolsViewController.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Utility hub with 3 segmented tabs matching AINote mini-app tools:
//  - Offline file transfer (BLE / AP)
//  - Local audio import (progress / retry / cancel)
//  - Multi-select recording merge
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, AINoteToolTab) {
    AINoteToolTabOfflineTransfer = 0,
    AINoteToolTabAudioImport = 1,
    AINoteToolTabMerge = 2,
};

@interface AINoteToolsViewController : UIViewController

@property (nonatomic, copy, nullable) NSString *initialDeviceId;
@property (nonatomic, copy, nullable) void (^onFilesChanged)(void);

- (instancetype)initWithInitialTab:(AINoteToolTab)tab deviceId:(nullable NSString *)deviceId;

@end

NS_ASSUME_NONNULL_END

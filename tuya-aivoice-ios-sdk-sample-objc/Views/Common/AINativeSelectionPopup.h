//
//  AINativeSelectionPopup.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Unified in-app selection UI replacing clunky system UIAlertControllerStyleActionSheet:
//  1) Grouped bottom sheet matching AI Note "查看" filter popup
//  2) Anchored floating popover card matching AI Note recording source switcher
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AINativeSelectionItem : NSObject

@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy, nullable) NSString *countText;
@property (nonatomic, copy, nullable) NSString *subtitle;
@property (nonatomic, copy, nullable) NSString *iconName;
@property (nonatomic, strong, nullable) UIColor *iconColor;
@property (nonatomic, assign) BOOL selected;
@property (nonatomic, assign) BOOL disabled;
@property (nonatomic, assign) BOOL centeredAccent; // e.g. centered blue "+ 新建" button row
@property (nonatomic, assign) BOOL destructive;
@property (nonatomic, copy, nullable) dispatch_block_t handler;

+ (instancetype)itemWithTitle:(NSString *)title
                     iconName:(nullable NSString *)iconName
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler;

+ (instancetype)itemWithTitle:(NSString *)title
                     subtitle:(nullable NSString *)subtitle
                     iconName:(nullable NSString *)iconName
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler;

+ (instancetype)itemWithTitle:(NSString *)title
                    countText:(nullable NSString *)countText
                     selected:(BOOL)selected
                      handler:(nullable dispatch_block_t)handler;

+ (instancetype)accentActionWithTitle:(NSString *)title
                              handler:(nullable dispatch_block_t)handler;

@end

@interface AINativeSelectionSection : NSObject

@property (nonatomic, copy, nullable) NSString *title;
@property (nonatomic, copy) NSArray<AINativeSelectionItem *> *items;

+ (instancetype)sectionWithTitle:(nullable NSString *)title
                           items:(NSArray<AINativeSelectionItem *> *)items;

@end

@interface AINativeSelectionPopup : NSObject

/// Present a high-fidelity grouped bottom sheet matching AI Note "查看" popup.
+ (void)presentSheetFromViewController:(UIViewController *)host
                                 title:(NSString *)title
                              subtitle:(nullable NSString *)subtitle
                              sections:(NSArray<AINativeSelectionSection *> *)sections;

/// Convenience single-section bottom sheet.
+ (void)presentSheetFromViewController:(UIViewController *)host
                                 title:(NSString *)title
                              subtitle:(nullable NSString *)subtitle
                                 items:(NSArray<AINativeSelectionItem *> *)items;

/// Present a compact floating popover menu anchored above/below `sourceView`
/// matching the AI Note recording source switcher card.
+ (void)presentPopoverFromViewController:(UIViewController *)host
                              sourceView:(UIView *)sourceView
                                   items:(NSArray<AINativeSelectionItem *> *)items;

@end

NS_ASSUME_NONNULL_END

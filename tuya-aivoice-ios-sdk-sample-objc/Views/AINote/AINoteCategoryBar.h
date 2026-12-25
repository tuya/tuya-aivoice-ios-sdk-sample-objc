//
//  AINoteCategoryBar.h
//  tuya-aivoice-ios-sdk-sample-objc
//
//  Horizontal filter bar matching AINote category overview:
//  全部 / 待总结 / 已总结 / User folders / + 新建 / 回收站.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, AINoteCategoryType) {
    AINoteCategoryTypeAll = 0,
    AINoteCategoryTypePendingSummary = 1,
    AINoteCategoryTypeSummarized = 2,
    AINoteCategoryTypeUnfiled = 3,
    AINoteCategoryTypeFolder = 4,
    AINoteCategoryTypeRecycleBin = 5,
    AINoteCategoryTypeCreateFolder = 6,
};

@interface AINoteCategoryItem : NSObject
@property (nonatomic, assign) AINoteCategoryType type;
@property (nonatomic, copy) NSString *categoryId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) NSInteger count;
@property (nonatomic, assign) BOOL isUserFolder;
+ (instancetype)itemWithType:(AINoteCategoryType)type
                  categoryId:(NSString *)categoryId
                       title:(NSString *)title
                       count:(NSInteger)count;
@end

@interface AINoteCategoryBar : UIView

@property (nonatomic, copy, nullable) void (^onSelectItem)(AINoteCategoryItem *item);
@property (nonatomic, copy, nullable) void (^onLongPressFolder)(AINoteCategoryItem *item);

- (void)updateWithItems:(NSArray<AINoteCategoryItem *> *)items selectedId:(NSString *)selectedId;

@end

NS_ASSUME_NONNULL_END

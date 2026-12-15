//
//  DeviceService.h
//  AIVoiceDemo
//
//  Created by Bacson on 2026/1/29.
//

#import <Foundation/Foundation.h>
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void(^DeviceSuccessBlock)(NSArray<ThingSmartDeviceModel *> * _Nullable deviceList);
typedef void(^DeviceFailureBlock)(NSError *error);

@interface DeviceService : NSObject

+ (instancetype)sharedInstance;

/**
 * 统一解析当前家庭 ID（优先读取 ThingFamilyProtocol，缺失时回退 ThingSmartHomeManager）。
 */
- (void)resolveCurrentHomeIdWithCompletion:(void (^)(long long homeId, NSError * _Nullable error))completion;

/**
 * 获取当前家庭下的设备列表
 * @param success 成功回调，返回设备列表
 * @param failure 失败回调
 */
- (void)getDeviceListWithSuccess:(DeviceSuccessBlock)success
                          failure:(DeviceFailureBlock)failure;

- (void)renameDevice:(ThingSmartDeviceModel *)device
               toName:(NSString *)name
              success:(void (^)(void))success
              failure:(DeviceFailureBlock)failure;

- (void)removeDevice:(ThingSmartDeviceModel *)device
              success:(void (^)(void))success
              failure:(DeviceFailureBlock)failure;


@end

NS_ASSUME_NONNULL_END

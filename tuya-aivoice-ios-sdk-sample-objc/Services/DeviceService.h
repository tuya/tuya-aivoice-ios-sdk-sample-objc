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
 * 获取当前家庭下的设备列表（读取内存缓存）
 * @param success 成功回调，返回设备列表
 * @param failure 失败回调
 */
- (void)getDeviceListWithSuccess:(DeviceSuccessBlock)success
                          failure:(DeviceFailureBlock)failure;

/**
 * 主动向云端刷新当前家庭数据并返回最新设备列表
 * @param success 成功回调，返回最新设备列表
 * @param failure 失败回调
 */
- (void)refreshDeviceListWithSuccess:(DeviceSuccessBlock)success
                             failure:(DeviceFailureBlock)failure;

/**
 * 读取设备实时在线状态（优先读取 ThingSmartDevice.deviceModel.isOnline）
 */
- (BOOL)isDeviceCurrentlyOnline:(nullable ThingSmartDeviceModel *)device;

/**
 * 解析设备 configMetas[@"tyabiw4jrd"] 中的 product_type（如 pro_version / entry_version / os_buds / card）
 */
- (nullable NSString *)productTypeForDevice:(nullable ThingSmartDeviceModel *)device;

/**
 * 获取设备类型中文展示名称
 */
- (NSString *)displayTypeNameForDevice:(nullable ThingSmartDeviceModel *)device;

/**
 * 是否为耳机类设备（pro_version / entry_version / os_buds / os buds）
 */
- (BOOL)isEarphoneDevice:(nullable ThingSmartDeviceModel *)device;

/**
 * 主动回连指定 BLE 设备
 */
- (void)reconnectDevice:(ThingSmartDeviceModel *)device
                success:(nullable void (^)(void))success
                failure:(nullable DeviceFailureBlock)failure;

/**
 * 扫描并自动回连附近已激活的蓝牙设备
 */
- (void)scanAndReconnectActiveDevicesWithTimeout:(NSTimeInterval)timeout
                                   onDeviceFound:(nullable void (^)(NSString *devId))onDeviceFound
                                      completion:(nullable void (^)(NSUInteger foundCount))completion;

- (void)renameDevice:(ThingSmartDeviceModel *)device
               toName:(NSString *)name
              success:(void (^)(void))success
              failure:(DeviceFailureBlock)failure;

- (void)removeDevice:(ThingSmartDeviceModel *)device
              success:(void (^)(void))success
              failure:(DeviceFailureBlock)failure;


@end

NS_ASSUME_NONNULL_END

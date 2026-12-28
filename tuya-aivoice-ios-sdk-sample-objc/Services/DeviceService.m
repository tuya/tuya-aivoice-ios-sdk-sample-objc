//
//  DeviceService.m
//  AIVoiceDemo
//
//  Created by Bacson on 2026/1/29.
//

#import "DeviceService.h"
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>
#import <ThingSmartBLEKit/ThingSmartBLEKit.h>
#import <ThingModuleManager/ThingModuleManager.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>

@interface DeviceService ()
@property (nonatomic, strong, nullable) ThingSmartHomeManager *homeManager;
@property (nonatomic, strong, nullable) ThingSmartHome *activeHome;
@end

@implementation DeviceService

+ (instancetype)sharedInstance {
    static DeviceService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[DeviceService alloc] init];
    });
    return instance;
}

- (void)resolveCurrentHomeIdWithCompletion:(void (^)(long long homeId, NSError * _Nullable error))completion {
    id<ThingFamilyProtocol> familyImpl = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
    long long familyId = familyImpl ? [familyImpl currentFamilyId] : 0;
    if (familyId > 0) {
        if (completion) completion(familyId, nil);
        return;
    }
    if (!self.homeManager) {
        self.homeManager = [ThingSmartHomeManager new];
    }
    [self.homeManager getHomeListWithSuccess:^(NSArray<ThingSmartHomeModel *> *homes) {
        ThingSmartHomeModel *home = homes.firstObject;
        if (!home || home.homeId <= 0) {
            NSError *error = [NSError errorWithDomain:@"DeviceService"
                                                 code:-1
                                             userInfo:@{NSLocalizedDescriptionKey: @"当前账号没有可用家庭"}];
            if (completion) completion(0, error);
            return;
        }
        if (completion) completion(home.homeId, nil);
    } failure:^(NSError *error) {
        if (completion) completion(0, error);
    }];
}

- (void)getDeviceListWithSuccess:(DeviceSuccessBlock)success
                          failure:(DeviceFailureBlock)failure {
    id<ThingFamilyProtocol> familyImpl = [ThingModule serviceOfOptionalProtocol:@protocol(ThingFamilyProtocol)];
    long long homeId = familyImpl ? [familyImpl currentFamilyId] : 0;
    ThingSmartHome *home = homeId > 0 ? [ThingSmartHome homeWithHomeId:homeId] : nil;
    if (!home) {
        if (failure) {
            NSError *error = [NSError errorWithDomain:@"DeviceService"
                                                 code:-1
                                             userInfo:@{NSLocalizedDescriptionKey: @"当前家庭不存在"}];
            failure(error);
        }
        return;
    }
    if (success) {
        success([home.deviceList copy]);
    }
}

- (void)refreshDeviceListWithSuccess:(DeviceSuccessBlock)success
                             failure:(DeviceFailureBlock)failure {
    __weak typeof(self) weakSelf = self;
    [self resolveCurrentHomeIdWithCompletion:^(long long homeId, NSError * _Nullable error) {
        if (error || homeId <= 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (failure) {
                    failure(error ?: [NSError errorWithDomain:@"DeviceService"
                                                         code:-1
                                                     userInfo:@{NSLocalizedDescriptionKey: @"当前家庭不存在"}]);
                }
            });
            return;
        }
        ThingSmartHome *home = [ThingSmartHome homeWithHomeId:homeId];
        weakSelf.activeHome = home;
        [home getHomeDataWithSuccess:^(ThingSmartHomeModel *homeModel) {
            (void)homeModel;
            dispatch_async(dispatch_get_main_queue(), ^{
                NSArray<ThingSmartDeviceModel *> *list = [home.deviceList copy] ?: @[];
                if (success) {
                    success(list);
                }
            });
        } failure:^(NSError *loadError) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (failure) {
                    failure(loadError ?: [NSError errorWithDomain:@"DeviceService"
                                                             code:-1
                                                         userInfo:@{NSLocalizedDescriptionKey: @"刷新家庭设备失败"}]);
                }
            });
        }];
    }];
}

#pragma mark - Device Metadata & Live Status

- (BOOL)isDeviceCurrentlyOnline:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return NO; }
    if (device.devId.length > 0) {
        ThingSmartDeviceModel *liveModel = [ThingSmartDevice deviceWithDeviceId:device.devId].deviceModel;
        if (liveModel) {
            return liveModel.isOnline;
        }
    }
    return device.isOnline;
}

- (nullable NSDictionary *)jsonDictFromConfigMeta:(nullable id)rawValue {
    if ([rawValue isKindOfClass:[NSDictionary class]]) { return (NSDictionary *)rawValue; }
    NSData *data = nil;
    if ([rawValue isKindOfClass:[NSString class]]) {
        data = [(NSString *)rawValue dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([rawValue isKindOfClass:[NSData class]]) {
        data = (NSData *)rawValue;
    }
    if (data.length == 0) { return nil; }
    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    return (!err && [obj isKindOfClass:[NSDictionary class]]) ? (NSDictionary *)obj : nil;
}

- (nullable NSString *)productTypeForDevice:(nullable ThingSmartDeviceModel *)device {
    if (!device) { return nil; }
    NSDictionary *dict = [self jsonDictFromConfigMeta:device.configMetas[@"tyabiw4jrd"]];
    id rawType = dict[@"product_type"];
    if ([rawType isKindOfClass:[NSString class]]) {
        NSString *trimmed = [(NSString *)rawType stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        return trimmed.length > 0 ? trimmed.lowercaseString : nil;
    }
    return nil;
}

- (NSString *)displayTypeNameForDevice:(nullable ThingSmartDeviceModel *)device {
    NSString *type = [self productTypeForDevice:device];
    if ([type isEqualToString:@"pro_version"]) { return @"Pro 耳机"; }
    if ([type isEqualToString:@"entry_version"]) { return @"入门耳机"; }
    if ([type isEqualToString:@"os_buds"] || [type isEqualToString:@"os buds"]) { return @"AI 耳机"; }
    if ([type isEqualToString:@"card"]) { return @"录音卡"; }
    if ([type isEqualToString:@"glasses"]) { return @"智能眼镜"; }
    if ([type isEqualToString:@"phone"]) { return @"手机"; }
    return @"智能设备";
}

- (BOOL)isEarphoneDevice:(nullable ThingSmartDeviceModel *)device {
    NSString *type = [self productTypeForDevice:device];
    if ([type isEqualToString:@"pro_version"] ||
        [type isEqualToString:@"entry_version"] ||
        [type isEqualToString:@"os_buds"] ||
        [type isEqualToString:@"os buds"]) {
        return YES;
    }
    // Fallback for earphones without explicit product_type metadata
    NSString *category = device.categoryCode.lowercaseString ?: @"";
    NSString *name = device.name.lowercaseString ?: @"";
    if ([category isEqualToString:@"ear"] || [category containsString:@"buds"] || [category containsString:@"headset"] ||
        [name containsString:@"buds"] || [name containsString:@"耳机"] || [name containsString:@"ear"]) {
        return YES;
    }
    return NO;
}

#pragma mark - BLE Reconnect

- (void)reconnectDevice:(ThingSmartDeviceModel *)device
                success:(nullable void (^)(void))success
                failure:(nullable DeviceFailureBlock)failure {
    if (!device || device.devId.length == 0 || device.uuid.length == 0) {
        if (failure) {
            NSError *err = [NSError errorWithDomain:@"DeviceService"
                                               code:-10
                                           userInfo:@{NSLocalizedDescriptionKey: @"设备缺少蓝牙标识，无法主动回连"}];
            failure(err);
        }
        return;
    }
    ThingSmartBLEManager *bleManager = [ThingSmartBLEManager sharedInstance];
    if (!bleManager.isPoweredOn) {
        if (failure) {
            NSError *err = [NSError errorWithDomain:@"DeviceService"
                                               code:-11
                                           userInfo:@{NSLocalizedDescriptionKey: @"手机蓝牙未开启，请先打开蓝牙后重试"}];
            failure(err);
        }
        return;
    }

    __block BOOL finished = NO;
    dispatch_block_t timeoutBlock = dispatch_block_create(0, ^{
        if (finished) { return; }
        finished = YES;
        if (failure) {
            NSError *err = [NSError errorWithDomain:@"DeviceService"
                                               code:-12
                                           userInfo:@{NSLocalizedDescriptionKey: @"蓝牙回连超时，请确认耳机已开盖/开机并在手机附近"}];
            failure(err);
        }
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(18.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), timeoutBlock);

    NSLog(@"[DeviceService] Reconnect BLE devId=%@ uuid=%@ name=%@", device.devId, device.uuid, device.name ?: @"-");
    [bleManager startListening:NO];
    [bleManager connectBLEWithDeviceId:device.devId uuid:device.uuid success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (finished) { return; }
            finished = YES;
            dispatch_block_cancel(timeoutBlock);
            NSLog(@"[DeviceService] Reconnect BLE success devId=%@", device.devId);
            if (success) { success(); }
        });
    } failure:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (finished) { return; }
            finished = YES;
            dispatch_block_cancel(timeoutBlock);
            NSLog(@"[DeviceService] Reconnect BLE failed devId=%@ error=%@", device.devId, error);
            if (failure) {
                failure(error ?: [NSError errorWithDomain:@"DeviceService"
                                                     code:-13
                                                 userInfo:@{NSLocalizedDescriptionKey: @"蓝牙回连失败，请确认耳机在手机附近"}]);
            }
        });
    }];
}

- (void)scanAndReconnectActiveDevicesWithTimeout:(NSTimeInterval)timeout
                                   onDeviceFound:(nullable void (^)(NSString *devId))onDeviceFound
                                      completion:(nullable void (^)(NSUInteger foundCount))completion {
    ThingSmartBLEManager *bleManager = [ThingSmartBLEManager sharedInstance];
    if (!bleManager.isPoweredOn) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) { completion(0); }
        });
        return;
    }
    NSTimeInterval duration = timeout > 0 ? timeout : 12.0;
    NSMutableSet<NSString *> *foundSet = [NSMutableSet set];
    __block BOOL finished = NO;

    [bleManager scanActivatedDeviceWithTimeInterval:duration scanHandler:^(NSString *result) {
        if (result.length > 0 && ![foundSet containsObject:result]) {
            [foundSet addObject:result];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (onDeviceFound) { onDeviceFound(result); }
            });
        }
    } finishHandler:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (finished) { return; }
            finished = YES;
            if (completion) { completion(foundSet.count); }
        });
    }];
}

#pragma mark - Rename & Remove

- (void)renameDevice:(ThingSmartDeviceModel *)device toName:(NSString *)name success:(void (^)(void))success failure:(DeviceFailureBlock)failure {
    NSString *trimmedName = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    ThingSmartDevice *smartDevice = [ThingSmartDevice deviceWithDeviceId:device.devId];
    if (trimmedName.length == 0 || !smartDevice) {
        if (failure) { failure([NSError errorWithDomain:@"DeviceService" code:-2 userInfo:@{NSLocalizedDescriptionKey: @"设备或名称无效"}]); }
        return;
    }
    [smartDevice updateName:trimmedName success:^{
        if (success) { success(); }
    } failure:failure];
}

- (void)removeDevice:(ThingSmartDeviceModel *)device success:(void (^)(void))success failure:(DeviceFailureBlock)failure {
    ThingSmartDevice *smartDevice = [ThingSmartDevice deviceWithDeviceId:device.devId];
    if (!smartDevice) {
        if (failure) { failure([NSError errorWithDomain:@"DeviceService" code:-3 userInfo:@{NSLocalizedDescriptionKey: @"设备不存在或无权限操作"}]); }
        return;
    }
    [smartDevice remove:^{
        if (success) { success(); }
    } failure:failure];
}

@end

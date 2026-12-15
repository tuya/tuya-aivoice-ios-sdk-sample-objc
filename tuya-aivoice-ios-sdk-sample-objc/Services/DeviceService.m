//
//  DeviceService.m
//  AIVoiceDemo
//
//  Created by Bacson on 2026/1/29.
//

#import "DeviceService.h"
#import <ThingSmartDeviceKit/ThingSmartDeviceKit.h>
#import <ThingModuleManager/ThingModuleManager.h>
#import <ThingModuleServices/ThingFamilyProtocol.h>

@interface DeviceService ()
@property (nonatomic, strong, nullable) ThingSmartHomeManager *homeManager;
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
    
    id<ThingFamilyProtocol> familyImpl = [ThingModule serviceOfRequiredProtocol:@protocol(ThingFamilyProtocol)];
    ThingSmartHome *home = [ThingSmartHome homeWithHomeId:[familyImpl currentFamilyId]];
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

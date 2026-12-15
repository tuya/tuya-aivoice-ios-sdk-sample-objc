source 'https://github.com/CocoaPods/Specs.git'
# tuya公有源
source 'https://github.com/tuya/tuya-pod-specs.git'

#source 'https://registry.code.tuya-inc.top/tuyaIOS/TYSpecsThird.git' # 三方库源
#source 'https://registry.code.tuya-inc.top/tuyaIOS/TYSpecs.git' # 私有库

#### 测试源
#source 'https://registry.code.tuya-inc.top/tuyaIOS/thingdevelopertestspecs'


#tuyaci_project_cxt! '85-28177'
#plugin 'cocoapods-tuyaci'

use_modular_headers!
platform :ios, '15.0'
inhibit_all_warnings!
use_frameworks! :linkage => :static

target 'tuya-aivoice-ios-sdk-sample-objc' do
  
  # 安全文件
  pod 'ThingSmartCryption', :path => './ios_core_sdk'
  
  # AI 音频UI业务包
  pod 'ThingSmartAIVoiceBizBundle', '~> 7.11.0'

  # 小程序UI业务包
  pod "ThingSmartMiniAppBizBundle", '~> 7.11.0'
  pod 'ThingSmartBaseKitBizBundle', '~> 7.11.0'
  pod 'ThingSmartBizKitBizBundle', '~> 7.11.0'
  
  # 设备配网UI业务包-无配网需求可以不加
  pod 'ThingSmartActivatorBizBundle', '~> 7.11.0'

  # 自定义 BLE 单点设备配网（显式依赖，避免依赖 UI 业务包的传递依赖）
  pod 'ThingSmartBusinessExtensionKit', '~> 7.11.0'
  pod 'ThingSmartBusinessExtensionKitBLEExtra', '~> 7.11.0'
  
  # 设备面板UI业务包-无设备控制的需求可以不加
  pod 'ThingSmartPanelBizBundle','~> 7.11.0'
  
  # 设备详情UI业务包
  pod 'ThingSmartDeviceDetailBizBundle', '~> 7.11.0'
  # Optional
  # 设备OTA升级UI业务包
  # pod 'ThingSmartOTABizBundle', '~> 7.11.0'

  pod 'ThingSmartHomeKit', '~> 7.11.0'
  pod 'ThingSmartFamilyBizBundle', '~> 7.11.0'
  
  ## AI能力
  pod 'ThingSmartBusinessExtensionKitAIStreamExtra', '~> 7.11.0'

  # AIVoice Debug 工具组件（本地依赖）：灌流调试 + 诊断日志导出
  pod 'ThingAIVoiceDebugKit', :path => './Modules/ThingAIVoiceDebugKit'
  
  # 日志组件
  pod 'ThingSmartLogger'
  
end

post_install do |installer|
  # Xcode 27 SDK marks netinet6/in6.h private; netinet/in.h provides its declarations.
  ['AFHTTPSessionManager.m', 'AFNetworkReachabilityManager.m'].each do |name|
    path = installer.sandbox.root + 'AFNetworking/AFNetworking' + name
    next unless File.exist?(path)

    content = File.read(path)
    updated = content.gsub(/^#import <netinet6\/in6\.h>\r?\n/, '')
    next if content == updated

    mode = File.stat(path).mode
    begin
      File.chmod(mode | 0200, path)
      File.write(path, updated)
    ensure
      File.chmod(mode, path)
    end
  end
#  # 自动清理 ThingWebsocketChannelModule 内部的冗余无效引用
#  file_path = 'Pods/ThingWebsocketChannelModule/ThingWebsocketChannelModule/Classes/ThingWebsocketChannelModuleImpl.m'
#  if File.exist?(file_path)
#    content = File.read(file_path)
#    if content.include?('#import <ThingFoundationKit/ThingFoundationKit.h>')
#      content.gsub!('#import <ThingFoundationKit/ThingFoundationKit.h>', '//#import <ThingFoundationKit/ThingFoundationKit.h>')
#      File.open(file_path, 'w') { |f| f.write(content) }
#    end
#  end
  
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|

      config.build_settings['CLANG_WARN_DOCUMENTATION_COMMENTS'] = 'NO'
      config.build_settings["IPHONEOS_DEPLOYMENT_TARGET"] = "15.0"
      config.build_settings['SWIFT_VERSION'] = '5.0'
      config.build_settings["EXCLUDED_ARCHS[sdk=iphonesimulator*]"] = "arm64"
      
    end
  end
end

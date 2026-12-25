Pod::Spec.new do |s|
  s.name             = 'COpenBeneZenohBridge'
  s.version          = '0.1.0'
  s.summary          = 'C bridge over prebuilt zenoh-pico 1.1.0 for OpenBene.'
  s.homepage         = 'https://github.com/HeyBene/OpenBene'
  s.license          = { :type => 'MIT' }
  s.author           = { 'OpenBene' => 'dev@openbene.io' }
  s.source           = { :path => '.' }

  s.ios.deployment_target = '16.0'
  s.vendored_frameworks   = 'Vendor/CZenohPico.xcframework'
  s.source_files          = 'Sources/COpenBeneZenohBridge/obz_zenoh.c', 'Sources/COpenBeneZenohBridge/include/obz_zenoh.h'
  s.public_header_files   = 'Sources/COpenBeneZenohBridge/include/obz_zenoh.h'

  s.pod_target_xcconfig = {
    'GCC_PREPROCESSOR_DEFINITIONS' => '$(inherited) ZENOH_MACOS=1 Z_FEATURE_LINK_TCP=1',
    'HEADER_SEARCH_PATHS' => '$(inherited) "$(PODS_TARGET_SRCROOT)/Sources/COpenBeneZenohBridge/include"',
    'DEFINES_MODULE' => 'YES'
  }
end

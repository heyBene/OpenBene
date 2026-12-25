Pod::Spec.new do |s|
  s.name             = 'OpenBeneNative'
  s.version          = '0.1.0'
  s.summary          = 'OpenBene native iOS bridges: Zenoh ARKit capture, GameController gamepad, YOLO11n + LiDAR tracking, ARKit anchor navigation.'
  s.homepage         = 'https://github.com/HeyBene/OpenBene'
  s.license          = { :type => 'MIT' }
  s.author           = { 'OpenBene' => 'dev@openbene.io' }
  s.source           = { :path => '.' }

  s.ios.deployment_target = '16.0'
  s.swift_version         = '5.9'

  s.source_files = 'Sources/**/*.swift'
  s.resources    = [
    'Resources/markers/*.png',
    'Resources/Models/yolo11n.mlpackage',
    'Resources/Models/YOLO-LICENSE.txt'
  ]

  s.dependency 'Flutter'
  s.dependency 'COpenBeneZenohBridge'

  s.frameworks = 'ARKit', 'AVFoundation', 'CoreImage', 'CoreML', 'CoreMotion', 'GameController', 'ImageIO', 'SceneKit', 'UIKit', 'UniformTypeIdentifiers', 'Vision'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES'
  }
end

Pod::Spec.new do |s|
  s.name = 'ChatVu'
  s.module_name = 'TopicsChat'
  s.version = '0.1.1'
  s.summary = 'ChatVu AI chat with a native composer for iOS.'
  s.homepage = 'https://chatvu.dev'
  s.documentation_url = 'https://chatvu.dev/docs/sdk/swift'
  s.license = { :type => 'Proprietary', :file => 'LICENSE' }
  s.author = 'ChatVu'
  s.source = { :git => 'https://github.com/chatvu/chatvu-sdk.git', :tag => "v#{s.version}" }
  s.ios.deployment_target = '16.0'
  s.swift_version = '5.0'
  s.source_files = 'sdk/ios/Sources/TopicsChat/**/*.swift'
  s.frameworks = 'UIKit', 'WebKit', 'PhotosUI', 'UniformTypeIdentifiers', 'AVFoundation', 'ImageIO', 'Security'
end

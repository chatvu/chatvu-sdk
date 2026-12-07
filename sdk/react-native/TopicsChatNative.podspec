require 'json'

metadata = JSON.parse(File.read(File.join(__dir__, 'package.json')))

Pod::Spec.new do |s|
  s.name = 'TopicsChatNative'
  s.version = metadata.fetch('version')
  s.summary = metadata.fetch('description')
  s.homepage = 'https://chatvu.dev'
  s.license = { :type => 'Proprietary', :file => 'LICENSE' }
  s.author = 'ChatVu'
  s.source = {
    :http => "https://github.com/chatvu/chatvu-sdk/releases/download/v#{s.version}/chatvu-react-native-#{s.version}.tgz",
    :flatten => true
  }
  s.ios.deployment_target = '16.0'
  s.swift_version = '5.0'
  s.source_files = 'ios/**/*.{m,swift}', 'vendor/ios/TopicsChat/**/*.swift'
  s.frameworks = 'UIKit', 'WebKit', 'PhotosUI', 'UniformTypeIdentifiers', 'AVFoundation', 'ImageIO', 'Security'
  s.dependency 'React-Core'
end

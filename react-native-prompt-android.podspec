require 'json'
package = JSON.parse(File.read(File.join(__dir__, 'package.json')))
Pod::Spec.new do |s|
  s.name = 'react-native-prompt-android'
  s.version = package['version']
  s.summary = 'Native prompt for React Native'
  s.homepage = 'https://github.com/BlueWallet/react-native-prompt-android'
  s.license = 'MIT'
  s.author = 'BlueWallet'
  s.platform = :ios, '15.1'
  s.source = { :git => 'https://github.com/BlueWallet/react-native-prompt-android.git', :tag => s.version.to_s }
  s.source_files = 'ios/**/*.{h,m,mm}'
  s.dependency 'React-Core'
end

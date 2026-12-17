Pod::Spec.new do |s|
  s.name             = 'chord_diagrams'
  s.version          = '0.10.0'
  s.summary          = 'Native chord diagram generator for Flutter.'
  s.description      = <<-DESC
Native FFI plugin that generates chord diagram SVGs from chord labels.
                       DESC
  s.homepage         = 'https://github.com/bandapps/chord_diagrams'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'bandapps' => 'info@bandapps.de' }
  s.source           = { :path => '.' }
  s.source_files = 'chord_diagrams/Sources/chord_diagrams/**/*.{h,c,cc,cpp,cxx,m,mm,swift}'
  s.public_header_files = 'chord_diagrams/Sources/chord_diagrams/include/**/*.h'
  s.platform = :osx, '10.15'

  s.dependency 'FlutterMacOS'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++20',
    'OTHER_CPLUSPLUSFLAGS' => '-std=c++20',
    'GCC_OPTIMIZATION_LEVEL[config=Debug]' => 's',
    'GCC_OPTIMIZATION_LEVEL[config=Profile]' => 's'
  }
end

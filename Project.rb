require 'xcodeproj'
p=Xcodeproj::Project.new('MotionMint.xcodeproj')
t=p.new_target(:application,'MotionMint',:ios,'16.0')
t.add_file_references(Dir['*.swift'].map{|f| p.main_group.new_file(f)})
t.resources_build_phase.add_file_reference(p.main_group.new_file('Art.xcassets'))
t.resources_build_phase.add_file_reference(p.main_group.new_file('Credits.txt'))
t.build_configurations.each do |c|
 c.build_settings.merge!({'GENERATE_INFOPLIST_FILE'=>'YES','PRODUCT_BUNDLE_IDENTIFIER'=>'com.shqipts.motionmint','INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription'=>'Save your finished Live Photo to Photos. Your original stays unchanged.','INFOPLIST_KEY_UIApplicationSceneManifest_Generation'=>'YES','INFOPLIST_KEY_UILaunchScreen_Generation'=>'YES','TARGETED_DEVICE_FAMILY'=>'1','ASSETCATALOG_COMPILER_APPICON_NAME'=>'AppIcon','MARKETING_VERSION'=>'1.4','CURRENT_PROJECT_VERSION'=>'5','SWIFT_VERSION'=>'5.0'})
end
p.save
s=Xcodeproj::XCScheme.new;s.configure_with_targets(t,nil);s.save_as(p.path,'MotionMint',true)

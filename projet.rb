require 'xcodeproj'
p = Xcodeproj::Project.new('Panneaux.xcodeproj')
app = p.new_target(:application, 'Panneaux', :ios, '16.0')
app.add_file_references([p.main_group.new_file('App.swift')])
t = p.new_target(:ui_test_bundle, 'Essais', :ios, '16.0')
t.add_file_references([p.main_group.new_file('Essai.swift')])
t.add_dependency(app)
{app => 'org.example.panneaux', t => 'org.example.panneaux.essais'}.each do |target, id|
  target.build_configurations.each do |c|
    c.build_settings.merge!('PRODUCT_BUNDLE_IDENTIFIER' => id, 'GENERATE_INFOPLIST_FILE' => 'YES',
      'SWIFT_VERSION' => '5.0', 'CODE_SIGNING_ALLOWED' => 'NO', 'TARGETED_DEVICE_FAMILY' => '1,2',
      'PRODUCT_NAME' => target.name,
      'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES',
      'INFOPLIST_KEY_UILaunchScreen_Generation' => 'YES')
  end
end
t.build_configurations.each { |c| c.build_settings['TEST_TARGET_NAME'] = 'Panneaux' }
p.save
s = Xcodeproj::XCScheme.new
s.configure_with_targets(app, t)
s.save_as(p.path, 'Panneaux', true)

#!/usr/bin/env python3
"""Configure the generated iOS platform without changing shared Flutter sources."""
import argparse
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MINIMUM_IOS = (15, 0)
MINIMUM_IOS_TEXT = "15.0"

REQUIRED = (
    "pubspec.yaml", "lib/main.dart", "lib/drive_route.dart",
    "lib/driving_screen.dart", "test/drive_route_test.dart",
    "assets/sounds/roadpro_ring.wav",
    "assets/images/roadpro_radio.png", "assets/images/roadpro_neon_convoy.png",
)

def check_source():
    absent = [name for name in REQUIRED if not (ROOT / name).is_file() or not (ROOT / name).stat().st_size]
    if absent:
        raise SystemExit("Eksik ROAD PRO dosyaları: " + ", ".join(absent))
    source = (ROOT / "lib/main.dart").read_text()
    if "class RoadProApp" not in source or "class MapScreen" not in source:
        raise SystemExit("lib/main.dart ROAD PRO kaynak dosyası değil.")
    print("ROAD PRO source and assets verified.")

def os_version(value):
    return tuple(int(part) for part in str(value).split("."))

def min_version(value):
    return value if os_version(value) >= MINIMUM_IOS else MINIMUM_IOS_TEXT

def configure():
    plist_path = ROOT / "ios/Runner/Info.plist"
    project = ROOT / "ios/Runner.xcodeproj/project.pbxproj"
    with plist_path.open("rb") as f:
        info = plistlib.load(f)
    info.update({
        "CFBundleDisplayName": "ROAD PRO",
        "NSMicrophoneUsageDescription": "Konvoy telsizinde konuşmak için mikrofon kullanılır.",
        "NSCameraUsageDescription": "Konvoy üyeleriyle paylaşmak için fotoğraf çekmenize izin verir.",
        "NSPhotoLibraryUsageDescription": "Konvoy üyeleriyle paylaşmak için galerinizden seçtiğiniz fotoğrafa erişir.",
        "NSLocationWhenInUseUsageDescription": "Sürüş navigasyonu ve izin verdiğinizde konvoyla canlı konum paylaşımı için konum kullanılır.",
    })
    # Foreground location only. Keep existing custom permissions, do not add blanket ATS exceptions.
    with plist_path.open("wb") as f:
        plistlib.dump(info, f, sort_keys=False)
    source = project.read_text()
    source, count = re.subn(r"(IPHONEOS_DEPLOYMENT_TARGET\s*=\s*)([0-9.]+)(;)",
                               lambda m: m[1] + min_version(m[2]) + m[3], source)
    if count == 0:
        raise SystemExit("Xcode deployment target not found; check generated iOS project.")
    project.write_text(source)
    framework = ROOT / "ios/Flutter/AppFrameworkInfo.plist"
    if framework.is_file():
        with framework.open("rb") as f:
            data = plistlib.load(f)
        if "MinimumOSVersion" in data:
            data["MinimumOSVersion"] = min_version(data["MinimumOSVersion"])
            with framework.open("wb") as f:
                plistlib.dump(data, f, sort_keys=False)

    # CocoaPods fallback: use foreground-only Geolocator permission in Pods if used.
    podfile = ROOT / "ios/Podfile"
    hook_marker = "# ROAD PRO foreground location permission"
    hook = """
    # ROAD PRO foreground location permission
    if target.name == 'geolocator_apple'
      target.build_configurations.each do |config|
        flags = Array(config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] || '$(inherited)')
        config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] = flags | ['BYPASS_PERMISSION_LOCATION_ALWAYS=1']
      end
    end
"""
    if podfile.is_file():
        text = podfile.read_text()
        text = re.sub(r"(?m)^\s*#?\s*platform :ios, ['\"]([0-9.]+)['\"]\s*$",
                      lambda m: "platform :ios, '" + min_version(m[1]) + "'", text, count=1)
        if hook_marker not in text:
            line = "flutter_additional_ios_build_settings(target)"
            if line not in text:
                raise SystemExit("Existing Podfile has custom post_install; add Geolocator foreground permission macro manually.")
            text = text.replace(line, line + "\n" + hook, 1)
        podfile.write_text(text)
    else:
        # Standard Flutter CocoaPods fallback; SwiftPM remains enabled where supported.
        podfile.write_text("""platform :ios, '15.0'
ENV['COCOAPODS_DISABLE_STATS'] = 'true'
project 'Runner', { 'Debug' => :debug, 'Profile' => :release, 'Release' => :release }

def flutter_root
  generated_xcode_build_settings_path = File.expand_path(File.join('..', 'Flutter', 'Generated.xcconfig'), __FILE__)
  unless File.exist?(generated_xcode_build_settings_path)
    raise "Run flutter pub get before pod install"
  end
  File.foreach(generated_xcode_build_settings_path) do |line|
    matches = line.match(/FLUTTER_ROOT=(.*)/)
    return matches[1].strip if matches
  end
  raise "FLUTTER_ROOT not found in Generated.xcconfig"
end

require File.expand_path(File.join('packages', 'flutter_tools', 'bin', 'podhelper'), flutter_root)
flutter_ios_podfile_setup

target 'Runner' do
  use_frameworks!
  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
  target 'RunnerTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
""" + hook + """  end
end
""")
    print("iOS permissions, deployment target and dependency fallback configured.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check-source", action="store_true")
    args = parser.parse_args()
    check_source()
    if not args.check_source:
        configure()

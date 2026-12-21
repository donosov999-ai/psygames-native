import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

Map<String, Object?> feedbackReportMetadata({
  required PackageInfo package,
  required Object device,
  required String platform,
}) {
  final installer = package.installerStore?.trim() ?? '';
  final normalized = installer.toLowerCase();
  final source = switch (normalized) {
    // package_info_plus на iOS отдаёт реальные значения installerStore:
    // com.apple.testflight, com.apple.simulator и com.apple (App Store).
    'testflight' || 'com.apple.testflight' => 'testflight',
    'appstore' || 'com.apple' || 'com.apple.appstore' => 'appstore',
    'com.apple.simulator' => 'simulator',
    'com.android.vending' => 'google_play',
    _ => 'unknown',
  };
  final channel = switch (source) {
    'testflight' => 'testflight',
    'appstore' => 'production',
    _ => 'unknown',
  };

  var model = 'unknown';
  var os = Platform.operatingSystem;
  if (device is IosDeviceInfo) {
    model = device.modelName.trim().isNotEmpty
        ? device.modelName.trim()
        : device.utsname.machine.trim().isNotEmpty
        ? device.utsname.machine.trim()
        : device.model.trim();
    os = '${device.systemName} ${device.systemVersion}'.trim();
  } else if (device is AndroidDeviceInfo) {
    model = device.model.trim();
    os = 'Android ${device.version.release}'.trim();
  }

  return {
    'platform': 'flutter-$platform',
    'app_version': package.version,
    'build_number': package.buildNumber,
    'install_source': source,
    'release_channel': channel,
    'device_model': model,
    'os': os,
  };
}

Future<Map<String, Object?>> loadFeedbackReportMetadata() async {
  final package = await PackageInfo.fromPlatform();
  final device = await DeviceInfoPlugin().deviceInfo;
  return feedbackReportMetadata(
    package: package,
    device: device,
    platform: Platform.operatingSystem,
  );
}

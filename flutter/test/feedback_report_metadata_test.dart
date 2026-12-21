import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:psygames_flutter/shell/feedback_report_metadata.dart';

void main() {
  final device = IosDeviceInfo.fromMap({
    'name': 'Test iPhone',
    'systemName': 'iOS',
    'systemVersion': '26.5',
    'model': 'iPhone',
    'modelName': 'iPhone 16 Pro',
    'localizedModel': 'iPhone',
    'freeDiskSize': 1,
    'totalDiskSize': 2,
    'isPhysicalDevice': true,
    'physicalRamSize': 8192,
    'availableRamSize': 4096,
    'isiOSAppOnMac': false,
    'isiOSAppOnVision': false,
    'utsname': {
      'sysname': 'Darwin',
      'nodename': 'test',
      'release': '25.5.0',
      'version': 'test',
      'machine': 'iPhone17,1',
    },
  });

  PackageInfo package({String? installer}) => PackageInfo(
    appName: 'PsyGames',
    packageName: 'com.psygames.app',
    version: '2.75.7',
    buildNumber: '178',
    installerStore: installer,
  );

  Map<String, Object?> report({String? installer}) => feedbackReportMetadata(
    package: package(installer: installer),
    device: device,
    platform: 'ios',
  );

  test(
    'native iOS report carries separate version, build, source, model and OS',
    () {
      // Реальное значение package_info_plus на iOS — 'com.apple.testflight'.
      final result = report(installer: 'com.apple.testflight');

      expect(result, {
        'platform': 'flutter-ios',
        'app_version': '2.75.7',
        'build_number': '178',
        'install_source': 'testflight',
        'release_channel': 'testflight',
        'device_model': 'iPhone 16 Pro',
        'os': 'iOS 26.5',
      });
    },
  );

  test('App Store build is production', () {
    final result = report(installer: 'com.apple');
    expect(result['install_source'], 'appstore');
    expect(result['release_channel'], 'production');
  });

  test('iOS simulator build keeps an unknown channel', () {
    final result = report(installer: 'com.apple.simulator');
    expect(result['install_source'], 'simulator');
    expect(result['release_channel'], 'unknown');
  });

  test('Google Play build keeps an unknown channel until confirmed', () {
    final result = report(installer: 'com.android.vending');
    expect(result['install_source'], 'google_play');
    expect(result['release_channel'], 'unknown');
  });

  test('an unconfirmed install channel stays unknown', () {
    final result = report();
    expect(result['install_source'], 'unknown');
    expect(result['release_channel'], 'unknown');
  });
}

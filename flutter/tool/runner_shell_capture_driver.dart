import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final path = Platform.environment['PSYGAMES_RUNNER_CAPTURE_DIR'];
  if (path == null || path.isEmpty) {
    throw StateError('Set PSYGAMES_RUNNER_CAPTURE_DIR to the evidence folder');
  }
  final folder = await Directory(path).create(recursive: true);
  await integrationDriver(
    onScreenshot: (name, image, [_]) async {
      if (!RegExp(r'^runner-[a-z]+$').hasMatch(name)) return false;
      await File('${folder.path}/$name.png').writeAsBytes(image);
      return true;
    },
    responseDataCallback: (_) {},
  );
}

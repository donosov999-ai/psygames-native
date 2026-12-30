import 'dart:js_interop';
import 'package:flutter/services.dart';

@JS('fetch')
external JSPromise<_Response> _fetch(JSString url);
@JS()
extension type _Response(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}
// The web unit binding has no asset handler. Use real Flutter-built files.
final AssetBundle actualTestBundle = _ActualWebBundle();

class _ActualWebBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    const base = String.fromEnvironment('SYNAPSE_TEST_ASSET_URL');
    if (base.isEmpty) throw StateError('Actual web asset server URL required');
    final response = await _fetch('$base/$key'.toJS).toDart;
    if (response.status != 200)
      throw StateError('Asset HTTP ${response.status}: $key');
    return ByteData.view((await response.arrayBuffer().toDart).toDart);
  }
}

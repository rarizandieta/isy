import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

const String _callback = '__isyMapsReady';

/// Inserta el script de Google Maps y espera a que avise que terminó.
Future<bool> loadMaps(String apiKey) {
  final done = Completer<bool>();
  void finish(bool ok) {
    if (!done.isCompleted) done.complete(ok);
  }

  globalContext[_callback] = (() => finish(true)).toJS;
  final script = web.HTMLScriptElement()
    ..async = true
    ..src = Uri.https('maps.googleapis.com', '/maps/api/js', {
      'key': apiKey,
      'callback': _callback,
    }).toString();
  script.onerror = ((JSAny? _) {
    script.remove();
    finish(false);
  }).toJS;
  web.document.head!.append(script);
  return done.future;
}

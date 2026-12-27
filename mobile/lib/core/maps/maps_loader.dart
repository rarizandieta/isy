import 'package:flutter/foundation.dart';

import 'maps_loader_stub.dart' if (dart.library.js_interop) 'maps_loader_web.dart' as platform;

/// Clave de Google Maps. Vive en `mobile/env.json` (no versionado) y se pasa con
/// `--dart-define-from-file=env.json`; ver `env.example.json`.
const String _mapsApiKey = String.fromEnvironment('MAPS_API_KEY');

Future<bool>? _loading;

/// Deja Google Maps listo para usarse; `false` si no hay clave o no se pudo cargar.
///
/// - Web: descarga el script de Google Maps una sola vez.
/// - iOS: la clave la registra `AppDelegate.swift`; crear un mapa sin ella cierra la app.
/// - Android: la clave también puede venir de `local.properties`, que Dart no ve, así
///   que no se bloquea (sin clave el mapa sale en blanco, pero no falla).
Future<bool> ensureMapsReady() async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return true;
  if (_mapsApiKey.isEmpty) return false;
  final ready = await (_loading ??= platform.loadMaps(_mapsApiKey));
  if (!ready) _loading = null; // Permite reintentar (p. ej. al volver la conexión).
  return ready;
}

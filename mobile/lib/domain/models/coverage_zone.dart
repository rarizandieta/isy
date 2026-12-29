/// Sector dentro de un condado. Si tiene [polygon] se puede resaltar su área en
/// el mapa; si no (aún no dibujado), solo se marca desde la lista.
class CoverageSector {
  final int id;
  final int zoneId;

  /// Nombre del condado (solo viene en la cobertura de una tienda).
  final String? zoneName;
  final String code;
  final String name;
  final int position;
  final double? latitude;
  final double? longitude;

  /// Vértices (lat, lng) del área del sector, o vacío si no está dibujado.
  final List<({double lat, double lng})> polygon;

  const CoverageSector({
    required this.id,
    required this.zoneId,
    this.zoneName,
    required this.code,
    required this.name,
    required this.position,
    this.latitude,
    this.longitude,
    this.polygon = const [],
  });

  bool get hasArea => polygon.length >= 3;

  factory CoverageSector.fromJson(Map<String, dynamic> json) {
    final raw = json['polygon'];
    return CoverageSector(
      id: CoverageZone._toInt(json['id']),
      zoneId: CoverageZone._toInt(json['zoneId']),
      zoneName: json['zoneName'] as String?,
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      position: CoverageZone._toInt(json['position']),
      latitude: json['latitude'] == null ? null : CoverageZone._toDouble(json['latitude']),
      longitude: json['longitude'] == null ? null : CoverageZone._toDouble(json['longitude']),
      polygon: raw is List
          ? [
              for (final p in raw)
                if (p is List && p.length >= 2)
                  (lat: CoverageZone._toDouble(p[0]), lng: CoverageZone._toDouble(p[1])),
            ]
          : const [],
    );
  }
}

/// Etiquetas de cobertura, una por condado: "Condado Florenza (todo)" para los
/// completos y "Condado Florenza · Venecia, Rímini" para los sectores sueltos.
List<String> buildCoverageSummary({
  required Iterable<String> zoneNames,
  required Iterable<CoverageSector> sectors,
}) {
  final bySector = <String, List<CoverageSector>>{};
  for (final s in sectors) {
    bySector.putIfAbsent(s.zoneName ?? 'Sectores', () => []).add(s);
  }
  return [
    for (final name in zoneNames) '$name (todo)',
    for (final e in bySector.entries) '${e.key} · ${e.value.map((s) => s.name).join(', ')}',
  ];
}

/// Condado (catálogo fijo). El vendedor marca cuáles cubre completos o solo
/// algunos de sus [sectors]. Las coordenadas sirven para centrar el mapa. Ids
/// como STRING desde el backend; se normalizan a int.
class CoverageZone {
  final int id;
  final String code;
  final String name;
  final double latitude;
  final double longitude;

  /// Sectores del condado (vacío si el condado aún no se ha dividido).
  final List<CoverageSector> sectors;

  const CoverageZone({
    required this.id,
    required this.code,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.sectors = const [],
  });

  factory CoverageZone.fromJson(Map<String, dynamic> json) {
    final raw = json['sectors'];
    return CoverageZone(
      id: _toInt(json['id']),
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      sectors: raw is List
          ? raw.whereType<Map<String, dynamic>>().map(CoverageSector.fromJson).toList()
          : const [],
    );
  }

  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }
}

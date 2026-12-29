import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/models/coverage_zone.dart';

const Color _kCovered = Color(0xFF2E7D32);

/// Selector de cobertura de la Mini Tienda: un mapa con los sectores resaltados
/// (verde = cubierto, gris = no) y una tarjeta por condado con el interruptor
/// "Todo el condado" y los sectores como chips.
///
/// - Condado completo (`selectedZoneIds`): incluye todos sus sectores, también los
///   que se agreguen después.
/// - Sectores sueltos (`selectedSectorIds`): solo esos, para condados no completos.
class CoveragePicker extends StatefulWidget {
  const CoveragePicker({
    super.key,
    required this.zones,
    required this.selectedZoneIds,
    required this.selectedSectorIds,
    required this.onToggleZone,
    required this.onToggleSector,
  });

  final List<CoverageZone> zones;
  final Set<int> selectedZoneIds;
  final Set<int> selectedSectorIds;
  final ValueChanged<CoverageZone> onToggleZone;
  final void Function(CoverageZone zone, CoverageSector sector) onToggleSector;

  @override
  State<CoveragePicker> createState() => _CoveragePickerState();
}

class _CoveragePickerState extends State<CoveragePicker> {
  GoogleMapController? _map;

  bool _covered(CoverageZone z, CoverageSector s) =>
      widget.selectedZoneIds.contains(z.id) || widget.selectedSectorIds.contains(s.id);

  /// Resumen "Condado Florenza (todo) · Condado X: Venecia, Rímini".
  String get _summary {
    final parts = <String>[];
    for (final z in widget.zones) {
      if (widget.selectedZoneIds.contains(z.id)) {
        parts.add('${z.name} (todo)');
      } else {
        final names = z.sectors.where((s) => widget.selectedSectorIds.contains(s.id)).map((s) => s.name);
        if (names.isNotEmpty) parts.add('${z.name}: ${names.join(', ')}');
      }
    }
    return parts.isEmpty ? 'Aún no marcas ninguna zona' : parts.join(' · ');
  }

  /// Centra la cámara en los vértices dados (con un margen).
  Future<void> _focus(List<LatLng> points) async {
    final c = _map;
    if (c == null || points.isEmpty) return;
    if (points.length == 1) {
      await c.animateCamera(CameraUpdate.newLatLngZoom(points.first, 17));
      return;
    }
    var minLat = points.first.latitude, maxLat = minLat;
    var minLng = points.first.longitude, maxLng = minLng;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    await c.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng)),
        36,
      ),
    );
  }

  void _toggleSector(CoverageZone z, CoverageSector s) {
    final willSelect = !_covered(z, s);
    widget.onToggleSector(z, s);
    if (willSelect) _focus(_pointsOf(s));
  }

  /// Vértices del sector si tiene área; si solo tiene punto, ese punto.
  List<LatLng> _pointsOf(CoverageSector s) {
    if (s.hasArea) return [for (final p in s.polygon) LatLng(p.lat, p.lng)];
    if (s.latitude != null && s.longitude != null) return [LatLng(s.latitude!, s.longitude!)];
    return const [];
  }

  /// Encuadra todo el mapa (sectores y condados) al crearse.
  void _fitAll() {
    final pts = <LatLng>[
      for (final z in widget.zones) ...[
        if (z.sectors.isEmpty) LatLng(z.latitude, z.longitude),
        for (final s in z.sectors) ..._pointsOf(s),
      ],
    ];
    _focus(pts);
  }

  Set<Polygon> _polygons() {
    return {
      for (final z in widget.zones)
        for (final s in z.sectors)
          if (s.hasArea)
            Polygon(
              polygonId: PolygonId('s${s.id}'),
              points: _pointsOf(s),
              fillColor: (_covered(z, s) ? _kCovered : Colors.blueGrey).withValues(alpha: _covered(z, s) ? 0.38 : 0.16),
              strokeColor: _covered(z, s) ? _kCovered : Colors.blueGrey,
              strokeWidth: _covered(z, s) ? 3 : 2,
              consumeTapEvents: true,
              onTap: widget.selectedZoneIds.contains(z.id) ? null : () => _toggleSector(z, s),
            ),
    };
  }

  /// Pin con el nombre en cada sector con área; y un pin por condado sin sectores.
  Set<Marker> _markers() {
    return {
      for (final z in widget.zones)
        if (z.sectors.isEmpty)
          Marker(
            markerId: MarkerId('z${z.id}'),
            position: LatLng(z.latitude, z.longitude),
            infoWindow: InfoWindow(title: z.name),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              widget.selectedZoneIds.contains(z.id) ? BitmapDescriptor.hueGreen : BitmapDescriptor.hueRose,
            ),
            onTap: () => widget.onToggleZone(z),
          )
        else
          for (final s in z.sectors)
            if (s.latitude != null && s.longitude != null)
              Marker(
                markerId: MarkerId('s${s.id}'),
                position: LatLng(s.latitude!, s.longitude!),
                infoWindow: InfoWindow(title: s.name, snippet: z.name),
                alpha: 0.9,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  _covered(z, s) ? BitmapDescriptor.hueGreen : BitmapDescriptor.hueAzure,
                ),
                onTap: widget.selectedZoneIds.contains(z.id) ? null : () => _toggleSector(z, s),
              ),
    };
  }

  Widget _mapView() {
    final zones = widget.zones;
    final lat = zones.map((z) => z.latitude).reduce((a, b) => a + b) / zones.length;
    final lng = zones.map((z) => z.longitude).reduce((a, b) => a + b) / zones.length;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 260,
        child: GoogleMap(
          initialCameraPosition: CameraPosition(target: LatLng(lat, lng), zoom: 15),
          onMapCreated: (c) {
            _map = c;
            // Espera al primer layout del mapa para que el encuadre tenga tamaño.
            Future<void>.delayed(const Duration(milliseconds: 400), () {
              if (mounted) _fitAll();
            });
          },
          polygons: _polygons(),
          markers: _markers(),
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.zones.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          'No se pudieron cargar las zonas de cobertura.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _mapView(),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_outline, size: 18, color: _kCovered),
            const SizedBox(width: 6),
            Expanded(
              child: Text(_summary, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Toca un sector en el mapa o márcalo en la lista.',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 10),
        for (final z in widget.zones) _zoneCard(context, z),
      ],
    );
  }

  Widget _zoneCard(BuildContext context, CoverageZone z) {
    final scheme = Theme.of(context).colorScheme;
    final full = widget.selectedZoneIds.contains(z.id);
    final hasSectors = z.sectors.isNotEmpty;
    final partial = !full && z.sectors.any((s) => widget.selectedSectorIds.contains(s.id));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: full || partial ? _kCovered.withValues(alpha: 0.6) : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            value: full,
            onChanged: (_) {
              widget.onToggleZone(z);
              if (!full) {
                final pts = [for (final s in z.sectors) ..._pointsOf(s)];
                _focus(pts.isEmpty ? [LatLng(z.latitude, z.longitude)] : pts);
              }
            },
            title: Text(z.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              full
                  ? (hasSectors ? 'Todo el condado (incluye sectores futuros)' : 'Todo el condado')
                  : hasSectors
                      ? 'Marca todo el condado o elige sectores'
                      : 'Marca si entregas en este condado',
              style: const TextStyle(fontSize: 12),
            ),
            activeThumbColor: _kCovered,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          if (hasSectors)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in z.sectors)
                    FilterChip(
                      label: Text(s.name),
                      // Sin área dibujada: en el mapa solo se marca el pin.
                      avatar: s.hasArea ? null : const Icon(Icons.place_outlined, size: 16),
                      tooltip: s.hasArea ? null : 'Solo se marca el punto en el mapa',
                      selected: _covered(z, s),
                      selectedColor: _kCovered.withValues(alpha: 0.22),
                      checkmarkColor: _kCovered,
                      // Con el condado completo los sectores ya están incluidos.
                      onSelected: full ? null : (_) => _toggleSector(z, s),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

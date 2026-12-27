import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_gate.dart';

/// Centro inicial cuando aún no hay un punto elegido: Condado Florenza.
const LatLng _kDefaultCenter = LatLng(14.5455, -90.3840);
const double _kPinSize = 48;

/// Elegir un punto en el mapa: el pin queda fijo en el centro y se mueve el mapa
/// debajo. Devuelve el [LatLng] confirmado al cerrar, o null si se cancela.
class LocationPickerView extends StatefulWidget {
  const LocationPickerView({super.key, this.initial});
  final LatLng? initial;

  @override
  State<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<LocationPickerView> {
  GoogleMapController? _map;
  late LatLng _center = widget.initial ?? _kDefaultCenter;
  bool _locating = false;

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) => setState(() => _map = controller);

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    String? error;
    try {
      error = await _moveToCurrentLocation();
    } catch (_) {
      error = 'No pudimos obtener tu ubicación. Mueve el mapa para elegir el punto.';
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  /// Centra el mapa en el dispositivo. Devuelve el mensaje de error, o null si salió bien.
  Future<String?> _moveToCurrentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Activa la ubicación de tu dispositivo.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return 'Sin permiso de ubicación. Puedes mover el mapa para elegir el punto.';
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)),
    );
    if (!mounted) return null;
    await _map?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(position.latitude, position.longitude), 18),
    );
    return null;
  }

  Widget _mapWithPin(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(target: _center, zoom: widget.initial == null ? 15 : 18),
          onMapCreated: _onMapCreated,
          onCameraMove: (position) => _center = position.target,
          onTap: (point) => _map?.animateCamera(CameraUpdate.newLatLng(point)),
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
        ),
        // La punta del pin (su borde inferior) coincide con el centro del mapa.
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.only(bottom: _kPinSize),
            child: Icon(Icons.location_pin, size: _kPinSize, color: Theme.of(context).colorScheme.primary),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _map != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Elige la ubicación')),
      body: Column(
        children: [
          Expanded(child: MapGate(builder: _mapWithPin)),
          // Los botones van fuera del mapa: en web, el mapa se queda con los toques encima de él.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Mueve el mapa hasta que el pin quede en tu puerta.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: ready && !_locating ? _useCurrentLocation : null,
                    icon: _locating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: const Text('Usar mi ubicación actual'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: ready ? () => Navigator.pop(context, _center) : null,
                    child: const Text('Confirmar ubicación'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

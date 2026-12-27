import 'package:flutter/material.dart';

import '../../core/maps/maps_loader.dart';

/// Construye el mapa solo cuando Google Maps está listo; si no, muestra un aviso.
class MapGate extends StatefulWidget {
  const MapGate({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  State<MapGate> createState() => _MapGateState();
}

class _MapGateState extends State<MapGate> {
  late Future<bool> _ready = ensureMapsReady();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<bool>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data == true) return widget.builder(context);
        return ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.map_outlined, size: 40, color: scheme.onSurfaceVariant),
                const SizedBox(height: 8),
                const Text('El mapa no está disponible'),
                TextButton(
                  onPressed: () => setState(() => _ready = ensureMapsReady()),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

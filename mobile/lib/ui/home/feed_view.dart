import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../services/services_feed_view.dart' show ServicesFeedList;
import '../shared/widgets/isy_logo.dart';
import 'feed_view_model.dart';
import 'products_feed.dart';

/// Pestaña "Inicio": saludo, buscador y dos chips: "Mini Tiendas" (productos
/// publicados de tiendas activas, `GET /feed`) y "Servicios" (servicios
/// publicados, `GET /service-feed`). Ambos feeds se mantienen vivos al cambiar.
class FeedView extends StatelessWidget {
  const FeedView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => FeedViewModel(ctx.read<StoreRepository>()),
      child: const _FeedScreen(),
    );
  }
}

/// Tipo de publicaciones que muestra el feed.
enum _FeedKind {
  stores('Mini Tiendas', Icons.storefront_rounded, 'Buscar productos o tiendas…',
      'Descubre lo que venden las tiendas cerca de ti'),
  services('Servicios', Icons.handyman_rounded, 'Buscar servicios o proveedores…',
      'Encuentra a quién te ayude con lo que necesitas');

  const _FeedKind(this.label, this.icon, this.hint, this.tagline);
  final String label;
  final IconData icon;
  final String hint;
  final String tagline;
}

class _FeedScreen extends StatefulWidget {
  const _FeedScreen();

  @override
  State<_FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<_FeedScreen> {
  final _search = TextEditingController();
  _FeedKind _kind = _FeedKind.stores;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Servicios filtra lo cargado al momento; productos y tiendas buscan en el servidor.
  void _onSearchChanged(String text) {
    setState(() {});
    context.read<FeedViewModel>().search(text);
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text;
    return Scaffold(
      appBar: AppBar(
        title: const IsyLogo(fontSize: 24),
        actions: [
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No tienes notificaciones nuevas')),
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: IndexedStack(
              index: _kind.index,
              children: [const ProductsFeedBody(), ServicesFeedList(query: query)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = context.select<AuthRepository, String?>((a) => a.currentUser?.fullName);
    final first = (name ?? '').trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            first.isEmpty ? '¡Hola!' : '¡Hola, $first!',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _kind.tagline,
              key: ValueKey(_kind),
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: _kind.hint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _search.clear();
                        _onSearchChanged('');
                      },
                    ),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              contentPadding: EdgeInsets.zero,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          _kindChips(scheme),
        ],
      ),
    );
  }

  /// Los dos chips del feed, a lo ancho, con el seleccionado relleno.
  Widget _kindChips(ColorScheme scheme) {
    Widget chip(_FeedKind kind) {
      final on = _kind == kind;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () => setState(() => _kind = kind),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              height: 42,
              decoration: BoxDecoration(
                color: on ? scheme.primary : scheme.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? scheme.primary : scheme.outlineVariant),
                boxShadow: on
                    ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(kind.icon, size: 19, color: on ? scheme.onPrimary : scheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    kind.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: on ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(children: [chip(_FeedKind.stores), const SizedBox(width: 10), chip(_FeedKind.services)]);
  }
}

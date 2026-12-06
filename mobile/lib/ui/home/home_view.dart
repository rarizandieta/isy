import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/auth_repository.dart';
import '../../domain/models/profile.dart';
import '../account/account_view.dart';
import '../services/services_feed_view.dart';
import '../shopping/carts_view.dart';
import '../shopping/orders_view.dart';
import '../shopping/shopping_state.dart';
import 'feed_view.dart';

/// Pantalla principal tras iniciar sesión: contenedor con la barra de
/// navegación inferior (Inicio, Explorar, Mensajes, Cuenta). Cada pestaña es una
/// pantalla completa (con su propio Scaffold) y se mantiene viva al cambiar de
/// pestaña gracias al [IndexedStack].
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _index = 0;
  ProfileType? _tabsFor;

  static const _tabs = [
    FeedView(),
    ServicesFeedView(),
    _ComingSoon(
      title: 'Mensajes',
      icon: Icons.chat_bubble_outline,
      message: 'Pronto podrás chatear con las tiendas desde aquí.',
    ),
    AccountView(),
  ];

  @override
  Widget build(BuildContext context) {
    final type = context.select<AuthRepository, ProfileType?>((a) => a.activeProfile?.type);
    // Al cambiar de perfil la barra cambia de pestañas: se vuelve a Inicio.
    if (_tabsFor != type) {
      _tabsFor = type;
      _index = 0;
    }
    if (type == ProfileType.buyer) return _buyer(context);
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Mensajes',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Cuenta',
          ),
        ],
      ),
    );
  }

  /// Barra del COMPRADOR (mock): Inicio, Explorar, Carritos, Pedidos, Cuenta,
  /// con contadores de carritos y pedidos activos.
  Widget _buyer(BuildContext context) {
    final shopping = context.watch<ShoppingState>();
    Widget badge(int n, Widget icon) => n > 0 ? Badge(label: Text('$n'), child: icon) : icon;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const FeedView(),
          const ServicesFeedView(),
          Scaffold(
            appBar: AppBar(title: const Text('Mi Carrito')),
            body: CartsView(onGoToExplore: () => setState(() => _index = 0)),
          ),
          Scaffold(appBar: AppBar(title: const Text('Mis Pedidos')), body: const OrdersView()),
          const AccountView(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          const NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: badge(shopping.activeCartsCount, const Icon(Icons.shopping_cart_outlined)),
            selectedIcon: badge(shopping.activeCartsCount, const Icon(Icons.shopping_cart)),
            label: 'Carritos',
          ),
          NavigationDestination(
            icon: badge(shopping.activeOrdersCount, const Icon(Icons.receipt_long_outlined)),
            selectedIcon: badge(shopping.activeOrdersCount, const Icon(Icons.receipt_long)),
            label: 'Pedidos',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Cuenta',
          ),
        ],
      ),
    );
  }
}

/// Marcador de posición para pestañas aún no implementadas (Explorar/Mensajes).
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.title, required this.icon, required this.message});

  final String title;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: scheme.onSurfaceVariant),
              const SizedBox(height: 16),
              Text('Próximamente', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


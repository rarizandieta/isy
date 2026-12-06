import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/shopping_models.dart';
import 'order_detail_view.dart';
import 'shopping_state.dart';
import 'shopping_ui.dart';

/// Pedidos con pestañas Activos / Completados / Cancelados (réplica del mock
/// `OrdersListScreen`). Con [received] muestra los pedidos que recibe la tienda
/// del perfil vendedor activo (bandeja del vendedor).
class OrdersView extends StatefulWidget {
  const OrdersView({super.key, this.showAppBar = false, this.received = false});
  final bool showAppBar;
  final bool received;

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: OrderGroup.values.length, vsync: this);
  final Map<OrderGroup, List<OrderSummary>> _items = {};
  OrderCounts _counts = const OrderCounts();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Carga los tres grupos (un pedido por grupo cambia de pestaña al avanzar).
  Future<void> _load() async {
    final repo = context.read<ShoppingRepository>();
    final shopping = widget.received ? null : context.read<ShoppingState>();
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final results = await Future.wait([
      for (final g in OrderGroup.values)
        widget.received ? repo.listReceivedOrders(group: g) : repo.listMyOrders(group: g),
    ]);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < OrderGroup.values.length; i++) {
        switch (results[i]) {
          case Ok(:final value):
            _items[OrderGroup.values[i]] = value.items;
            _counts = value.counts;
          case Err(:final failure):
            _error = messageFor(failure);
        }
      }
      _loading = false;
    });
    shopping?.setActiveOrders(_counts.active);
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: _tabs,
            tabs: [for (final g in OrderGroup.values) Tab(text: '${g.label} (${_counts.of(g)})')],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabs,
                  children: [for (final g in OrderGroup.values) _list(g)],
                ),
        ),
      ],
    );
    if (!widget.showAppBar) return body;
    return Scaffold(appBar: AppBar(title: Text(widget.received ? 'Pedidos recibidos' : 'Mis Pedidos')), body: body);
  }

  Widget _list(OrderGroup g) {
    final items = _items[g] ?? const <OrderSummary>[];
    final scheme = Theme.of(context).colorScheme;
    final emptyText = switch (g) {
      OrderGroup.active => widget.received ? 'No tienes pedidos por atender.' : 'No tienes pedidos activos en curso.',
      OrderGroup.completed => 'No tienes pedidos completados aún.',
      OrderGroup.cancelled => 'No tienes pedidos cancelados.',
    };
    return RefreshIndicator(
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(
              children: [
                SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                Icon(Icons.receipt_long_outlined, size: 64, color: scheme.onSurfaceVariant.withValues(alpha: 0.6)),
                const SizedBox(height: 12),
                Text(
                  _error ?? emptyText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _OrderCard(
                order: items[i],
                onTap: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(builder: (_) => OrderDetailView(orderId: items[i].id)),
                  );
                  if (mounted) await _load();
                },
              ),
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final OrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '#${order.orderNumber}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: scheme.primary),
                    ),
                  ),
                  OrderStatusChip(status: order.status),
                ],
              ),
              const SizedBox(height: 10),
              _storeRow(scheme),
              const Divider(height: 20),
              _footer(scheme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _storeRow(ColorScheme scheme) {
    return Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: scheme.primaryContainer.withValues(alpha: 0.5),
          child: Icon(Icons.storefront, size: 16, color: scheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.storeName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              Text(
                '${order.itemsCount} ${order.itemsCount == 1 ? 'producto' : 'productos'} · ${order.fulfillmentType.label}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Text(formatQ(order.total), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kMoneyGreen)),
      ],
    );
  }

  Widget _footer(ColorScheme scheme) {
    return Row(
      children: [
        Expanded(
          child: Text(
            order.createdAt == null ? '' : formatDateTime(order.createdAt!),
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
        ),
        Text('Rastrear y ver detalle', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: scheme.primary)),
        Icon(Icons.chevron_right, size: 18, color: scheme.primary),
      ],
    );
  }
}

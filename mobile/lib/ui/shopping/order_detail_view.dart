import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/shopping_models.dart';
import 'shopping_state.dart';
import 'shopping_ui.dart';

/// Detalle y seguimiento de un pedido (réplica del mock `OrderDetailScreen`).
/// Sirve al comprador y al vendedor: los botones salen de `allowedActions`.
class OrderDetailView extends StatefulWidget {
  const OrderDetailView({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderDetailView> createState() => _OrderDetailViewState();
}

class _OrderDetailViewState extends State<OrderDetailView> {
  OrderDetail? _order;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await context.read<ShoppingRepository>().getOrder(widget.orderId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case Ok(:final value):
          _order = value;
          _error = null;
        case Err(:final failure):
          _error = messageFor(failure);
      }
    });
  }

  /// Ejecuta una acción; pide referencia (pagar) o motivo (rechazar / cancelar).
  Future<void> _run(OrderAction action) async {
    final order = _order!;
    String? note;
    String? reference;
    if (action == OrderAction.pay) {
      reference = await _askText(
        title: 'Informar pago',
        label: order.paymentMethod == PaymentMethod.card ? 'Número de voucher' : 'Número de boleta o referencia',
        confirm: 'Enviar',
        required: true,
      );
      if (reference == null) return;
    } else if (action == OrderAction.reject || (action == OrderAction.cancel && order.isSeller)) {
      note = await _askText(
        title: action == OrderAction.reject ? 'Rechazar pedido' : 'Cancelar pedido',
        label: 'Motivo para el comprador',
        confirm: action == OrderAction.reject ? 'Rechazar' : 'Cancelar pedido',
        required: true,
        destructive: true,
      );
      if (note == null) return;
    } else if (action == OrderAction.cancel) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancelar pedido'),
          content: const Text('¿Seguro que quieres cancelar este pedido? La tienda será notificada.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Volver')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancelar pedido'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final shopping = order.isSeller ? null : context.read<ShoppingState>();
    final result =
        await context.read<ShoppingRepository>().runAction(order.id, action, note: note, reference: reference);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok(:final value):
        setState(() => _order = value);
        showSnack(context, 'Pedido actualizado: ${value.status.label}');
        shopping?.refresh();
      case Err(:final failure):
        showSnack(context, messageFor(failure));
    }
  }

  Future<String?> _askText({
    required String title,
    required String label,
    required String confirm,
    bool required = false,
    bool destructive = false,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: title,
        label: label,
        confirm: confirm,
        required: required,
        destructive: destructive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      appBar: AppBar(title: Text(order == null ? 'Pedido' : 'Pedido #${order.orderNumber}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : order == null
              ? BigEmptyState(
                  icon: Icons.error_outline,
                  title: 'No se pudo cargar el pedido',
                  message: _error ?? 'Intenta de nuevo.',
                  actionLabel: 'Reintentar',
                  actionIcon: Icons.refresh,
                  onAction: () {
                    setState(() => _loading = true);
                    _load();
                  },
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _StatusBanner(order: order),
                      const SizedBox(height: 20),
                      const SectionTitle('Línea de tiempo del pedido'),
                      OutlinedCard(child: _Timeline(order: order)),
                      if (order.history.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const SectionTitle('Historial'),
                        OutlinedCard(child: _History(events: order.history)),
                      ],
                      const SizedBox(height: 20),
                      const SectionTitle('Productos comprados'),
                      OutlinedCard(child: _Items(items: order.items)),
                      const SizedBox(height: 20),
                      const SectionTitle('Detalles de entrega y pago'),
                      OutlinedCard(child: _Details(order: order)),
                      const SizedBox(height: 20),
                      ..._actions(order),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
    );
  }

  List<Widget> _actions(OrderDetail order) {
    final scheme = Theme.of(context).colorScheme;
    final primary = order.allowedActions.where((a) => !a.isDestructive).toList();
    final destructive = order.allowedActions.where((a) => a.isDestructive).toList();
    String label(OrderAction a) => switch (a) {
          OrderAction.dispatch when order.fulfillmentType == FulfillmentType.shipping => 'Marcar enviado',
          OrderAction.dispatch => 'Enviar con repartidor',
          _ => a.label,
        };
    return [
      for (final a in primary)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _busy ? null : () => _run(a),
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(label(a)),
          ),
        ),
      for (final a in destructive)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              foregroundColor: scheme.error,
              side: BorderSide(color: scheme.error),
            ),
            onPressed: _busy ? null : () => _run(a),
            child: Text(label(a)),
          ),
        ),
    ];
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final color = order.status.color;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.18),
            child: Icon(order.status.icon, color: color, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ESTADO ACTUAL',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: color),
                ),
                const SizedBox(height: 2),
                Text(order.status.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text('Tienda: ${order.storeName}', style: const TextStyle(fontSize: 13)),
                if (order.createdAt != null)
                  Text(
                    'Realizado: ${formatDateTime(order.createdAt!)}',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 pasos del mock: Confirmado → En preparación → Listo / En camino / Enviado → Entregado.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});
  final OrderDetail order;

  static int _stepOf(OrderStatus s) => switch (s) {
        OrderStatus.confirmed => 0,
        OrderStatus.preparing => 1,
        OrderStatus.readyForPickup || OrderStatus.outForDelivery || OrderStatus.shipped => 2,
        OrderStatus.delivered => 3,
        _ => -1,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final third = switch (order.fulfillmentType) {
      FulfillmentType.pickup => OrderStatus.readyForPickup,
      FulfillmentType.delivery => OrderStatus.outForDelivery,
      FulfillmentType.shipping => OrderStatus.shipped,
    };
    final steps = [OrderStatus.confirmed, OrderStatus.preparing, third, OrderStatus.delivered];
    final current = _stepOf(order.status);
    final cancelled = order.status.isCancelled;
    return Column(
      children: [
        if (current < 0 && !cancelled)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              order.status == OrderStatus.pendingPayment && order.paymentMethod != PaymentMethod.cash
                  ? 'Esperando que informes tu pago para que la tienda lo verifique.'
                  : 'Esperando la confirmación de la tienda.',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
        if (cancelled)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Este pedido fue ${order.status == OrderStatus.rejected ? 'rechazado' : 'cancelado'}.',
              style: TextStyle(fontSize: 13, color: scheme.error, fontWeight: FontWeight.w600),
            ),
          ),
        for (var i = 0; i < steps.length; i++)
          _TimelineStep(
            status: steps[i],
            done: !cancelled && (i < current || current == steps.length - 1),
            current: !cancelled && i == current && current != steps.length - 1,
            last: i == steps.length - 1,
            at: _reachedAt(steps[i]),
          ),
      ],
    );
  }

  DateTime? _reachedAt(OrderStatus s) {
    for (final e in order.history.reversed) {
      if (e.status == s) return e.at;
    }
    return null;
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({required this.status, required this.done, required this.current, required this.last, this.at});
  final OrderStatus status;
  final bool done;
  final bool current;
  final bool last;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grey = scheme.outlineVariant;
    final color = done ? kMoneyGreen : (current ? scheme.primary : grey);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: done || current ? color : scheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                ),
                child: Icon(done ? Icons.check : status.icon, size: 15, color: done || current ? Colors.white : grey),
              ),
              if (!last) Expanded(child: Container(width: 2, color: done ? kMoneyGreen : grey)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: done || current ? FontWeight.bold : FontWeight.normal,
                      color: done || current ? null : scheme.onSurfaceVariant,
                    ),
                  ),
                  if (at != null && (done || current))
                    Text(formatDateTime(at!), style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Historial real (eventos del backend), del más reciente al más antiguo.
class _History extends StatelessWidget {
  const _History({required this.events});
  final List<OrderEvent> events;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final list = events.reversed.toList();
    return Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const Divider(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(list[i].status.icon, size: 18, color: list[i].status.color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(list[i].status.label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                    if (list[i].note != null) Text(list[i].note!, style: const TextStyle(fontSize: 13)),
                    Text(
                      [
                        list[i].bySeller ? 'Tienda' : 'Comprador',
                        if (list[i].at != null) formatDateTime(list[i].at!),
                      ].join(' · '),
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Items extends StatelessWidget {
  const _Items({required this.items});
  final List<OrderItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 20),
          Row(
            children: [
              ProductThumb(imageUrl: items[i].imageUrl, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(items[i].name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text(
                      '${items[i].quantity} x ${formatQ(items[i].unitPrice)}'
                      '${items[i].unitName == null ? '' : ' / ${items[i].unitName}'}',
                      style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Text(formatQ(items[i].lineTotal), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final addr = order.deliveryAddress;
    Widget info(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        info('Modalidad', order.fulfillmentType.label),
        if (addr != null)
          info(
            'Dirección',
            [
              '${addr.label}: ${addr.fullAddress}',
              if (addr.reference != null) 'Ref: ${addr.reference}',
              'Contacto: ${addr.contactName}${addr.phone == null ? '' : ' · ${addr.phone}'}',
            ].join('\n'),
          ),
        info(
          'Método de pago',
          order.paymentReference == null
              ? order.paymentMethod.label
              : '${order.paymentMethod.label} · Ref. ${order.paymentReference}',
        ),
        if (order.notes != null) info('Instrucciones', order.notes!),
        const Divider(height: 16),
        AmountRow('Subtotal', formatQ(order.subtotal)),
        const SizedBox(height: 6),
        AmountRow('Costo de entrega', order.deliveryFee == 0 ? 'Gratis' : formatQ(order.deliveryFee)),
        const Divider(height: 20),
        AmountRow('Total', formatQ(order.total), big: true, valueColor: kMoneyGreen),
      ],
    );
  }
}

/// Diálogo con un campo de texto (referencia de pago o motivo).
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.confirm,
    required this.required,
    required this.destructive,
  });

  final String title;
  final String label;
  final String confirm;
  final bool required;
  final bool destructive;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valid = !widget.required || _ctrl.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: widget.destructive ? 500 : 120,
        maxLines: widget.destructive ? 3 : 1,
        minLines: 1,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: widget.label, border: const OutlineInputBorder()),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
        FilledButton(
          style: widget.destructive ? FilledButton.styleFrom(backgroundColor: scheme.error) : null,
          onPressed: valid ? () => Navigator.pop(context, _ctrl.text.trim()) : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

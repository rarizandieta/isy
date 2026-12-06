import 'package:flutter/material.dart';

import '../../domain/models/shopping_models.dart';
import 'order_detail_view.dart';
import 'shopping_ui.dart';

/// Confirmación tras el checkout (réplica del mock `OrderSuccessScreen`).
class OrderSuccessView extends StatelessWidget {
  const OrderSuccessView({super.key, required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pendingPayment = order.status == OrderStatus.pendingPayment && order.paymentMethod != PaymentMethod.cash;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(color: kMoneyGreen.withValues(alpha: 0.10), shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(color: kMoneyGreen, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 46),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('¡Pedido enviado!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  pendingPayment
                      ? 'Tu orden llegó a ${order.storeName}. Informa tu pago desde el detalle para que la tienda lo verifique.'
                      : 'Tu orden ha sido enviada a ${order.storeName} y ya se está procesando.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant, height: 1.3),
                ),
                const SizedBox(height: 24),
                _Details(order: order),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.pushReplacement<void, void>(
                    context,
                    MaterialPageRoute(builder: (_) => OrderDetailView(orderId: order.id)),
                  ),
                  icon: const Icon(Icons.timeline_rounded),
                  label: const Text('Rastrear pedido'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                  child: const Text('Seguir comprando'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget row(String label, String value, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
              const SizedBox(width: 12),
              Flexible(child: Text(value, textAlign: TextAlign.end, style: style ?? const TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
            ],
          ),
        );
    return OutlinedCard(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        children: [
          row('Número de orden', '#${order.orderNumber}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: scheme.primary)),
          const Divider(height: 20),
          row('Tienda', order.storeName),
          row('Modalidad', order.fulfillmentType.label),
          row('Método de pago', order.paymentMethod.label),
          row('Estado', order.status.label),
          const Divider(height: 20),
          row('Total', formatQ(order.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kMoneyGreen)),
        ],
      ),
    );
  }
}

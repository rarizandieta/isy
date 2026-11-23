import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/order.dart';

/// Pantalla de Detalle de Orden y Línea de Tiempo de Rastrear (Tracking).
class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;
    final order = buyer.orderById(orderId);

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalle de Pedido')),
        body: const Center(child: Text('Pedido no encontrado.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Pedido #${order.orderNumber}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner de Estado Actual
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: order.status.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: order.status.color.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: order.status.color,
                    child: Icon(order.status.icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ESTADO ACTUAL',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: order.status.color,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          order.status.label,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Tienda: ${order.storeName}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Botón de Simulación de avance en Mock
            if (order.status.isActive) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    buyer.advanceOrderStatus(order.id);
                  },
                  icon: const Icon(Icons.fast_forward_rounded, size: 18),
                  label: const Text('Simular avance de estado en el Mock'),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Línea de Tiempo de Rastrear (Timeline)
            const Text(
              'Línea de tiempo del pedido',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _OrderTrackingTimeline(order: order),

            const SizedBox(height: 24),

            // Productos Adquiridos
            const Text(
              'Productos comprados',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: order.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.shopping_bag_outlined, color: scheme.primary, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                ),
                                Text(
                                  '${item.quantity} x Q ${item.unitPrice.toStringAsFixed(2)} / ${item.unit}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Q ${item.totalPrice.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Resumen de Compra y Entrega
            const Text(
              'Detalles de entrega y pago',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _infoRow('Modalidad', order.fulfillmentType.label),
                    const SizedBox(height: 6),
                    _infoRow('Dirección', order.addressFull),
                    const SizedBox(height: 6),
                    _infoRow('Método de pago', order.paymentMethod.label),
                    if (order.notes != null && order.notes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _infoRow('Instrucciones', order.notes!),
                    ],
                    const Divider(height: 20),
                    _infoRow('Subtotal', 'Q ${order.subtotal.toStringAsFixed(2)}'),
                    const SizedBox(height: 6),
                    _infoRow(
                      'Costo de entrega',
                      order.deliveryFee == 0 ? 'Gratis' : 'Q ${order.deliveryFee.toStringAsFixed(2)}',
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Q ${order.total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2E7D32),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (order.status.isActive)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                  onPressed: () {
                    buyer.cancelOrder(order.id);
                  },
                  child: const Text('Cancelar pedido'),
                ),
              ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Widget visual para la línea de tiempo del pedido.
class _OrderTrackingTimeline extends StatelessWidget {
  final Order order;

  const _OrderTrackingTimeline({required this.order});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Estados ordenados del flujo normal
    final steps = [
      (
        OrderStatus.confirmed,
        'Pedido confirmado',
        'La tienda ha recibido y aceptado tu compra.',
      ),
      (
        OrderStatus.preparing,
        'En preparación',
        'La tienda está empacando tus productos.',
      ),
      (
        order.fulfillmentType == FulfillmentType.pickup
            ? OrderStatus.readyForPickup
            : OrderStatus.outForDelivery,
        order.fulfillmentType == FulfillmentType.pickup
            ? 'Listo para recoger'
            : 'En camino',
        order.fulfillmentType == FulfillmentType.pickup
            ? 'Ya puedes pasar a recogerlo a la tienda.'
            : 'El repartidor va hacia tu dirección.',
      ),
      (
        OrderStatus.delivered,
        'Entregado',
        'Pedido entregado y completado con éxito.',
      ),
    ];

    final currentIndex = switch (order.status) {
      OrderStatus.confirmed ||
      OrderStatus.pendingPayment ||
      OrderStatus.paymentSubmitted ||
      OrderStatus.paymentVerified =>
        0,
      OrderStatus.preparing => 1,
      OrderStatus.readyForPickup ||
      OrderStatus.outForDelivery ||
      OrderStatus.shipped =>
        2,
      OrderStatus.delivered => 3,
      _ => 0,
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: List.generate(steps.length, (i) {
            final (status, title, desc) = steps[i];
            final isDone = i < currentIndex || order.status == OrderStatus.delivered;
            final isCurrent = i == currentIndex && order.status != OrderStatus.delivered;
            final isLast = i == steps.length - 1;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDone
                            ? Colors.green.shade600
                            : (isCurrent
                                ? scheme.primary
                                : Colors.grey.shade300),
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(Icons.check, size: 16, color: Colors.white)
                            : (isCurrent
                                ? Container(
                                    width: 10,
                                    height: 10,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )),
                      ),
                    ),
                    if (!isLast)
                      Container(
                        width: 2.5,
                        height: 38,
                        color: isDone ? Colors.green.shade600 : Colors.grey.shade300,
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isCurrent || isDone ? FontWeight.bold : FontWeight.normal,
                            color: isCurrent
                                ? scheme.primary
                                : (isDone ? Colors.black87 : Colors.grey.shade600),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          desc,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Modalidad de entrega según ENUM fulfillment_type.
enum FulfillmentType { pickup, delivery, shipping }

extension FulfillmentTypeX on FulfillmentType {
  String get label => switch (this) {
        FulfillmentType.pickup => 'Recoger en tienda',
        FulfillmentType.delivery => 'Entrega local',
        FulfillmentType.shipping => 'Envío nacional',
      };

  String get description => switch (this) {
        FulfillmentType.pickup => 'Sin costo adicional · Listo para recoger',
        FulfillmentType.delivery => 'Directo a tu dirección (Q 15.00)',
        FulfillmentType.shipping => 'Transportadora autorizada (Q 30.00)',
      };

  double get defaultFee => switch (this) {
        FulfillmentType.pickup => 0.00,
        FulfillmentType.delivery => 15.00,
        FulfillmentType.shipping => 30.00,
      };

  IconData get icon => switch (this) {
        FulfillmentType.pickup => Icons.storefront_outlined,
        FulfillmentType.delivery => Icons.delivery_dining_outlined,
        FulfillmentType.shipping => Icons.local_shipping_outlined,
      };
}

/// Estado de la orden según ENUM order_status.
enum OrderStatus {
  pendingPayment,
  paymentSubmitted,
  paymentVerified,
  confirmed,
  preparing,
  readyForPickup,
  outForDelivery,
  shipped,
  delivered,
  cancelled,
  rejected,
  refunded,
}

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
        OrderStatus.pendingPayment => 'Pendiente de pago',
        OrderStatus.paymentSubmitted => 'Pago enviado',
        OrderStatus.paymentVerified => 'Pago verificado',
        OrderStatus.confirmed => 'Confirmado',
        OrderStatus.preparing => 'En preparación',
        OrderStatus.readyForPickup => 'Listo para recoger',
        OrderStatus.outForDelivery => 'En camino con repartidor',
        OrderStatus.shipped => 'Enviado',
        OrderStatus.delivered => 'Entregado',
        OrderStatus.cancelled => 'Cancelado',
        OrderStatus.rejected => 'Rechazado',
        OrderStatus.refunded => 'Reembolsado',
      };

  Color get color => switch (this) {
        OrderStatus.pendingPayment => const Color(0xFFE65100),
        OrderStatus.paymentSubmitted => const Color(0xFFF57C00),
        OrderStatus.paymentVerified => const Color(0xFF0288D1),
        OrderStatus.confirmed => const Color(0xFF1976D2),
        OrderStatus.preparing => const Color(0xFF7B1FA2),
        OrderStatus.readyForPickup => const Color(0xFF388E3C),
        OrderStatus.outForDelivery => const Color(0xFF00897B),
        OrderStatus.shipped => const Color(0xFF0097A7),
        OrderStatus.delivered => const Color(0xFF2E7D32),
        OrderStatus.cancelled => const Color(0xFFD32F2F),
        OrderStatus.rejected => const Color(0xFFC62828),
        OrderStatus.refunded => const Color(0xFF616161),
      };

  IconData get icon => switch (this) {
        OrderStatus.pendingPayment => Icons.hourglass_top_rounded,
        OrderStatus.paymentSubmitted => Icons.upload_file_rounded,
        OrderStatus.paymentVerified => Icons.verified_user_rounded,
        OrderStatus.confirmed => Icons.check_circle_outline_rounded,
        OrderStatus.preparing => Icons.outdoor_grill_rounded,
        OrderStatus.readyForPickup => Icons.storefront_rounded,
        OrderStatus.outForDelivery => Icons.moped_rounded,
        OrderStatus.shipped => Icons.local_shipping_rounded,
        OrderStatus.delivered => Icons.task_alt_rounded,
        OrderStatus.cancelled => Icons.cancel_outlined,
        OrderStatus.rejected => Icons.block_rounded,
        OrderStatus.refunded => Icons.currency_exchange_rounded,
      };

  bool get isActive => switch (this) {
        OrderStatus.delivered ||
        OrderStatus.cancelled ||
        OrderStatus.rejected ||
        OrderStatus.refunded =>
          false,
        _ => true,
      };

  bool get isCompleted => this == OrderStatus.delivered;

  bool get isCancelled =>
      this == OrderStatus.cancelled ||
      this == OrderStatus.rejected ||
      this == OrderStatus.refunded;
}

/// Método de pago según ENUM payment_method.
enum BuyerPaymentMethod { cash, transfer, card }

extension BuyerPaymentMethodX on BuyerPaymentMethod {
  String get label => switch (this) {
        BuyerPaymentMethod.cash => 'Efectivo',
        BuyerPaymentMethod.transfer => 'Transferencia',
        BuyerPaymentMethod.card => 'Tarjeta de débito/crédito',
      };

  String get subtitle => switch (this) {
        BuyerPaymentMethod.cash => 'Pagas contra entrega',
        BuyerPaymentMethod.transfer => 'Adjunta o ingresa comprobante',
        BuyerPaymentMethod.card => 'Visa / Mastercard',
      };

  IconData get icon => switch (this) {
        BuyerPaymentMethod.cash => Icons.payments_outlined,
        BuyerPaymentMethod.transfer => Icons.account_balance_outlined,
        BuyerPaymentMethod.card => Icons.credit_card_outlined,
      };
}

/// Estado del pago según ENUM payment_status.
enum PaymentStatus { pending, submitted, verified, rejected, refunded }

/// Registro de ítem comprado (tabla order_items).
class OrderItem {
  final String id;
  final String orderId;
  final String productId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final int imageSeed;
  final String unit;

  const OrderItem({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.imageSeed,
    this.unit = 'pieza',
  });
}

/// Historial de transición de estado (tabla order_status_history).
class OrderStatusHistory {
  final String id;
  final String orderId;
  final OrderStatus? previousStatus;
  final OrderStatus newStatus;
  final String? changedBy;
  final String? comment;
  final DateTime createdAt;

  const OrderStatusHistory({
    required this.id,
    required this.orderId,
    this.previousStatus,
    required this.newStatus,
    this.changedBy,
    this.comment,
    required this.createdAt,
  });
}

/// Pago asociado a una orden (tabla order_payments).
class OrderPayment {
  final String id;
  final String orderId;
  final BuyerPaymentMethod paymentMethod;
  final double amount;
  final PaymentStatus status;
  final String? transactionReference;
  final String? paymentProofUrl;
  final DateTime? processedAt;

  const OrderPayment({
    required this.id,
    required this.orderId,
    required this.paymentMethod,
    required this.amount,
    this.status = PaymentStatus.pending,
    this.transactionReference,
    this.paymentProofUrl,
    this.processedAt,
  });
}

/// Pedido maestro (tabla orders).
class Order {
  final String id;
  final String orderNumber; // 'ORD-84920'
  final String userId;
  final String? cartId;
  final String storeId;
  final String storeName;
  final String storeCategory;
  final int storeCoverSeed;
  final String? addressId;
  final String addressLabel;
  final String addressFull;
  final FulfillmentType fulfillmentType;
  final String currencyCode; // 'GTQ'
  final double subtotal;
  final double deliveryFee;
  final double total;
  final BuyerPaymentMethod paymentMethod;
  final OrderStatus status;
  final String? notes;
  final List<OrderItem> items;
  final List<OrderStatusHistory> statusHistory;
  final OrderPayment? payment;
  final DateTime createdAt;

  const Order({
    required this.id,
    required this.orderNumber,
    required this.userId,
    this.cartId,
    required this.storeId,
    required this.storeName,
    required this.storeCategory,
    this.storeCoverSeed = 1,
    this.addressId,
    required this.addressLabel,
    required this.addressFull,
    required this.fulfillmentType,
    this.currencyCode = 'GTQ',
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentMethod,
    this.status = OrderStatus.confirmed,
    this.notes,
    required this.items,
    required this.statusHistory,
    this.payment,
    required this.createdAt,
  });

  Order copyWith({
    OrderStatus? status,
    List<OrderStatusHistory>? statusHistory,
    OrderPayment? payment,
  }) {
    return Order(
      id: id,
      orderNumber: orderNumber,
      userId: userId,
      cartId: cartId,
      storeId: storeId,
      storeName: storeName,
      storeCategory: storeCategory,
      storeCoverSeed: storeCoverSeed,
      addressId: addressId,
      addressLabel: addressLabel,
      addressFull: addressFull,
      fulfillmentType: fulfillmentType,
      currencyCode: currencyCode,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      total: total,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      notes: notes,
      items: items,
      statusHistory: statusHistory ?? this.statusHistory,
      payment: payment ?? this.payment,
      createdAt: createdAt,
    );
  }
}

import 'package:flutter/material.dart';

/// Tipo de evento para notificaciones de compra.
enum NotificationEventType {
  orderConfirmed,
  paymentVerified,
  preparing,
  outForDelivery,
  delivered,
  promotion,
}

extension NotificationEventTypeX on NotificationEventType {
  IconData get icon => switch (this) {
        NotificationEventType.orderConfirmed => Icons.receipt_long_rounded,
        NotificationEventType.paymentVerified => Icons.verified_user_rounded,
        NotificationEventType.preparing => Icons.soup_kitchen_rounded,
        NotificationEventType.outForDelivery => Icons.moped_rounded,
        NotificationEventType.delivered => Icons.check_circle_rounded,
        NotificationEventType.promotion => Icons.local_offer_rounded,
      };

  Color get color => switch (this) {
        NotificationEventType.orderConfirmed => const Color(0xFF1976D2),
        NotificationEventType.paymentVerified => const Color(0xFF0288D1),
        NotificationEventType.preparing => const Color(0xFF7B1FA2),
        NotificationEventType.outForDelivery => const Color(0xFF00897B),
        NotificationEventType.delivered => const Color(0xFF2E7D32),
        NotificationEventType.promotion => const Color(0xFFEF6C00),
      };
}

/// Notificación generada por eventos del módulo comprador.
class BuyerNotification {
  final String id;
  final String title;
  final String message;
  final NotificationEventType type;
  final String? orderId;
  final DateTime createdAt;
  final bool isRead;

  const BuyerNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.orderId,
    required this.createdAt,
    this.isRead = false,
  });

  BuyerNotification copyWith({
    bool? isRead,
  }) {
    return BuyerNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      orderId: orderId,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/buyer_notification.dart';
import 'order_detail_screen.dart';

/// Pantalla de Notificaciones de eventos de compra del Comprador.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final notifications = buyer.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          if (notifications.isNotEmpty)
            TextButton(
              onPressed: () => buyer.markAllNotificationsAsRead(),
              child: const Text('Marcar leídas'),
            ),
        ],
      ),
      body: notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  const Text(
                    'No tienes notificaciones',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final notif = notifications[i];
                return _NotificationTile(notification: notif);
              },
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final BuyerNotification notification;

  const _NotificationTile({required this.notification});

  @override
  Widget build(BuildContext context) {
    final buyer = context.read<BuyerController>();
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: notification.isRead
            ? scheme.surface
            : scheme.primaryContainer.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: notification.isRead
              ? Colors.grey.shade200
              : scheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: notification.type.color.withValues(alpha: 0.15),
          child: Icon(notification.type.icon, color: notification.type.color, size: 20),
        ),
        title: Text(
          notification.title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: notification.isRead ? FontWeight.w600 : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Text(
              notification.message,
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 4),
            Text(
              _timeAgo(notification.createdAt),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        trailing: notification.orderId != null
            ? const Icon(Icons.chevron_right, size: 18, color: Colors.grey)
            : null,
        onTap: () {
          buyer.markNotificationAsRead(notification.id);
          if (notification.orderId != null) {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => OrderDetailScreen(orderId: notification.orderId!),
              ),
            );
          }
        },
      ),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) {
      return 'Hace ${diff.inMinutes} min';
    } else if (diff.inHours < 24) {
      return 'Hace ${diff.inHours} h';
    } else {
      return 'Hace ${diff.inDays} d';
    }
  }
}

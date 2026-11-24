import 'package:flutter/material.dart';

import '../../domain/models/service_models.dart';

/// Etiquetas, iconos, colores y widgets compartidos del módulo de Servicios.

/// Color de marca del perfil de servicios (azul).
const Color kServiceBlue = Color(0xFF1E88E5);

/// Paleta de acentos de la página: la misma que usa la Mini Tienda (se excluyen
/// verde, azul y morado, reservados como color de cada perfil).
const List<String> kAccentPalette = [
  '#EF6C00',
  '#D84315',
  '#00897B',
  '#AD1457',
  '#5D4037',
];
Color parseHex(String hex, {Color fallback = kServiceBlue}) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  if (value == null) return fallback;
  return Color(value | 0xFF000000);
}

IconData flowIcon(ServiceFlow f) => switch (f) {
      ServiceFlow.booking => Icons.event_available_outlined,
      ServiceFlow.quote => Icons.request_quote_outlined,
      ServiceFlow.order => Icons.shopping_bag_outlined,
    };

String flowHint(ServiceFlow f) => switch (f) {
      ServiceFlow.booking => 'El cliente elige fecha y hora',
      ServiceFlow.quote => 'Tú respondes con un precio',
      ServiceFlow.order => 'El cliente pide y tú preparas',
    };

IconData modeIcon(ServiceMode m) => switch (m) {
      ServiceMode.inPerson => Icons.storefront_outlined,
      ServiceMode.atClient => Icons.home_outlined,
      ServiceMode.online => Icons.videocam_outlined,
    };

IconData paymentIcon(PaymentMethod m) => switch (m) {
      PaymentMethod.cash => Icons.payments_outlined,
      PaymentMethod.transfer => Icons.account_balance_outlined,
      PaymentMethod.card => Icons.credit_card_outlined,
    };

IconData fieldTypeIcon(FieldType t) => switch (t) {
      FieldType.text => Icons.short_text,
      FieldType.longText => Icons.notes,
      FieldType.number => Icons.pin_outlined,
      FieldType.choice => Icons.radio_button_checked,
      FieldType.multiChoice => Icons.checklist,
      FieldType.toggle => Icons.toggle_on_outlined,
      FieldType.date => Icons.calendar_today_outlined,
      FieldType.time => Icons.schedule,
      FieldType.address => Icons.place_outlined,
      FieldType.file => Icons.attach_file,
      FieldType.photo => Icons.photo_camera_outlined,
    };

Color statusColor(RequestStatus s) => switch (s) {
      RequestStatus.pending => const Color(0xFFEF6C00),
      RequestStatus.quoted => const Color(0xFF8E24AA),
      RequestStatus.accepted => const Color(0xFF1E88E5),
      RequestStatus.inProgress => const Color(0xFF3949AB),
      RequestStatus.ready => const Color(0xFF00897B),
      RequestStatus.completed => const Color(0xFF43A047),
      RequestStatus.rejected => const Color(0xFFD32F2F),
      RequestStatus.cancelled => const Color(0xFF757575),
    };

IconData statusIcon(RequestStatus s) => switch (s) {
      RequestStatus.pending => Icons.hourglass_empty,
      RequestStatus.quoted => Icons.request_quote_outlined,
      RequestStatus.accepted => Icons.thumb_up_alt_outlined,
      RequestStatus.inProgress => Icons.build_outlined,
      RequestStatus.ready => Icons.inventory_2_outlined,
      RequestStatus.completed => Icons.check_circle_outline,
      RequestStatus.rejected => Icons.block,
      RequestStatus.cancelled => Icons.cancel_outlined,
    };

String two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

String formatTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

String formatDateTime(DateTime d) => '${formatDate(d)} ${formatTime(d)}';

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Etiqueta de sección en mayúsculas pequeñas.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.padding = const EdgeInsets.only(bottom: 8)});
  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              letterSpacing: 0.6,
            ),
      ),
    );
  }
}

/// Chip de estado de solicitud.
class RequestStatusChip extends StatelessWidget {
  const RequestStatusChip({super.key, required this.status, this.dense = false});
  final RequestStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: dense ? 13 : 15, color: color),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(color: color, fontSize: dense ? 11 : 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta suave con ícono (modalidades, pagos, flujo).
class SoftTag extends StatelessWidget {
  const SoftTag({super.key, required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}

/// Fila ícono + texto (horario, zona…). No dibuja nada si el texto está vacío.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.text});
  final IconData icon;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final value = text;
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13))),
        ],
      ),
    );
  }
}

/// Chip de archivo adjunto (con botón de quitar opcional).
class FileChip extends StatelessWidget {
  const FileChip({super.key, required this.name, this.subtitle, this.onRemove, this.onTap, this.isImage = false});
  final String name;
  final String? subtitle;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;
  final bool isImage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isImage ? Icons.image_outlined : Icons.description_outlined, size: 18, color: scheme.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            if (onRemove != null)
              InkWell(
                onTap: onRemove,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 16),
                ),
              )
            else
              const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// Estado vacío/errores reutilizable.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            if (actionLabel != null) ...[
              const SizedBox(height: 12),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Diálogo de confirmación sí/no.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Aceptar',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
      ],
    ),
  );
  return ok ?? false;
}

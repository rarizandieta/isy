import 'package:flutter/material.dart';

import '../../models/profile.dart';
import '../../models/service_page.dart';

/// Oscurece un color (para degradados de portada).
Color darkenColor(Color c, [double amount = .16]) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
}

/// Perfil "visible" de una página, para abrir chats.
Profile providerProfileOf(ServicePage page) => Profile(
      id: page.providerProfileId,
      type: ProfileType.service,
      displayName: page.name,
      isOwnedByUser: false,
    );

/// Etiqueta de sección en mayúsculas pequeñas.
class SectionLabel extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;
  const SectionLabel(this.text,
      {super.key, this.padding = const EdgeInsets.only(bottom: 8)});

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
  final RequestStatus status;
  final bool dense;
  const RequestStatusChip({super.key, required this.status, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final color = status.color;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: dense ? 13 : 15, color: color),
          const SizedBox(width: 4),
          Text(status.label,
              style: TextStyle(
                  color: color,
                  fontSize: dense ? 11 : 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Etiqueta suave con ícono (modalidades, pagos, flujo).
class SoftTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const SoftTag({super.key, required this.icon, required this.label, required this.color});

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

/// Fila ícono + texto (horario, zona…).
class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// Chip de archivo adjunto.
class FileChip extends StatelessWidget {
  final String name;
  final VoidCallback? onRemove;
  final bool isPhoto;
  const FileChip({super.key, required this.name, this.onRemove, this.isPhoto = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lower = name.toLowerCase();
    final isImage = isPhoto ||
        lower.contains('.jpg') ||
        lower.contains('.png') ||
        lower.contains('.jpeg');
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isImage ? Icons.image_outlined : Icons.description_outlined,
              size: 18, color: scheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5)),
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
    );
  }
}

import 'package:flutter/material.dart';

import '../../domain/models/shopping_models.dart';
import '../store/store_ui.dart' show MediaImage;

/// Widgets y utilidades compartidas de las pantallas de compra (estilo del mock).

/// Verde de los montos (igual que el mock).
const Color kMoneyGreen = Color(0xFF2E7D32);

String two(int n) => n.toString().padLeft(2, '0');

String formatDateTime(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';

void showSnack(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

/// Tarjeta con borde suave (las del mock: elevation 0, radio 14-16, borde gris).
class OutlinedCard extends StatelessWidget {
  const OutlinedCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 14});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      // Para que los ListTile de dentro muestren el efecto al tocarlos.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Título de sección (16, negrita).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ?trailing,
        ],
      ),
    );
  }
}

/// Miniatura de producto: la foto si hay, si no el ícono de bolsa sobre el color primario.
class ProductThumb extends StatelessWidget {
  const ProductThumb({super.key, required this.imageUrl, this.size = 54});
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      color: scheme.primaryContainer.withValues(alpha: 0.35),
      child: Icon(Icons.shopping_bag_outlined, color: scheme.primary, size: size * 0.48),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: imageUrl == null ? fallback : MediaImage(url: imageUrl, fit: BoxFit.cover, placeholder: fallback),
      ),
    );
  }
}

/// Fila "etiqueta ........ valor".
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key, this.bold = false, this.valueColor, this.big = false});
  final String label;
  final String value;
  final bool bold;
  final bool big;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(fontSize: big ? 16 : 14, fontWeight: bold ? FontWeight.bold : FontWeight.normal),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: big ? 19 : 14,
            fontWeight: bold || big ? FontWeight.bold : FontWeight.normal,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

/// Barra inferior fija con sombra (carrito, checkout, detalle de producto).
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, -3))],
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

/// Chip de estado del pedido (color del estado).
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 13, color: status.color),
          const SizedBox(width: 4),
          Text(status.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: status.color)),
        ],
      ),
    );
  }
}

/// Estado vacío grande (círculo con ícono, título, texto y botón opcional).
class BigEmptyState extends StatelessWidget {
  const BigEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(color: scheme.primaryContainer.withValues(alpha: 0.3), shape: BoxShape.circle),
              child: Icon(icon, size: 52, color: scheme.primary.withValues(alpha: 0.8)),
            ),
            const SizedBox(height: 20),
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant, height: 1.3),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: onAction,
                icon: Icon(actionIcon ?? Icons.arrow_forward),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Píldora "Predeterminada" de las direcciones.
class DefaultPill extends StatelessWidget {
  const DefaultPill({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: kMoneyGreen.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(4)),
      child: const Text(
        'Predeterminada',
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: kMoneyGreen),
      ),
    );
  }
}

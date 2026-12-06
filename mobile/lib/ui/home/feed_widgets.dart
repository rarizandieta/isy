import 'package:flutter/material.dart';

/// Piezas visuales compartidas por los feeds de Inicio (Mini Tiendas y Servicios).

/// Fila horizontal de filtros rápidos (píldoras).
class FeedQuickFilters<T> extends StatelessWidget {
  const FeedQuickFilters({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final o = options[i];
          final on = o == selected;
          final icon = iconOf?.call(o);
          return FilterChip(
            avatar: icon == null ? null : Icon(icon, size: 16, color: on ? scheme.onPrimary : scheme.primary),
            label: Text(labelOf(o)),
            selected: on,
            showCheckmark: false,
            onSelected: (_) => onSelected(o),
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: on ? FontWeight.bold : FontWeight.w500,
              color: on ? scheme.onPrimary : scheme.onSurface,
            ),
            backgroundColor: scheme.surface,
            selectedColor: scheme.primary,
            shape: StadiumBorder(
              side: BorderSide(color: on ? Colors.transparent : scheme.outlineVariant),
            ),
          );
        },
      ),
    );
  }
}

/// Título de sección del feed con texto/acción opcional a la derecha.
class FeedSectionHeader extends StatelessWidget {
  const FeedSectionHeader(this.title, {super.key, this.icon, this.trailing, this.onTrailing});
  final String title;
  final IconData? icon;
  final String? trailing;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 12, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800)),
          ),
          if (trailing != null)
            onTrailing == null
                ? Text(trailing!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
                : TextButton(onPressed: onTrailing, child: Text(trailing!)),
        ],
      ),
    );
  }
}

/// Insignia pequeña sobre imágenes (OFERTA, Destacado, Agotado…).
class FeedBadge extends StatelessWidget {
  const FeedBadge({super.key, required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 4)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: Colors.white),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }
}

/// Estado "sin resultados" dentro del scroll (para búsqueda o filtros).
class FeedNoResults extends StatelessWidget {
  const FeedNoResults({super.key, required this.title, required this.message, this.icon = Icons.search_off_rounded});
  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: scheme.primaryContainer.withValues(alpha: 0.35), shape: BoxShape.circle),
            child: Icon(icon, size: 44, color: scheme.primary),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Indicador de "cargando más" al final de la lista.
class FeedLoadingMore extends StatelessWidget {
  const FeedLoadingMore({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
    );
  }
}

/// Portada con degradado del color de acento (cuando no hay imagen).
class AccentPlaceholder extends StatelessWidget {
  const AccentPlaceholder({super.key, required this.color, required this.icon, this.iconSize = 40});
  final Color color;
  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.10)],
        ),
      ),
      child: Center(child: Icon(icon, size: iconSize, color: color.withValues(alpha: 0.75))),
    );
  }
}

/// Avatar circular con logo (o ícono sobre el color de acento) y borde blanco.
class LogoAvatar extends StatelessWidget {
  const LogoAvatar({super.key, required this.url, required this.color, required this.icon, this.radius = 18, this.ring = false});
  final String? url;
  final Color color;
  final IconData icon;
  final double radius;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: Color.alphaBlend(color.withValues(alpha: 0.18), Theme.of(context).colorScheme.surface),
      foregroundImage: url != null ? NetworkImage(url!) : null,
      child: url == null ? Icon(icon, size: radius, color: color) : null,
    );
    if (!ring) return avatar;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6)],
      ),
      child: avatar,
    );
  }
}

/// Atajo para meter un widget normal en un CustomScrollView.
extension SliverBox on Widget {
  Widget get sliver => SliverToBoxAdapter(child: this);
}

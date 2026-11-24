import 'dart:async';

import 'package:flutter/material.dart';

import '../store/store_ui.dart' show darken, mediaAbsoluteUrl;

/// Piezas visuales de la "vitrina" (portada + logo + datos) compartidas por las
/// páginas públicas/propias. Replican, tal cual, las de la vitrina de la Mini
/// Tienda (`store_view.dart`) para que ambos perfiles se vean igual.

/// Portada con logo circular solapado y botón de regreso, sin AppBar.
class StorefrontCover extends StatelessWidget {
  const StorefrontCover({
    super.key,
    required this.coverUrl,
    required this.logoUrl,
    required this.accent,
    required this.logoIcon,
    this.categoryLabel,
    this.onBack,
  });

  final String? coverUrl;
  final String? logoUrl;
  final Color accent;
  final IconData logoIcon;

  /// Giro del negocio: se muestra abajo a la derecha, donde termina la portada.
  final String? categoryLabel;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = mediaAbsoluteUrl(coverUrl);
    final logo = mediaAbsoluteUrl(logoUrl);
    final topInset = MediaQuery.of(context).padding.top;

    return SizedBox(
      height: 190 + topInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 150 + topInset,
              decoration: BoxDecoration(
                gradient: cover == null
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accent, darken(accent)],
                      )
                    : null,
                image: cover != null ? DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover) : null,
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: 114 + topInset,
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surface,
                border: Border.all(color: scheme.surface, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: logo != null
                    ? Image.network(
                        logo,
                        fit: BoxFit.cover,
                        width: 76,
                        height: 76,
                        errorBuilder: (_, _, _) => Container(
                          color: accent,
                          child: Icon(logoIcon, color: Colors.white, size: 32),
                        ),
                      )
                    : Container(
                        color: accent,
                        child: Icon(logoIcon, color: Colors.white, size: 32),
                      ),
              ),
            ),
          ),
          if (categoryLabel != null && categoryLabel!.isNotEmpty)
            Positioned(
              right: 16,
              // Sobre la imagen: apoyado en el borde inferior de la portada (que termina
              // 40 px antes del fondo del Stack, donde asoma el logo).
              bottom: 50,
              child: CategoryPill(label: categoryLabel!, accent: accent, onImage: true),
            ),
          if (onBack != null)
            Positioned(
              top: topInset + 6,
              left: 8,
              child: _CoverIconButton(icon: Icons.arrow_back, onTap: onBack!),
            ),
        ],
      ),
    );
  }
}

/// Botón circular semitransparente para la portada (back), legible sobre imagen.
class _CoverIconButton extends StatelessWidget {
  const _CoverIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: 'Volver',
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }
}

/// Insignia de estado (verde = activo, gris = inactivo): "Abierto/Cerrado" en la
/// tienda, "Disponible/No disponible" en servicios.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.active, required this.activeLabel, required this.inactiveLabel});
  final bool active;
  final String activeLabel;
  final String inactiveLabel;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF2E7D32) : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(
            active ? activeLabel : inactiveLabel,
            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// Pastilla con el giro/categoría, tintada del color de acento.
class CategoryPill extends StatelessWidget {
  const CategoryPill({super.key, required this.label, required this.accent, this.onImage = false});
  final String label;
  final Color accent;

  /// Sobre la foto de portada: fondo sólido para que se lea sobre cualquier imagen.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: onImage ? Theme.of(context).colorScheme.surface : accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        boxShadow: onImage
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 2))]
            : null,
      ),
      child: Text(label, style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 12.5)),
    );
  }
}

/// Etiqueta rellena (p. ej. "Destacado", "Borrador") para esquinas de tarjetas.
class PillChip extends StatelessWidget {
  const PillChip({super.key, required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 3),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5)),
        ],
      ),
    );
  }
}

/// Título de grupo de la vitrina en mayúsculas pequeñas ("PRODUCTOS", "SERVICIOS").
class StorefrontSectionLabel extends StatelessWidget {
  const StorefrontSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0.8),
    );
  }
}

/// Estado vacío con borde de la vitrina.
class StorefrontEmpty extends StatelessWidget {
  const StorefrontEmpty({super.key, required this.icon, required this.title, required this.hint});
  final IconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Datos de un panel del carrusel (una categoría de información).
class InfoPanel {
  const InfoPanel({required this.icon, required this.title, required this.chips});
  final IconData icon;
  final String title;
  final List<(IconData, String)> chips;
}

/// Carrusel de tarjetas con los datos de la página: una categoría por tarjeta.
/// Auto-avanza cada 3 s en bucle y muestra indicadores de página.
class InfoCarousel extends StatefulWidget {
  const InfoCarousel({super.key, required this.panels, required this.accent});
  final List<InfoPanel> panels;
  final Color accent;

  @override
  State<InfoCarousel> createState() => _InfoCarouselState();
}

class _InfoCarouselState extends State<InfoCarousel> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  List<InfoPanel> get _panels => widget.panels;

  @override
  void initState() {
    super.initState();
    _startAutoplay();
  }

  @override
  void didUpdateWidget(covariant InfoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= _panels.length) {
      _index = _panels.isEmpty ? 0 : _panels.length - 1;
    }
  }

  void _startAutoplay() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || _panels.length <= 1 || !_controller.hasClients) return;
      _controller.animateToPage(
        (_index + 1) % _panels.length,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_panels.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        // Pausa el autoplay mientras se toca; al soltar reinicia la cuenta de 3 s.
        Listener(
          onPointerDown: (_) => _timer?.cancel(),
          onPointerUp: (_) => _startAutoplay(),
          onPointerCancel: (_) => _startAutoplay(),
          child: SizedBox(
            height: 126,
            child: PageView.builder(
              controller: _controller,
              onPageChanged: (i) => setState(() => _index = i),
              itemCount: _panels.length,
              itemBuilder: (_, i) => _InfoPanelCard(panel: _panels[i], accent: widget.accent),
            ),
          ),
        ),
        if (_panels.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _panels.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _index ? widget.accent : scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _InfoPanelCard extends StatelessWidget {
  const _InfoPanelCard({required this.panel, required this.accent});
  final InfoPanel panel;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Icon(panel.icon, size: 17, color: accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    panel.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (icon, label) in panel.chips) _InfoChip(icon: icon, label: label, accent: accent),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip tintado del color de acento.
class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label, required this.accent});
  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: scheme.onSurface)),
        ],
      ),
    );
  }
}

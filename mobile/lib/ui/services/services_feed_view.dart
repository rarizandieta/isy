import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';
import '../home/feed_widgets.dart';
import '../store/store_ui.dart' show MediaImage, formatPrice, mediaAbsoluteUrl;
import 'service_page_view.dart';
import 'services_feed_view_model.dart';
import 'services_ui.dart';

/// Pestaña "Explorar": feed público de servicios con su propia AppBar.
class ServicesFeedView extends StatelessWidget {
  const ServicesFeedView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Explorar servicios')),
      body: const ServicesFeedList(),
    );
  }
}

/// Filtros rápidos del feed de servicios (sobre lo ya cargado).
enum ServiceFilter {
  all('Todos', Icons.apps_rounded, null),
  featured('Destacados', Icons.star_rounded, null),
  booking('Citas', Icons.event_available_rounded, ServiceFlow.booking),
  quote('Cotización', Icons.request_quote_rounded, ServiceFlow.quote),
  order('Pedidos', Icons.receipt_long_rounded, ServiceFlow.order);

  const ServiceFilter(this.label, this.icon, this.flow);
  final String label;
  final IconData icon;
  final ServiceFlow? flow;

  bool matches(ServiceFeedItem s) => switch (this) {
        ServiceFilter.all => true,
        ServiceFilter.featured => s.isFeatured,
        _ => s.flow == flow,
      };
}

/// Lista del feed de servicios (sin Scaffold), reutilizable en Inicio (chip
/// "Servicios") y en Explorar. Se autoenvuelve con su [ServicesFeedViewModel].
class ServicesFeedList extends StatelessWidget {
  const ServicesFeedList({super.key, this.query = ''});

  /// Texto de búsqueda (filtra lo cargado por servicio, página o categoría).
  final String query;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ServicesFeedViewModel(ctx.read<ServiceRepository>()),
      child: _Body(query: query),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.query});
  final String query;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  ServiceFilter _filter = ServiceFilter.all;
  int? _pageId;

  void _open(int pageId) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ServicePageView(pageId: pageId)));

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ServicesFeedViewModel>();
    if (vm.loading) return const Center(child: CircularProgressIndicator());
    if (vm.error != null && vm.items.isEmpty) {
      return StateMessage(icon: Icons.error_outline, message: vm.error!, actionLabel: 'Reintentar', onAction: vm.refresh);
    }

    final q = widget.query.trim().toLowerCase();
    final all = vm.items;
    final pages = <int, ({ServiceFeedPageRef page, int count})>{};
    for (final s in all) {
      pages[s.page.id] = (page: s.page, count: (pages[s.page.id]?.count ?? 0) + 1);
    }
    final items = all.where((s) {
      if (_pageId != null && s.page.id != _pageId) return false;
      if (!_filter.matches(s)) return false;
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          (s.description ?? '').toLowerCase().contains(q) ||
          s.page.name.toLowerCase().contains(q) ||
          s.page.category.toLowerCase().contains(q);
    }).toList();
    final browsing = q.isEmpty && _filter == ServiceFilter.all && _pageId == null;
    final featured = all.where((s) => s.isFeatured).take(10).toList();
    final selected = _pageId == null ? null : pages[_pageId]?.page;

    return RefreshIndicator(
      onRefresh: vm.refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.pixels >= n.metrics.maxScrollExtent - 400) vm.loadMore();
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FeedQuickFilters<ServiceFilter>(
                options: ServiceFilter.values,
                selected: _filter,
                labelOf: (f) => f.label,
                iconOf: (f) => f.icon,
                onSelected: (f) => setState(() => _filter = f),
              ),
            ).sliver,
            if (all.isEmpty)
              const FeedNoResults(
                icon: Icons.handyman_outlined,
                title: 'Aún no hay servicios',
                message: 'Cuando los proveedores publiquen sus servicios, aparecerán aquí.',
              ).sliver,
            if (pages.isNotEmpty && q.isEmpty) ...[
              FeedSectionHeader(
                'Proveedores',
                icon: Icons.handyman_rounded,
                trailing: _pageId == null ? '${pages.length}' : 'Ver todos',
                onTrailing: _pageId == null ? null : () => setState(() => _pageId = null),
              ).sliver,
              SizedBox(
                height: 168,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: pages.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) {
                    final p = pages.values.elementAt(i);
                    return _ProviderCard(
                      page: p.page,
                      count: p.count,
                      selected: _pageId == p.page.id,
                      onTap: () => setState(() => _pageId = _pageId == p.page.id ? null : p.page.id),
                      onOpen: () => _open(p.page.id),
                    );
                  },
                ),
              ).sliver,
            ],
            if (browsing && featured.isNotEmpty) ...[
              const FeedSectionHeader('Destacados', icon: Icons.star_rounded).sliver,
              SizedBox(
                height: 170,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: featured.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => _FeaturedServiceCard(item: featured[i], onTap: () => _open(featured[i].pageId)),
                ),
              ).sliver,
            ],
            if (all.isNotEmpty)
              FeedSectionHeader(
                q.isNotEmpty
                    ? 'Resultados para "${widget.query.trim()}"'
                    : selected?.name ?? (browsing ? 'Servicios recientes' : _filter.label),
                icon: browsing ? Icons.new_releases_rounded : null,
                trailing: '${items.length} ${items.length == 1 ? 'servicio' : 'servicios'}',
              ).sliver,
            if (all.isNotEmpty && items.isEmpty)
              const FeedNoResults(title: 'No encontramos servicios', message: 'Prueba con otro filtro o búsqueda.').sliver,
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _ServiceFeedCard(item: items[i], onTap: () => _open(items[i].pageId)),
              ),
            ),
            if (vm.hasMore) const FeedLoadingMore().sliver,
            const SizedBox(height: 12).sliver,
          ],
        ),
      ),
    );
  }
}

/// Proveedor del carrusel: portada, logo superpuesto, nombre y categoría. Tocar
/// filtra sus servicios; el botón abre su página.
class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.page,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onOpen,
  });

  final ServiceFeedPageRef page;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = parseHex(page.accentColor);
    final placeholder = AccentPlaceholder(color: accent, icon: Icons.handyman_rounded, iconSize: 30);
    return SizedBox(
      width: 196,
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? accent : scheme.outlineVariant.withValues(alpha: 0.6), width: selected ? 2 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 78,
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    page.coverUrl == null
                        ? placeholder
                        : MediaImage(url: page.coverUrl, fit: BoxFit.cover, placeholder: placeholder),
                    Positioned(
                      left: 10,
                      bottom: -18,
                      child: LogoAvatar(
                        url: mediaAbsoluteUrl(page.logoUrl),
                        color: accent,
                        icon: Icons.handyman_rounded,
                        radius: 20,
                        ring: true,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Ver página',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          onPressed: onOpen,
                          icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(page.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      [page.category, '$count ${count == 1 ? 'servicio' : 'servicios'}'].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta grande de servicio destacado: portada con degradado y datos encima.
class _FeaturedServiceCard extends StatelessWidget {
  const _FeaturedServiceCard({required this.item, required this.onTap});
  final ServiceFeedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = parseHex(item.page.accentColor);
    final price = item.priceLabel(formatPrice);
    final placeholder = AccentPlaceholder(color: accent, icon: Icons.handyman_rounded, iconSize: 52);
    return SizedBox(
      width: 270,
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(18),
        elevation: 2,
        shadowColor: accent.withValues(alpha: 0.4),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              item.page.coverUrl == null
                  ? placeholder
                  : MediaImage(url: item.page.coverUrl, fit: BoxFit.cover, placeholder: placeholder),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.25, 1],
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: LogoAvatar(
                  url: mediaAbsoluteUrl(item.page.logoUrl),
                  color: accent,
                  icon: Icons.handyman_rounded,
                  radius: 13,
                  ring: true,
                ),
              ),
              Positioned(top: 12, right: 10, child: FeedBadge(text: 'DESTACADO', color: accent, icon: Icons.star)),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.page.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                    ),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (price.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
                            child: Text(price, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Icon(flowIcon(item.flow), size: 14, color: Colors.white70),
                        const SizedBox(width: 4),
                        Text(item.flow.label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de servicio en la lista: miniatura de la portada, proveedor,
/// nombre, descripción y una fila con precio, tipo y duración.
class _ServiceFeedCard extends StatelessWidget {
  const _ServiceFeedCard({required this.item, required this.onTap});
  final ServiceFeedItem item;
  final VoidCallback onTap;

  static String _duration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final page = item.page;
    final accent = parseHex(page.accentColor);
    final price = item.priceLabel(formatPrice);
    final placeholder = AccentPlaceholder(color: accent, icon: Icons.handyman_rounded, iconSize: 30);
    final hasDescription = (item.description ?? '').trim().isNotEmpty;

    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      elevation: 0.6,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 92,
                  height: 104,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      page.coverUrl == null
                          ? placeholder
                          : MediaImage(url: page.coverUrl, fit: BoxFit.cover, placeholder: placeholder),
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: LogoAvatar(
                          url: mediaAbsoluteUrl(page.logoUrl),
                          color: accent,
                          icon: Icons.handyman_rounded,
                          radius: 13,
                          ring: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _info(context, scheme, accent, price, hasDescription)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(BuildContext context, ColorScheme scheme, Color accent, String price, bool hasDescription) {
    final duration = item.durationMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.page.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent),
              ),
            ),
            if (item.isFeatured) Icon(Icons.star_rounded, size: 18, color: accent),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          item.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.15),
        ),
        if (hasDescription) ...[
          const SizedBox(height: 3),
          Text(
            item.description!.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant, height: 1.2),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (price.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
                child: Text(price, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
            SoftTag(icon: flowIcon(item.flow), label: item.flow.label, color: scheme.secondary),
            if (duration != null) SoftTag(icon: Icons.schedule_rounded, label: _duration(duration), color: scheme.secondary),
          ],
        ),
      ],
    );
  }
}

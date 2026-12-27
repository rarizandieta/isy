import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/auth_repository.dart';
import '../../domain/models/feed_item.dart';
import '../../domain/models/profile.dart';
import '../../domain/models/store_product.dart';
import '../shopping/product_detail_view.dart';
import '../store/product_editor_view.dart' show stockLabel;
import '../store/store_ui.dart';
import 'feed_view_model.dart';
import 'feed_widgets.dart';

/// Filtros rápidos del feed de productos (sobre lo ya cargado).
enum ProductFilter {
  all('Todos', Icons.apps_rounded),
  featured('Destacados', Icons.star_rounded),
  offers('Ofertas', Icons.local_offer_rounded),
  available('Disponibles', Icons.check_circle_rounded);

  const ProductFilter(this.label, this.icon);
  final String label;
  final IconData icon;

  bool matches(StoreProduct p) => switch (this) {
        ProductFilter.all => true,
        ProductFilter.featured => p.isFeatured,
        ProductFilter.offers => p.hasOffer,
        ProductFilter.available => p.stock != 'sold_out',
      };
}

/// Cuerpo del chip "Mini Tiendas": filtros, carrusel de tiendas, destacados y
/// cuadrícula de productos. Usa el [FeedViewModel] del ancestro.
class ProductsFeedBody extends StatefulWidget {
  const ProductsFeedBody({super.key});

  @override
  State<ProductsFeedBody> createState() => _ProductsFeedBodyState();
}

class _ProductsFeedBodyState extends State<ProductsFeedBody> {
  ProductFilter _filter = ProductFilter.all;
  int? _storeId;

  void _open(FeedItem item) {
    if (context.read<AuthRepository>().activeProfile?.type == ProfileType.buyer) {
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ProductDetailView(item: item)));
    } else {
      showProductDetailsSheet(context, item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FeedViewModel>();
    if (vm.loading && vm.items.isEmpty) return const Center(child: CircularProgressIndicator());
    if (vm.error != null && vm.items.isEmpty) {
      return FeedNoResults(
        icon: Icons.cloud_off_outlined,
        title: 'No se pudo cargar el feed',
        message: vm.error!,
      );
    }

    final q = vm.query;
    final all = vm.items;
    final stores = <int, FeedStoreMatch>{};
    if (q.isNotEmpty) {
      for (final s in vm.stores) {
        stores[s.store.id] = s;
      }
    } else {
      for (final i in all) {
        final prev = stores[i.store.id];
        stores[i.store.id] = (store: i.store, count: (prev?.count ?? 0) + 1);
      }
    }
    // La tienda elegida solo filtra mientras esté a la vista en el carrusel.
    final storeId = stores.containsKey(_storeId) ? _storeId : null;
    final items = all.where((i) {
      if (storeId != null && i.store.id != storeId) return false;
      return _filter.matches(i.product);
    }).toList();
    final browsing = q.isEmpty && _filter == ProductFilter.all && storeId == null;
    final featured = all.where((i) => i.product.isFeatured).take(10).toList();
    final selectedStore = stores[storeId]?.store;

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
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: FeedQuickFilters<ProductFilter>(
                  options: ProductFilter.values,
                  selected: _filter,
                  labelOf: (f) => f.label,
                  iconOf: (f) => f.icon,
                  onSelected: (f) => setState(() => _filter = f),
                ),
              ),
            ),
            if (vm.loading) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
            if (all.isEmpty && q.isEmpty)
              const SliverToBoxAdapter(
                child: FeedNoResults(
                  icon: Icons.storefront_outlined,
                  title: 'Aún no hay productos',
                  message: 'Cuando las tiendas publiquen sus productos, aparecerán aquí.',
                ),
              ),
            if (stores.isNotEmpty) ...[
              FeedSectionHeader(
                q.isEmpty ? 'Tiendas en Isy' : 'Tiendas que coinciden',
                icon: Icons.storefront_rounded,
                trailing: storeId == null ? '${stores.length}' : 'Ver todas',
                onTrailing: storeId == null ? null : () => setState(() => _storeId = null),
              ).sliver,
              SliverToBoxAdapter(child: _storesCarousel(stores.values.toList())),
            ],
            if (browsing && featured.isNotEmpty) ...[
              const FeedSectionHeader('Destacados', icon: Icons.star_rounded).sliver,
              SliverToBoxAdapter(child: _featuredStrip(featured)),
            ],
            if (all.isNotEmpty)
              FeedSectionHeader(
                selectedStore != null
                    ? selectedStore.name
                    : q.isNotEmpty
                        ? 'Resultados para "$q"'
                        : browsing
                            ? 'Recién publicados'
                            : _filter.label,
                icon: browsing ? Icons.new_releases_rounded : null,
                trailing: _countLabel(q.isNotEmpty && storeId == null && _filter == ProductFilter.all ? vm.total : items.length),
              ).sliver,
            if (items.isEmpty && (all.isNotEmpty || q.isNotEmpty))
              SliverToBoxAdapter(
                child: FeedNoResults(
                  title: q.isEmpty ? 'No encontramos productos' : 'No encontramos productos para "$q"',
                  message: 'Prueba con otro filtro o búsqueda.',
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.66,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _ProductGridCard(item: items[i], onTap: () => _open(items[i])),
                  childCount: items.length,
                ),
              ),
            ),
            if (vm.hasMore) const SliverToBoxAdapter(child: FeedLoadingMore()),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ],
        ),
      ),
    );
  }

  String _countLabel(int n) => '$n ${n == 1 ? 'producto' : 'productos'}';

  Widget _storesCarousel(List<FeedStoreMatch> stores) {
    return SizedBox(
      height: 132,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: stores.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final s = stores[i];
          return _StoreBubble(
            store: s.store,
            count: s.count,
            selected: _storeId == s.store.id,
            onTap: () => setState(() => _storeId = _storeId == s.store.id ? null : s.store.id),
          );
        },
      ),
    );
  }

  Widget _featuredStrip(List<FeedItem> featured) {
    return SizedBox(
      height: 190,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: featured.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _FeaturedProductCard(item: featured[i], onTap: () => _open(featured[i])),
      ),
    );
  }
}

/// Tienda del carrusel: logo grande con anillo del color de la tienda.
class _StoreBubble extends StatelessWidget {
  const _StoreBubble({required this.store, required this.count, required this.selected, required this.onTap});
  final FeedStoreRef store;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = storeAccentColor(store.accentColor);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 86,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: [accent, darken(accent, 0.12), accent.withValues(alpha: 0.6), accent]),
                boxShadow: selected ? [BoxShadow(color: accent.withValues(alpha: 0.45), blurRadius: 10)] : null,
              ),
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
                child: LogoAvatar(
                  url: mediaAbsoluteUrl(store.logoUrl),
                  color: accent,
                  icon: Icons.storefront_rounded,
                  radius: 32,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              store.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
            ),
            Text(
              '$count ${count == 1 ? 'producto' : 'productos'}',
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta grande del carrusel de destacados: imagen completa con degradado y
/// el nombre y precio encima.
class _FeaturedProductCard extends StatelessWidget {
  const _FeaturedProductCard({required this.item, required this.onTap});
  final FeedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final accent = storeAccentColor(item.store.accentColor);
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
              MediaImage(
                url: p.imageUrl,
                fit: BoxFit.cover,
                placeholder: AccentPlaceholder(color: accent, icon: Icons.shopping_bag_outlined, iconSize: 56),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1],
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.78)],
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Row(
                  children: [
                    LogoAvatar(
                      url: mediaAbsoluteUrl(item.store.logoUrl),
                      color: accent,
                      icon: Icons.storefront_rounded,
                      radius: 13,
                      ring: true,
                    ),
                  ],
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
                      item.store.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                    ),
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            formatPrice(p.effectivePrice),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (p.hasOffer) ...[
                          const SizedBox(width: 8),
                          Text(
                            formatPrice(p.price),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 12,
                              decoration: TextDecoration.lineThrough,
                              decorationColor: Colors.white70,
                            ),
                          ),
                        ],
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

/// Tarjeta de la cuadrícula: imagen con insignias, tienda, nombre y precio.
class _ProductGridCard extends StatelessWidget {
  const _ProductGridCard({required this.item, required this.onTap});
  final FeedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = item.product;
    final accent = storeAccentColor(item.store.accentColor);
    final soldOut = p.stock == 'sold_out';
    final discount = p.hasOffer ? (((p.price - p.effectivePrice) / p.price) * 100).round() : 0;

    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      elevation: 0.6,
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MediaImage(
                    url: p.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: AccentPlaceholder(color: accent, icon: Icons.shopping_bag_outlined),
                  ),
                  if (soldOut)
                    ColoredBox(
                      color: Colors.black.withValues(alpha: 0.45),
                      child: const Center(child: FeedBadge(text: 'AGOTADO', color: Color(0xFF616161))),
                    ),
                  if (discount > 0)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: FeedBadge(text: '-$discount%', color: const Color(0xFFE53935), icon: Icons.local_offer),
                    ),
                  if (p.isFeatured)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: accent,
                        child: const Icon(Icons.star_rounded, size: 15, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      LogoAvatar(
                        url: mediaAbsoluteUrl(item.store.logoUrl),
                        color: accent,
                        icon: Icons.storefront_rounded,
                        radius: 8,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          item.store.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: accent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.15),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatPrice(p.effectivePrice),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF2E7D32)),
                      ),
                      if (p.hasOffer) ...[
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            formatPrice(p.price),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (p.unit?.name.isNotEmpty ?? false)
                    Text('por ${p.unit!.name}', style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _availabilityLabel(StoreProduct p) {
  final unit = p.unit?.name;
  final stock = stockLabel(p.stock);
  return unit == null || unit.isEmpty ? stock : '$stock · por $unit';
}

/// Hoja inferior con el detalle del producto (solo lectura, perfiles no compradores).
void showProductDetailsSheet(BuildContext context, FeedItem item) {
  final product = item.product;
  final accent = storeAccentColor(item.store.accentColor);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: MediaImage(
                  url: product.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: AccentPlaceholder(color: accent, icon: Icons.shopping_bag_outlined, iconSize: 56),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                LogoAvatar(
                  url: mediaAbsoluteUrl(item.store.logoUrl),
                  color: accent,
                  icon: Icons.storefront_rounded,
                  radius: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.store.name,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(product.name, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatPrice(product.effectivePrice),
                  style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 22),
                ),
                if (product.hasOffer) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      formatPrice(product.price),
                      style: TextStyle(decoration: TextDecoration.lineThrough, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.inventory_2_outlined, size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(_availabilityLabel(product), style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
            ),
            if (product.description != null && product.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Descripción', style: Theme.of(ctx).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(product.description!.trim()),
            ],
          ],
        ),
      );
    },
  );
}

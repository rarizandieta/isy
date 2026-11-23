import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../data/mini_store_controller.dart';
import '../../models/mini_store.dart';
import '../../models/store_product.dart';
import 'carts_list_screen.dart';
import 'product_detail_screen.dart';

/// Pantalla de Exploración Avanzada y Búsqueda con Pestañas.
class BuyerExploreScreen extends StatefulWidget {
  final bool showAppBar;

  const BuyerExploreScreen({super.key, this.showAppBar = false});

  @override
  State<BuyerExploreScreen> createState() => _BuyerExploreScreenState();
}

class _BuyerExploreScreenState extends State<BuyerExploreScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();

  String _query = '';
  double _maxDistance = 15.0;
  String _selectedCategory = 'Todas';
  bool _onlyOpenNow = false;
  bool _onlyFeatured = false;
  DeliveryOption? _deliveryFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openFiltersSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filtros de búsqueda',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              _maxDistance = 15.0;
                              _selectedCategory = 'Todas';
                              _onlyOpenNow = false;
                              _onlyFeatured = false;
                              _deliveryFilter = null;
                            });
                            setState(() {});
                          },
                          child: const Text('Restablecer'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Distancia máxima
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Distancia máxima', style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('${_maxDistance.toInt()} km', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Slider(
                      value: _maxDistance,
                      min: 1.0,
                      max: 30.0,
                      divisions: 29,
                      onChanged: (val) {
                        setSheetState(() => _maxDistance = val);
                        setState(() => _maxDistance = val);
                      },
                    ),

                    // Categoría
                    const Text('Categoría de tienda', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        'Todas',
                        'Abarrotes',
                        'Moda',
                        'Hogar',
                        'Comida preparada',
                        'Tecnología',
                      ].map((cat) {
                        final isSel = _selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat, style: const TextStyle(fontSize: 12)),
                          selected: isSel,
                          onSelected: (_) {
                            setSheetState(() => _selectedCategory = cat);
                            setState(() => _selectedCategory = cat);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Modalidad de entrega
                    const Text('Modalidad de entrega', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: DeliveryOption.values.map((opt) {
                        final isSel = _deliveryFilter == opt;
                        return FilterChip(
                          label: Text(opt.label, style: const TextStyle(fontSize: 12)),
                          selected: isSel,
                          onSelected: (val) {
                            setSheetState(() => _deliveryFilter = val ? opt : null);
                            setState(() => _deliveryFilter = val ? opt : null);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Switches
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Abierto ahora', style: TextStyle(fontSize: 14)),
                      value: _onlyOpenNow,
                      onChanged: (val) {
                        setSheetState(() => _onlyOpenNow = val);
                        setState(() => _onlyOpenNow = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Solo productos destacados', style: TextStyle(fontSize: 14)),
                      value: _onlyFeatured,
                      onChanged: (val) {
                        setSheetState(() => _onlyFeatured = val);
                        setState(() => _onlyFeatured = val);
                      },
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Aplicar filtros'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeCtrl = context.watch<MiniStoreController>();
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;

    // Todas las tiendas disponibles
    final allStores = [
      storeCtrl.storeById('s_esquina'),
      storeCtrl.storeById('s_modajp'),
      storeCtrl.storeById('s_plomeria'),
      storeCtrl.storeById('s_dulcehogar'),
    ].whereType<MiniStore>().toList();

    // Filtro de tiendas
    final filteredStores = allStores.where((s) {
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final match = s.name.toLowerCase().contains(q) ||
            s.category.toLowerCase().contains(q) ||
            s.description.toLowerCase().contains(q);
        if (!match) return false;
      }
      if (_selectedCategory != 'Todas' && s.category != _selectedCategory) {
        return false;
      }
      if (_onlyOpenNow && !s.isOpen) return false;
      if (_deliveryFilter != null && !s.delivery.contains(_deliveryFilter)) {
        return false;
      }
      return true;
    }).toList();

    // Filtro de productos
    final allProducts = <StoreProduct>[];
    for (final s in allStores) {
      allProducts.addAll(storeCtrl.productsOf(s.id));
    }

    final filteredProducts = allProducts.where((p) {
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final match = p.name.toLowerCase().contains(q) ||
            p.description.toLowerCase().contains(q) ||
            p.tags.any((t) => t.toLowerCase().contains(q));
        if (!match) return false;
      }
      if (_onlyFeatured && !p.isFeatured) return false;

      final store = storeCtrl.storeById(p.storeId);
      if (store != null) {
        if (_selectedCategory != 'Todas' && store.category != _selectedCategory) {
          return false;
        }
        if (_onlyOpenNow && !store.isOpen) return false;
        if (_deliveryFilter != null && !store.delivery.contains(_deliveryFilter)) {
          return false;
        }
      }
      return true;
    }).toList();

    final searchHeader = Column(
      children: [
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (val) => setState(() => _query = val),
            decoration: InputDecoration(
              hintText: 'Buscar productos, tiendas, etiquetas...',
              hintStyle: TextStyle(fontSize: 13.5, color: Colors.grey.shade500),
              prefixIcon: const Icon(Icons.search, size: 22),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_query.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                  IconButton(
                    tooltip: 'Filtros',
                    icon: const Icon(Icons.tune, size: 20),
                    onPressed: () => _openFiltersSheet(context),
                  ),
                ],
              ),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Productos (${filteredProducts.length})'),
            Tab(text: 'Tiendas (${filteredStores.length})'),
          ],
        ),
      ],
    );

    final pagesView = TabBarView(
      controller: _tabController,
      children: [
        // Pestaña Productos
        filteredProducts.isEmpty
            ? _emptyView('No hay productos que coincidan')
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filteredProducts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, i) {
                  final product = filteredProducts[i];
                  final store = storeCtrl.storeById(product.storeId) ??
                      MiniStore(
                        id: product.storeId,
                        sellerProfileId: 'unknown',
                        name: 'Tienda Isy',
                      );
                  return _ProductListTile(
                    product: product,
                    store: store,
                  );
                },
              ),

        // Pestaña Tiendas
        filteredStores.isEmpty
            ? _emptyView('No hay tiendas que coincidan')
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filteredStores.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, i) {
                  final store = filteredStores[i];
                  return _StoreListTile(store: store);
                },
              ),
      ],
    );

    if (widget.showAppBar) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Explorar'),
          actions: [
            IconButton(
              tooltip: 'Carritos',
              icon: Badge(
                isLabelVisible: buyer.totalCartItemsCount > 0,
                label: Text('${buyer.totalCartItemsCount}'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const CartsListScreen(showAppBar: true),
                  ),
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            searchHeader,
            Expanded(child: pagesView),
          ],
        ),
      );
    }

    return Column(
      children: [
        searchHeader,
        Expanded(child: pagesView),
      ],
    );
  }

  Widget _emptyView(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Intenta ajustando los filtros de búsqueda.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ProductListTile extends StatelessWidget {
  final StoreProduct product;
  final MiniStore store;

  const _ProductListTile({required this.product, required this.store});

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ProductDetailScreen(product: product, store: store),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.shopping_bag_outlined, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                    Text(
                      product.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          'Q ${product.effectivePrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: Color(0xFF2E7D32),
                          ),
                        ),
                        if (product.hasOffer) ...[
                          const SizedBox(width: 6),
                          Text(
                            'Q ${product.price.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                iconSize: 18,
                onPressed: () {
                  buyer.addToCart(product, store);
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Agregado al carrito de ${store.name}'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreListTile extends StatelessWidget {
  final MiniStore store;

  const _StoreListTile({required this.store});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Color(store.accentColor).withValues(alpha: 0.2),
              child: Icon(Icons.storefront_rounded, color: Color(store.accentColor)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          store.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: store.isOpen ? Colors.green.shade50 : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          store.isOpen ? 'Abierto' : 'Cerrado',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: store.isOpen ? Colors.green.shade700 : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${store.category} · ${store.zone}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: store.delivery.map((d) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(d.icon, size: 12, color: scheme.primary),
                            const SizedBox(width: 4),
                            Text(
                              d.label,
                              style: TextStyle(fontSize: 10.5, color: scheme.onSurface),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

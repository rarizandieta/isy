import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/feed_item.dart';
import '../../domain/models/shopping_models.dart';
import '../store/product_editor_view.dart' show stockLabel;
import '../store/store_ui.dart' show MediaImage, storeAccentColor;
import 'carts_view.dart';
import 'checkout_view.dart';
import 'shopping_state.dart';
import 'shopping_ui.dart';

/// Detalle de un producto para el comprador (réplica del mock
/// `ProductDetailScreen`): foto, precio, disponibilidad, descripción, selector de
/// cantidad y barra inferior con "Al carrito" y "Comprar ahora". El precio que se
/// cobra lo confirma el servidor al agregar.
class ProductDetailView extends StatefulWidget {
  const ProductDetailView({super.key, required this.item});
  final FeedItem item;

  @override
  State<ProductDetailView> createState() => _ProductDetailViewState();
}

class _ProductDetailViewState extends State<ProductDetailView> {
  int _quantity = 1;
  bool _busy = false;

  bool get _soldOut => widget.item.product.stock == 'sold_out';

  @override
  Widget build(BuildContext context) {
    final shopping = context.watch<ShoppingState>();
    final scheme = Theme.of(context).colorScheme;
    final product = widget.item.product;
    final store = widget.item.store;
    final accent = storeAccentColor(store.accentColor);
    final total = product.effectivePrice * _quantity;
    final unit = product.unit?.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(store.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Carritos',
            icon: Badge(
              isLabelVisible: shopping.totalItemsCount > 0,
              label: Text('${shopping.totalItemsCount}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const CartsView(showAppBar: true)),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          SizedBox(
            height: 280,
            width: double.infinity,
            child: MediaImage(
              url: product.imageUrl,
              fit: BoxFit.cover,
              placeholder: Container(
                color: scheme.primaryContainer.withValues(alpha: 0.25),
                child: Icon(Icons.image_outlined, size: 84, color: scheme.primary.withValues(alpha: 0.7)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatQ(product.effectivePrice),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: kMoneyGreen),
                    ),
                    if (unit != null && unit.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 3),
                        child: Text('/ $unit', style: TextStyle(color: scheme.onSurfaceVariant)),
                      ),
                    if (product.hasOffer) ...[
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          formatQ(product.price),
                          style: TextStyle(color: scheme.onSurfaceVariant, decoration: TextDecoration.lineThrough),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      _soldOut ? Icons.remove_shopping_cart_outlined : Icons.inventory_2_outlined,
                      size: 16,
                      color: _soldOut ? scheme.error : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      stockLabel(product.stock),
                      style: TextStyle(color: _soldOut ? scheme.error : scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: accent.withValues(alpha: 0.15),
                      child: Icon(Icons.storefront_rounded, size: 16, color: accent),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(store.name, style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)),
                    ),
                  ],
                ),
                if ((product.description ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text('Descripción', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(product.description!.trim(), style: const TextStyle(height: 1.35)),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Cantidad', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Menos',
                            icon: const Icon(Icons.remove, size: 18),
                            onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text('$_quantity', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                          IconButton.filledTonal(
                            tooltip: 'Más',
                            icon: const Icon(Icons.add, size: 18),
                            onPressed: _quantity < 999 ? () => setState(() => _quantity++) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                onPressed: _busy || _soldOut ? null : () => _add(goToCheckout: false),
                child: const Text('Al carrito'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                onPressed: _busy || _soldOut ? null : () => _add(goToCheckout: true),
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(
                        _soldOut ? 'Agotado' : 'Comprar ahora · ${formatQ(total)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _add({required bool goToCheckout}) async {
    final shopping = context.read<ShoppingState>();
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    final res = await shopping.add(
      storeId: widget.item.store.id,
      productId: widget.item.product.id,
      quantity: _quantity,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.error != null) {
      showSnack(context, res.error!);
      return;
    }
    if (goToCheckout) {
      await navigator.push<void>(MaterialPageRoute(builder: (_) => CheckoutView(cartId: res.cart!.id)));
      return;
    }
    showSnack(
      context,
      '$_quantity x ${widget.item.product.name} agregados al carrito',
      action: SnackBarAction(
        label: 'Ver Carrito',
        onPressed: () => navigator.push<void>(MaterialPageRoute(builder: (_) => const CartsView(showAppBar: true))),
      ),
    );
  }
}

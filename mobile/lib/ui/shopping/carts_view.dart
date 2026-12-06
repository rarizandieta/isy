import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/shopping_models.dart';
import 'checkout_view.dart';
import 'shopping_state.dart';
import 'shopping_ui.dart';

/// Carritos del comprador (réplica del mock `CartsListScreen`): un carrito por
/// tienda, selector de tienda si hay varios, productos con [-] cantidad [+],
/// resumen y barra inferior "Continuar al Checkout".
class CartsView extends StatefulWidget {
  const CartsView({super.key, this.showAppBar = false, this.onGoToExplore});

  /// En la pestaña "Carritos" no lleva AppBar propia; abierta como pantalla, sí.
  final bool showAppBar;
  final VoidCallback? onGoToExplore;

  @override
  State<CartsView> createState() => _CartsViewState();
}

class _CartsViewState extends State<CartsView> {
  int? _selectedCartId;
  final Set<int> _busyItems = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ShoppingState>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final shopping = context.watch<ShoppingState>();
    final carts = shopping.carts;
    if (_selectedCartId == null || shopping.cartById(_selectedCartId!) == null) {
      _selectedCartId = carts.isNotEmpty ? carts.first.id : null;
    }
    final cart = _selectedCartId == null ? null : shopping.cartById(_selectedCartId!);

    final Widget content;
    if (carts.isEmpty && shopping.loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (cart == null) {
      content = _empty(shopping);
    } else {
      content = _withCart(shopping, carts, cart);
    }

    if (!widget.showAppBar) return content;
    return Scaffold(appBar: AppBar(title: const Text('Mi Carrito')), body: content);
  }

  Widget _empty(ShoppingState shopping) {
    final canExplore = widget.onGoToExplore != null || widget.showAppBar;
    return RefreshIndicator(
      onRefresh: shopping.refresh,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: c.maxHeight,
            child: BigEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Tu carrito está vacío',
              message: 'Explora productos en las tiendas cercanas y agrégalos para armar tu pedido.',
              actionLabel: canExplore ? 'Explorar tiendas y productos' : null,
              actionIcon: Icons.storefront_outlined,
              onAction: widget.onGoToExplore ?? (widget.showAppBar ? () => Navigator.maybePop(context) : null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _withCart(ShoppingState shopping, List<Cart> carts, Cart cart) {
    return Column(
      children: [
        if (carts.length > 1)
          _StorePicker(carts: carts, selectedId: cart.id, onSelect: (id) => setState(() => _selectedCartId = id)),
        Expanded(
          child: RefreshIndicator(
            onRefresh: shopping.refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StoreHeader(cart: cart, onClear: () => _confirmClear(cart)),
                const SizedBox(height: 16),
                const SectionTitle('Productos en tu carrito'),
                for (final item in cart.items) ...[
                  _CartItemTile(
                    item: item,
                    busy: _busyItems.contains(item.id),
                    onChange: (q) => _setQuantity(cart, item, q),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
                _Summary(cart: cart),
              ],
            ),
          ),
        ),
        BottomActionBar(
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Subtotal', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  Text(
                    formatQ(cart.subtotal),
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kMoneyGreen),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                  onPressed: _busyItems.isEmpty
                      ? () => Navigator.push<void>(
                            context,
                            MaterialPageRoute(builder: (_) => CheckoutView(cartId: cart.id)),
                          )
                      : null,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                  label: const Text('Continuar al Checkout', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _setQuantity(Cart cart, CartItem item, int quantity) async {
    setState(() => _busyItems.add(item.id));
    final err = await context.read<ShoppingState>().setQuantity(cart, item, quantity);
    if (!mounted) return;
    setState(() => _busyItems.remove(item.id));
    if (err != null) showSnack(context, err);
  }

  Future<void> _confirmClear(Cart cart) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Vaciar carrito?'),
        content: Text('Se eliminarán todos los productos de "${cart.storeName}".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await context.read<ShoppingState>().clear(cart);
    if (err != null && mounted) showSnack(context, err);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.cart});
  final Cart cart;

  @override
  Widget build(BuildContext context) {
    return OutlinedCard(
      padding: const EdgeInsets.all(16),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Resumen de compra', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          AmountRow('Subtotal productos', formatQ(cart.subtotal)),
          const SizedBox(height: 6),
          Text(
            'El costo de envío se calcula en el checkout según la modalidad que elijas.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _StorePicker extends StatelessWidget {
  const _StorePicker({required this.carts, required this.selectedId, required this.onSelect});
  final List<Cart> carts;
  final int selectedId;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TIENDAS CON PRODUCTOS (${carts.length})',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: scheme.primary, letterSpacing: 0.5),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: carts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = carts[i];
                final sel = c.id == selectedId;
                return ChoiceChip(
                  avatar: Icon(Icons.storefront_rounded, size: 16, color: sel ? scheme.onPrimary : scheme.primary),
                  label: Text('${c.storeName} (${c.itemsCount})'),
                  selected: sel,
                  showCheckmark: false,
                  onSelected: (_) => onSelect(c.id),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                    color: sel ? scheme.onPrimary : scheme.onSurface,
                  ),
                  selectedColor: scheme.primary,
                  backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreHeader extends StatelessWidget {
  const _StoreHeader({required this.cart, required this.onClear});
  final Cart cart;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedCard(
      radius: 16,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: scheme.primaryContainer.withValues(alpha: 0.5),
            child: Icon(Icons.storefront_rounded, color: scheme.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cart.storeName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  '${cart.itemsCount} ${cart.itemsCount == 1 ? 'producto' : 'productos'}',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Vaciar carrito de esta tienda',
            icon: Icon(Icons.delete_outline, color: scheme.onSurfaceVariant, size: 20),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({required this.item, required this.busy, required this.onChange});
  final CartItem item;
  final bool busy;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unit = item.unitName == null ? '' : ' / ${item.unitName}';
    return OutlinedCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ProductThumb(imageUrl: item.imageUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text('${formatQ(item.unitPrice)}$unit', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text(
                  formatQ(item.lineTotal),
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: kMoneyGreen),
                ),
              ],
            ),
          ),
          _QuantityStepper(item: item, busy: busy, onChange: onChange),
        ],
      ),
    );
  }
}

/// Controles [-] cantidad [+]. Con cantidad 1, el "-" se vuelve un bote rojo (quitar).
class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.item, required this.busy, required this.onChange});
  final CartItem item;
  final bool busy;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = item.quantity == 1;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            tooltip: last ? 'Quitar' : 'Menos',
            icon: Icon(last ? Icons.delete_outline : Icons.remove, color: last ? scheme.error : null),
            onPressed: busy ? null : () => onChange(item.quantity - 1),
          ),
          SizedBox(
            width: 24,
            child: busy
                ? const Center(child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)))
                : Text(
                    '${item.quantity}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            tooltip: 'Más',
            icon: const Icon(Icons.add),
            onPressed: busy || item.quantity >= 999 ? null : () => onChange(item.quantity + 1),
          ),
        ],
      ),
    );
  }
}

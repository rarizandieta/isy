import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/buyer_controller.dart';
import '../../models/cart.dart';
import 'checkout_screen.dart';

/// Pantalla completa e interactiva de Carrito(s).
/// Muestra los productos, controles de cantidad, desglose de costos y botón de Checkout directo.
/// Si hay carritos en varias tiendas, permite alternar entre ellas con 1 toque.
class CartsListScreen extends StatefulWidget {
  final bool showAppBar;
  final VoidCallback? onGoToExplore;

  const CartsListScreen({
    super.key,
    this.showAppBar = false,
    this.onGoToExplore,
  });

  @override
  State<CartsListScreen> createState() => _CartsListScreenState();
}

class _CartsListScreenState extends State<CartsListScreen> {
  String? _selectedStoreId;

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerController>();
    final scheme = Theme.of(context).colorScheme;
    final carts = buyer.carts;

    // Si el carrito seleccionado ya no existe (ej. se vació o completó), seleccionamos el primero disponible
    if (_selectedStoreId == null || !carts.any((c) => c.storeId == _selectedStoreId)) {
      _selectedStoreId = carts.isNotEmpty ? carts.first.storeId : null;
    }

    final activeCart = carts.firstWhere(
      (c) => c.storeId == _selectedStoreId,
      orElse: () => carts.isNotEmpty
          ? carts.first
          : Cart(
              id: '',
              userId: '',
              storeId: '',
              storeName: '',
              storeCategory: '',
              items: [],
              updatedAt: DateTime.now(),
            ),
    );

    final content = carts.isEmpty
        ? _buildEmptyState(context, scheme)
        : Column(
            children: [
              // Selector de tienda si hay más de 1 carrito activo
              if (carts.length > 1)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TIENDAS CON PRODUCTOS (${carts.length})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: carts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (ctx, i) {
                            final c = carts[i];
                            final isSel = c.storeId == _selectedStoreId;
                            return ChoiceChip(
                              avatar: Icon(
                                Icons.storefront_rounded,
                                size: 16,
                                color: isSel ? scheme.onPrimary : scheme.primary,
                              ),
                              label: Text('${c.storeName} (${c.totalQuantity})'),
                              selected: isSel,
                              onSelected: (_) => setState(() => _selectedStoreId = c.storeId),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                color: isSel ? scheme.onPrimary : scheme.onSurface,
                              ),
                              selectedColor: scheme.primary,
                              backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: isSel ? Colors.transparent : Colors.grey.shade300,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

              // Contenido interactivo del carrito de la tienda activa
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Encabezado de la tienda activa
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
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
                                  Text(
                                    activeCart.storeName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${activeCart.storeCategory} · ${activeCart.totalQuantity} ${activeCart.totalQuantity == 1 ? 'producto' : 'productos'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Vaciar carrito de esta tienda',
                              icon: Icon(Icons.delete_outline, color: Colors.grey.shade600, size: 20),
                              onPressed: () => _confirmClearCart(context, buyer, activeCart),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Lista de productos con controles de cantidad directos
                      const Text(
                        'Productos en tu carrito',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: activeCart.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final item = activeCart.items[idx];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.shopping_bag_outlined, color: scheme.primary, size: 26),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Q ${item.unitPrice.toStringAsFixed(2)} / ${item.unit}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Q ${item.totalPrice.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2E7D32),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Controles de cantidad: [-] [qty] [+]
                                Container(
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
                                        icon: Icon(
                                          item.quantity == 1 ? Icons.delete_outline : Icons.remove,
                                          color: item.quantity == 1 ? Colors.red : null,
                                        ),
                                        onPressed: () {
                                          buyer.updateItemQuantity(
                                            activeCart.storeId,
                                            item.productId,
                                            -1,
                                          );
                                        },
                                      ),
                                      Text(
                                        '${item.quantity}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        iconSize: 18,
                                        icon: const Icon(Icons.add),
                                        onPressed: () {
                                          buyer.updateItemQuantity(
                                            activeCart.storeId,
                                            item.productId,
                                            1,
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Resumen de compra
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Resumen de compra',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Subtotal productos'),
                                Text('Q ${activeCart.subtotal.toStringAsFixed(2)}'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Envío estimado (local)'),
                                Text(
                                  'Q ${activeCart.estimatedDeliveryFee.toStringAsFixed(2)}',
                                  style: TextStyle(color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total estimado',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Q ${activeCart.estimatedTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF2E7D32),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),

              // Barra inferior fija con botón de Checkout directo
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Row(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total a pagar',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                          Text(
                            'Q ${activeCart.estimatedTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => CheckoutScreen(cart: activeCart),
                              ),
                            );
                          },
                          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                          label: const Text(
                            'Continuar al Checkout',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

    if (widget.showAppBar) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mi Carrito'),
        ),
        body: content,
      );
    }

    return content;
  }

  Widget _buildEmptyState(BuildContext context, ColorScheme scheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 52,
                color: scheme.primary.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tu carrito está vacío',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Explora productos en las tiendas cercanas y agrégalos con el botón "+" para armar tu pedido.',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600, height: 1.3),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: widget.onGoToExplore,
              icon: const Icon(Icons.storefront_outlined),
              label: const Text('Explorar tiendas y productos'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmClearCart(BuildContext context, BuyerController buyer, Cart cart) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('¿Vaciar carrito?'),
        content: Text('Se eliminarán todos los productos de "${cart.storeName}".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              buyer.clearCart(cart.storeId);
              Navigator.pop(dlgCtx);
            },
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
  }
}

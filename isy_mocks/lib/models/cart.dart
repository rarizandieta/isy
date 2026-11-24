/// Estado del carrito según ENUM cart_status de PostgreSQL.
enum CartStatus { active, checkedOut, abandoned, expired }

/// Artículo individual dentro de un carrito (tabla cart_items).
class CartItem {
  final String id;
  final String cartId;
  final String productId;
  final String name;
  final double unitPrice;
  final int quantity;
  final int imageSeed;
  final String unit;
  final String storeId;
  final Map<String, dynamic>? productSnapshot;

  const CartItem({
    required this.id,
    required this.cartId,
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.imageSeed,
    this.unit = 'pieza',
    required this.storeId,
    this.productSnapshot,
  });

  double get totalPrice => unitPrice * quantity;

  CartItem copyWith({
    int? quantity,
    double? unitPrice,
  }) {
    return CartItem(
      id: id,
      cartId: cartId,
      productId: productId,
      name: name,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      imageSeed: imageSeed,
      unit: unit,
      storeId: storeId,
      productSnapshot: productSnapshot,
    );
  }
}

/// Carrito independiente por tienda (tabla carts).
class Cart {
  final String id;
  final String userId;
  final String storeId;
  final String storeName;
  final String storeCategory;
  final int storeCoverSeed;
  final CartStatus status;
  final String currencyCode; // 'GTQ'
  final String? notes;
  final List<CartItem> items;
  final DateTime updatedAt;

  const Cart({
    required this.id,
    required this.userId,
    required this.storeId,
    required this.storeName,
    required this.storeCategory,
    this.storeCoverSeed = 1,
    this.status = CartStatus.active,
    this.currencyCode = 'GTQ',
    this.notes,
    required this.items,
    required this.updatedAt,
  });

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.totalPrice);

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);

  bool get isEmpty => items.isEmpty;

  /// Tarifa estimada de envío en GTQ
  double get estimatedDeliveryFee => 15.00;

  double get estimatedTotal => subtotal + estimatedDeliveryFee;

  Cart copyWith({
    CartStatus? status,
    String? notes,
    List<CartItem>? items,
    DateTime? updatedAt,
  }) {
    return Cart(
      id: id,
      userId: userId,
      storeId: storeId,
      storeName: storeName,
      storeCategory: storeCategory,
      storeCoverSeed: storeCoverSeed,
      status: status ?? this.status,
      currencyCode: currencyCode,
      notes: notes ?? this.notes,
      items: items ?? this.items,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

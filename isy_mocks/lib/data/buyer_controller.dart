import 'dart:math';
import 'package:flutter/material.dart';

import '../models/buyer_address.dart';
import '../models/buyer_notification.dart';
import '../models/cart.dart';
import '../models/mini_store.dart';
import '../models/order.dart';
import '../models/store_product.dart';

/// Controlador central del Módulo Comprador (en memoria para isy_mocks).
class BuyerController extends ChangeNotifier {
  BuyerController() {
    _initSeedData();
  }

  // --- Estado de Direcciones ---
  final List<BuyerAddress> _addresses = [];
  BuyerAddress? _activeAddress;

  List<BuyerAddress> get addresses => List.unmodifiable(_addresses);
  BuyerAddress? get activeAddress => _activeAddress;

  void selectActiveAddress(BuyerAddress address) {
    _activeAddress = address;
    notifyListeners();
  }

  void addAddress(BuyerAddress address) {
    if (address.isDefault || _addresses.isEmpty) {
      for (var i = 0; i < _addresses.length; i++) {
        _addresses[i] = _addresses[i].copyWith(isDefault: false);
      }
      _activeAddress = address;
    }
    _addresses.add(address);
    notifyListeners();
  }

  void updateAddress(BuyerAddress address) {
    final index = _addresses.indexWhere((a) => a.id == address.id);
    if (index >= 0) {
      if (address.isDefault) {
        for (var i = 0; i < _addresses.length; i++) {
          if (i != index) {
            _addresses[i] = _addresses[i].copyWith(isDefault: false);
          }
        }
      }
      _addresses[index] = address;
      if (_activeAddress?.id == address.id) {
        _activeAddress = address;
      }
      notifyListeners();
    }
  }

  void deleteAddress(String addressId) {
    _addresses.removeWhere((a) => a.id == addressId);
    if (_activeAddress?.id == addressId) {
      _activeAddress = _addresses.isNotEmpty ? _addresses.first : null;
    }
    notifyListeners();
  }

  void setDefaultAddress(String addressId) {
    for (var i = 0; i < _addresses.length; i++) {
      final isDef = _addresses[i].id == addressId;
      _addresses[i] = _addresses[i].copyWith(isDefault: isDef);
      if (isDef) {
        _activeAddress = _addresses[i];
      }
    }
    notifyListeners();
  }

  // --- Estado de Carritos (uno por tienda) ---
  final Map<String, Cart> _cartsByStore = {};

  List<Cart> get carts =>
      _cartsByStore.values.where((c) => !c.isEmpty).toList();

  int get totalCartItemsCount =>
      carts.fold(0, (sum, cart) => sum + cart.totalQuantity);

  int get activeCartsCount => carts.length;

  Cart? cartForStore(String storeId) => _cartsByStore[storeId];

  void addToCart(
    StoreProduct product,
    MiniStore store, {
    int quantity = 1,
  }) {
    final storeId = store.id;
    final existingCart = _cartsByStore[storeId];

    final newItem = CartItem(
      id: 'ci_${DateTime.now().microsecondsSinceEpoch}',
      cartId: existingCart?.id ?? 'cart_$storeId',
      productId: product.id,
      name: product.name,
      unitPrice: product.effectivePrice,
      quantity: quantity,
      imageSeed: product.imageSeed,
      unit: product.unit,
      storeId: storeId,
      productSnapshot: {
        'id': product.id,
        'name': product.name,
        'price': product.price,
        'offerPrice': product.offerPrice,
        'unit': product.unit,
      },
    );

    if (existingCart == null) {
      _cartsByStore[storeId] = Cart(
        id: 'cart_${DateTime.now().millisecondsSinceEpoch}',
        userId: 'u_juan',
        storeId: storeId,
        storeName: store.name,
        storeCategory: store.category,
        storeCoverSeed: store.coverSeed,
        items: [newItem],
        updatedAt: DateTime.now(),
      );
    } else {
      final items = List<CartItem>.from(existingCart.items);
      final itemIndex = items.indexWhere((i) => i.productId == product.id);

      if (itemIndex >= 0) {
        final existingItem = items[itemIndex];
        items[itemIndex] = existingItem.copyWith(
          quantity: existingItem.quantity + quantity,
        );
      } else {
        items.add(newItem);
      }

      _cartsByStore[storeId] = existingCart.copyWith(
        items: items,
        updatedAt: DateTime.now(),
      );
    }

    notifyListeners();
  }

  void updateItemQuantity(String storeId, String productId, int delta) {
    final cart = _cartsByStore[storeId];
    if (cart == null) return;

    final items = List<CartItem>.from(cart.items);
    final index = items.indexWhere((i) => i.productId == productId);
    if (index < 0) return;

    final newQty = items[index].quantity + delta;
    if (newQty <= 0) {
      items.removeAt(index);
    } else {
      items[index] = items[index].copyWith(quantity: newQty);
    }

    if (items.isEmpty) {
      _cartsByStore.remove(storeId);
    } else {
      _cartsByStore[storeId] = cart.copyWith(
        items: items,
        updatedAt: DateTime.now(),
      );
    }

    notifyListeners();
  }

  void removeItem(String storeId, String productId) {
    final cart = _cartsByStore[storeId];
    if (cart == null) return;

    final items =
        cart.items.where((i) => i.productId != productId).toList();
    if (items.isEmpty) {
      _cartsByStore.remove(storeId);
    } else {
      _cartsByStore[storeId] = cart.copyWith(
        items: items,
        updatedAt: DateTime.now(),
      );
    }
    notifyListeners();
  }

  void clearCart(String storeId) {
    _cartsByStore.remove(storeId);
    notifyListeners();
  }

  // --- Estado de Favoritos ---
  final Set<String> _favorites = {};

  bool isFavorite(String productId) => _favorites.contains(productId);

  void toggleFavorite(String productId) {
    if (_favorites.contains(productId)) {
      _favorites.remove(productId);
    } else {
      _favorites.add(productId);
    }
    notifyListeners();
  }

  // --- Filtros Rápidos de Home / Explorar ---
  String _activeQuickFilter = 'Todos';
  String get activeQuickFilter => _activeQuickFilter;

  void setQuickFilter(String filter) {
    _activeQuickFilter = filter;
    notifyListeners();
  }

  // --- Estado de Órdenes y Checkout ---
  final List<Order> _orders = [];

  List<Order> get orders => List.unmodifiable(_orders);
  List<Order> get activeOrders => _orders.where((o) => o.status.isActive).toList();
  List<Order> get completedOrders => _orders.where((o) => o.status.isCompleted).toList();
  List<Order> get cancelledOrders => _orders.where((o) => o.status.isCancelled).toList();

  Order? orderById(String id) {
    for (final o in _orders) {
      if (o.id == id || o.orderNumber == id) return o;
    }
    return null;
  }

  Order createOrder({
    required Cart cart,
    required FulfillmentType fulfillmentType,
    required BuyerPaymentMethod paymentMethod,
    BuyerAddress? deliveryAddress,
    String? notes,
    String? transactionReference,
  }) {
    final fee = fulfillmentType.defaultFee;
    final subtotal = cart.subtotal;
    final total = subtotal + fee;
    final orderId = 'ord_${DateTime.now().millisecondsSinceEpoch}';
    final randomNum = 10000 + Random().nextInt(89999);
    final orderNumber = 'ISY-$randomNum';

    final orderItems = cart.items
        .map(
          (i) => OrderItem(
            id: 'oi_${DateTime.now().microsecondsSinceEpoch}_${i.productId}',
            orderId: orderId,
            productId: i.productId,
            name: i.name,
            quantity: i.quantity,
            unitPrice: i.unitPrice,
            totalPrice: i.totalPrice,
            imageSeed: i.imageSeed,
            unit: i.unit,
          ),
        )
        .toList();

    final address = deliveryAddress ?? _activeAddress;
    final now = DateTime.now();

    final order = Order(
      id: orderId,
      orderNumber: orderNumber,
      userId: 'u_juan',
      cartId: cart.id,
      storeId: cart.storeId,
      storeName: cart.storeName,
      storeCategory: cart.storeCategory,
      storeCoverSeed: cart.storeCoverSeed,
      addressId: address?.id,
      addressLabel: address?.label ?? 'Recoger en tienda',
      addressFull: address?.fullAddress ?? 'Sin dirección seleccionada',
      fulfillmentType: fulfillmentType,
      currencyCode: 'GTQ',
      subtotal: subtotal,
      deliveryFee: fee,
      total: total,
      paymentMethod: paymentMethod,
      status: OrderStatus.confirmed,
      notes: notes,
      items: orderItems,
      statusHistory: [
        OrderStatusHistory(
          id: 'osh_1',
          orderId: orderId,
          newStatus: OrderStatus.confirmed,
          comment: 'Pedido recibido y confirmado por el sistema.',
          createdAt: now,
        ),
      ],
      payment: OrderPayment(
        id: 'pay_$orderId',
        orderId: orderId,
        paymentMethod: paymentMethod,
        amount: total,
        status: PaymentStatus.verified,
        transactionReference: transactionReference,
        processedAt: now,
      ),
      createdAt: now,
    );

    _orders.insert(0, order);
    _cartsByStore.remove(cart.storeId);

    // Notificación automática de compra
    addNotification(
      BuyerNotification(
        id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
        title: '¡Pedido confirmado! #$orderNumber',
        message: 'Tu compra en ${cart.storeName} por Q ${total.toStringAsFixed(2)} está confirmada.',
        type: NotificationEventType.orderConfirmed,
        orderId: order.id,
        createdAt: now,
      ),
    );

    notifyListeners();
    return order;
  }

  /// Permite simular el avance de estado de un pedido para probar la línea de tiempo.
  void advanceOrderStatus(String orderId) {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index < 0) return;

    final current = _orders[index];
    final next = switch (current.status) {
      OrderStatus.pendingPayment => OrderStatus.paymentSubmitted,
      OrderStatus.paymentSubmitted => OrderStatus.paymentVerified,
      OrderStatus.paymentVerified => OrderStatus.confirmed,
      OrderStatus.confirmed => OrderStatus.preparing,
      OrderStatus.preparing => current.fulfillmentType == FulfillmentType.pickup
          ? OrderStatus.readyForPickup
          : OrderStatus.outForDelivery,
      OrderStatus.readyForPickup => OrderStatus.delivered,
      OrderStatus.outForDelivery => OrderStatus.delivered,
      OrderStatus.shipped => OrderStatus.delivered,
      OrderStatus.delivered => OrderStatus.delivered,
      OrderStatus.cancelled => OrderStatus.cancelled,
      OrderStatus.rejected => OrderStatus.rejected,
      OrderStatus.refunded => OrderStatus.refunded,
    };

    if (next != current.status) {
      final now = DateTime.now();
      final history = List<OrderStatusHistory>.from(current.statusHistory)
        ..add(
          OrderStatusHistory(
            id: 'osh_${historyLength(current) + 1}',
            orderId: current.id,
            previousStatus: current.status,
            newStatus: next,
            comment: 'Cambio de estado automático simulado.',
            createdAt: now,
          ),
        );

      _orders[index] = current.copyWith(
        status: next,
        statusHistory: history,
      );

      // Notificación según el nuevo estado
      final (title, eventType) = switch (next) {
        OrderStatus.preparing => (
          '${current.storeName} está preparando tu pedido',
          NotificationEventType.preparing
        ),
        OrderStatus.outForDelivery => (
          'Tu pedido #${current.orderNumber} va en camino 🛵',
          NotificationEventType.outForDelivery
        ),
        OrderStatus.readyForPickup => (
          'Tu pedido #${current.orderNumber} está listo para recoger',
          NotificationEventType.orderConfirmed
        ),
        OrderStatus.delivered => (
          '¡Pedido entregado con éxito! #${current.orderNumber}',
          NotificationEventType.delivered
        ),
        _ => (
          'Actualización de tu pedido #${current.orderNumber}',
          NotificationEventType.orderConfirmed
        ),
      };

      addNotification(
        BuyerNotification(
          id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          message: 'Nuevo estado: ${next.label}',
          type: eventType,
          orderId: current.id,
          createdAt: now,
        ),
      );

      notifyListeners();
    }
  }

  int historyLength(Order o) => o.statusHistory.length;

  void cancelOrder(String orderId) {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index < 0) return;

    final current = _orders[index];
    final now = DateTime.now();
    final history = List<OrderStatusHistory>.from(current.statusHistory)
      ..add(
        OrderStatusHistory(
          id: 'osh_${current.statusHistory.length + 1}',
          orderId: current.id,
          previousStatus: current.status,
          newStatus: OrderStatus.cancelled,
          comment: 'Cancelado por el comprador.',
          createdAt: now,
        ),
      );

    _orders[index] = current.copyWith(
      status: OrderStatus.cancelled,
      statusHistory: history,
    );
    notifyListeners();
  }

  // --- Estado de Notificaciones ---
  final List<BuyerNotification> _notifications = [];

  List<BuyerNotification> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  void addNotification(BuyerNotification notification) {
    _notifications.insert(0, notification);
    notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index >= 0) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAllNotificationsAsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  // --- Inicialización de Seed Data ---
  void _initSeedData() {
    // 1. Direcciones iniciales
    final homeAddress = BuyerAddress(
      id: 'addr_1',
      userId: 'u_juan',
      label: 'Casa',
      addressType: AddressType.home,
      contactName: 'Juan Pérez',
      phone: '+502 5555-1234',
      country: 'Guatemala',
      state: 'Guatemala',
      city: 'Guatemala',
      zone: 'Zona 10',
      addressLine1: '14 Calle 3-45',
      addressLine2: 'Condado Almería, Apto 502',
      reference: 'Portón blanco frente al parque central',
      latitude: 14.5985,
      longitude: -90.5122,
      isDefault: true,
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    );

    final workAddress = BuyerAddress(
      id: 'addr_2',
      userId: 'u_juan',
      label: 'Oficina',
      addressType: AddressType.work,
      contactName: 'Juan Pérez',
      phone: '+502 5555-5678',
      country: 'Guatemala',
      state: 'Guatemala',
      city: 'Guatemala',
      zone: 'Zona 14',
      addressLine1: 'Avenida Las Américas 18-20',
      addressLine2: 'Torre Empresarial, Nivel 8',
      reference: 'Atrás de Europlaza',
      latitude: 14.5840,
      longitude: -90.5210,
      isDefault: false,
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
    );

    _addresses.addAll([homeAddress, workAddress]);
    _activeAddress = homeAddress;

    // 2. Carrito inicial de prueba en "Tienda La Esquina"
    _cartsByStore['s_esquina'] = Cart(
      id: 'cart_init_1',
      userId: 'u_juan',
      storeId: 's_esquina',
      storeName: 'Tienda La Esquina',
      storeCategory: 'Abarrotes',
      storeCoverSeed: 2,
      items: [
        const CartItem(
          id: 'ci_demo_1',
          cartId: 'cart_init_1',
          productId: 'p_cafe',
          name: 'Café de Antigua 500g',
          unitPrice: 65.00,
          quantity: 2,
          imageSeed: 1,
          unit: 'bolsa',
          storeId: 's_esquina',
        ),
        const CartItem(
          id: 'ci_demo_2',
          cartId: 'cart_init_1',
          productId: 'p_miel',
          name: 'Miel pura de abeja 350ml',
          unitPrice: 42.00,
          quantity: 1,
          imageSeed: 2,
          unit: 'frasco',
          storeId: 's_esquina',
        ),
      ],
      updatedAt: DateTime.now().subtract(const Duration(hours: 1)),
    );

    // 3. Órdenes iniciales de prueba
    final pastTime1 = DateTime.now().subtract(const Duration(hours: 2));
    final pastTime2 = DateTime.now().subtract(const Duration(days: 2));

    _orders.addAll([
      Order(
        id: 'ord_demo_active',
        orderNumber: 'ISY-38491',
        userId: 'u_juan',
        storeId: 's_esquina',
        storeName: 'Tienda La Esquina',
        storeCategory: 'Abarrotes',
        storeCoverSeed: 2,
        addressId: 'addr_1',
        addressLabel: 'Casa',
        addressFull: '14 Calle 3-45, Condado Almería, Apto 502, Zona 10',
        fulfillmentType: FulfillmentType.delivery,
        currencyCode: 'GTQ',
        subtotal: 107.00,
        deliveryFee: 15.00,
        total: 122.00,
        paymentMethod: BuyerPaymentMethod.cash,
        status: OrderStatus.outForDelivery,
        notes: 'Favor de timbrar al apartamento 502.',
        items: const [
          OrderItem(
            id: 'oi_1',
            orderId: 'ord_demo_active',
            productId: 'p_cafe',
            name: 'Café de Antigua 500g',
            quantity: 1,
            unitPrice: 65.00,
            totalPrice: 65.00,
            imageSeed: 1,
            unit: 'bolsa',
          ),
          OrderItem(
            id: 'oi_2',
            orderId: 'ord_demo_active',
            productId: 'p_miel',
            name: 'Miel pura de abeja 350ml',
            quantity: 1,
            unitPrice: 42.00,
            totalPrice: 42.00,
            imageSeed: 2,
            unit: 'frasco',
          ),
        ],
        statusHistory: [
          OrderStatusHistory(
            id: 'h_1',
            orderId: 'ord_demo_active',
            newStatus: OrderStatus.confirmed,
            comment: 'Pedido confirmado por el cliente',
            createdAt: pastTime1.subtract(const Duration(minutes: 50)),
          ),
          OrderStatusHistory(
            id: 'h_2',
            orderId: 'ord_demo_active',
            previousStatus: OrderStatus.confirmed,
            newStatus: OrderStatus.preparing,
            comment: 'Tienda empacando los productos',
            createdAt: pastTime1.subtract(const Duration(minutes: 30)),
          ),
          OrderStatusHistory(
            id: 'h_3',
            orderId: 'ord_demo_active',
            previousStatus: OrderStatus.preparing,
            newStatus: OrderStatus.outForDelivery,
            comment: 'Repartidor Carlos va en camino',
            createdAt: pastTime1.subtract(const Duration(minutes: 10)),
          ),
        ],
        createdAt: pastTime1,
      ),
      Order(
        id: 'ord_demo_delivered',
        orderNumber: 'ISY-29104',
        userId: 'u_juan',
        storeId: 's_dulcehogar',
        storeName: 'Dulce Hogar',
        storeCategory: 'Hogar',
        storeCoverSeed: 4,
        addressId: 'addr_1',
        addressLabel: 'Casa',
        addressFull: '14 Calle 3-45, Condado Almería, Apto 502, Zona 10',
        fulfillmentType: FulfillmentType.shipping,
        currencyCode: 'GTQ',
        subtotal: 180.00,
        deliveryFee: 30.00,
        total: 210.00,
        paymentMethod: BuyerPaymentMethod.card,
        status: OrderStatus.delivered,
        items: const [
          OrderItem(
            id: 'oi_3',
            orderId: 'ord_demo_delivered',
            productId: 'p_lampara',
            name: 'Lámpara de mesa minimalista',
            quantity: 1,
            unitPrice: 180.00,
            totalPrice: 180.00,
            imageSeed: 3,
            unit: 'pieza',
          ),
        ],
        statusHistory: [
          OrderStatusHistory(
            id: 'h_4',
            orderId: 'ord_demo_delivered',
            newStatus: OrderStatus.confirmed,
            createdAt: pastTime2.subtract(const Duration(hours: 10)),
          ),
          OrderStatusHistory(
            id: 'h_5',
            orderId: 'ord_demo_delivered',
            newStatus: OrderStatus.shipped,
            createdAt: pastTime2.subtract(const Duration(hours: 5)),
          ),
          OrderStatusHistory(
            id: 'h_6',
            orderId: 'ord_demo_delivered',
            newStatus: OrderStatus.delivered,
            comment: 'Entregado y recibido por Juan',
            createdAt: pastTime2,
          ),
        ],
        createdAt: pastTime2,
      ),
    ]);

    // 4. Notificaciones iniciales
    _notifications.addAll([
      BuyerNotification(
        id: 'notif_1',
        title: 'Tu pedido va en camino 🛵',
        message: 'La orden #ISY-38491 de Tienda La Esquina está en camino con el repartidor.',
        type: NotificationEventType.outForDelivery,
        orderId: 'ord_demo_active',
        createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
      BuyerNotification(
        id: 'notif_2',
        title: 'Pedido entregado',
        message: 'Tu compra en Dulce Hogar (#ISY-29104) fue entregada.',
        type: NotificationEventType.delivered,
        orderId: 'ord_demo_delivered',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        isRead: true,
      ),
      BuyerNotification(
        id: 'notif_3',
        title: '¡Promoción especial del día!',
        message: 'Envíos a Q10 en todas las tiendas de repostería y café.',
        type: NotificationEventType.promotion,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
        isRead: true,
      ),
    ]);
  }
}

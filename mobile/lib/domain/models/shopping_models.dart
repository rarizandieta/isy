import 'package:flutter/material.dart';

/// Modelos de Compras (microservicio `shopping`, vía gateway). Los montos llegan
/// como número (quetzales) y los enums conservan el valor "wire" del backend.

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? _doubleOrNull(Object? v) => v == null ? null : _double(v);
String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

T _byWire<T>(List<T> values, String Function(T) wire, Object? raw, T fallback) {
  for (final v in values) {
    if (wire(v) == raw) return v;
  }
  return fallback;
}

/// Precio con el formato del mock: "Q 12.50".
String formatQ(num value) => 'Q ${value.toStringAsFixed(2)}';

// ---------------------------------------------------------------- enums

enum AddressType {
  home('home', 'Casa', Icons.home_outlined),
  work('work', 'Trabajo', Icons.work_outline),
  other('other', 'Otro', Icons.location_on_outlined);

  const AddressType(this.wire, this.label, this.icon);
  final String wire;
  final String label;
  final IconData icon;
  static AddressType parse(Object? raw) => _byWire(values, (e) => e.wire, raw, AddressType.other);
}

enum FulfillmentType {
  pickup('pickup', 'Recoger en tienda', 'Pasa por tu pedido a la tienda', Icons.storefront_outlined),
  delivery('delivery', 'Entrega local', 'Te lo llevamos a tu dirección', Icons.delivery_dining_outlined),
  shipping('shipping', 'Envío nacional', 'Envío por paquetería', Icons.local_shipping_outlined);

  const FulfillmentType(this.wire, this.label, this.description, this.icon);
  final String wire;
  final String label;
  final String description;
  final IconData icon;

  /// Tarifa que cobra el servidor (la app solo la muestra; el backend la confirma).
  double get fee => switch (this) {
        FulfillmentType.pickup => 0,
        FulfillmentType.delivery => 15,
        FulfillmentType.shipping => 30,
      };

  static FulfillmentType parse(Object? raw) => _byWire(values, (e) => e.wire, raw, FulfillmentType.pickup);
}

enum PaymentMethod {
  cash('cash', 'Efectivo', 'Pagas contra entrega', Icons.payments_outlined),
  transfer('transfer', 'Transferencia', 'Ingresa el número de boleta o referencia', Icons.account_balance_outlined),
  card('card', 'Tarjeta', 'Ingresa el número de voucher', Icons.credit_card_outlined);

  const PaymentMethod(this.wire, this.label, this.subtitle, this.icon);
  final String wire;
  final String label;
  final String subtitle;
  final IconData icon;
  static PaymentMethod parse(Object? raw) => _byWire(values, (e) => e.wire, raw, PaymentMethod.cash);
}

enum OrderStatus {
  pendingPayment('pending_payment', 'Pendiente de pago', Color(0xFFEF6C00), Icons.hourglass_empty_rounded),
  paymentSubmitted('payment_submitted', 'Pago enviado', Color(0xFF8E24AA), Icons.upload_file_rounded),
  paymentVerified('payment_verified', 'Pago verificado', Color(0xFF3949AB), Icons.verified_outlined),
  confirmed('confirmed', 'Confirmado', Color(0xFF1E88E5), Icons.check_circle_outline),
  preparing('preparing', 'En preparación', Color(0xFFF9A825), Icons.inventory_2_outlined),
  readyForPickup('ready_for_pickup', 'Listo para recoger', Color(0xFF00897B), Icons.storefront_outlined),
  outForDelivery('out_for_delivery', 'En camino con repartidor', Color(0xFF00897B), Icons.delivery_dining_outlined),
  shipped('shipped', 'Enviado', Color(0xFF00897B), Icons.local_shipping_outlined),
  delivered('delivered', 'Entregado', Color(0xFF2E7D32), Icons.task_alt_rounded),
  cancelled('cancelled', 'Cancelado', Color(0xFF757575), Icons.cancel_outlined),
  rejected('rejected', 'Rechazado', Color(0xFFD32F2F), Icons.block_rounded);

  const OrderStatus(this.wire, this.label, this.color, this.icon);
  final String wire;
  final String label;
  final Color color;
  final IconData icon;

  bool get isClosed => this == delivered || this == cancelled || this == rejected;
  bool get isCancelled => this == cancelled || this == rejected;

  static OrderStatus parse(Object? raw) => _byWire(values, (e) => e.wire, raw, OrderStatus.pendingPayment);
}

/// Acciones del ciclo de vida (`POST /orders/:id/actions/:action`).
enum OrderAction {
  pay('pay', 'Informar pago'),
  cancel('cancel', 'Cancelar pedido'),
  verifyPayment('verify_payment', 'Verificar pago'),
  confirm('confirm', 'Confirmar pedido'),
  reject('reject', 'Rechazar'),
  prepare('prepare', 'Empezar a preparar'),
  ready('ready', 'Listo para recoger'),
  dispatch('dispatch', 'Despachar'),
  deliver('deliver', 'Marcar entregado');

  const OrderAction(this.wire, this.label);
  final String wire;
  final String label;

  bool get isDestructive => this == cancel || this == reject;

  static OrderAction? tryParse(Object? raw) {
    for (final v in values) {
      if (v.wire == raw) return v;
    }
    return null;
  }
}

/// Pestañas de pedidos.
enum OrderGroup {
  active('active', 'Activos'),
  completed('completed', 'Completados'),
  cancelled('cancelled', 'Cancelados');

  const OrderGroup(this.wire, this.label);
  final String wire;
  final String label;
}

// ---------------------------------------------------------------- direcciones

class BuyerAddress {
  const BuyerAddress({
    required this.id,
    required this.label,
    required this.addressType,
    required this.contactName,
    this.phone,
    required this.country,
    this.state,
    this.city,
    this.zone,
    required this.addressLine1,
    this.addressLine2,
    this.reference,
    this.latitude,
    this.longitude,
    required this.isDefault,
  });

  final int id;
  final String label;
  final AddressType addressType;
  final String contactName;
  final String? phone;
  final String country;
  final String? state;
  final String? city;
  final String? zone;
  final String addressLine1;
  final String? addressLine2;
  final String? reference;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  bool get hasLocation => latitude != null && longitude != null;

  /// "14 calle 3-45, Condado Almería, Zona 10, Guatemala".
  String get fullAddress => [addressLine1, addressLine2, zone, city, state]
      .whereType<String>()
      .where((s) => s.trim().isNotEmpty)
      .join(', ');

  factory BuyerAddress.fromJson(Map<String, dynamic> j) => BuyerAddress(
        id: _int(j['id']),
        label: (j['label'] ?? '').toString(),
        addressType: AddressType.parse(j['addressType']),
        contactName: (j['contactName'] ?? '').toString(),
        phone: _str(j['phone']),
        country: (j['country'] ?? 'Guatemala').toString(),
        state: _str(j['state']),
        city: _str(j['city']),
        zone: _str(j['zone']),
        addressLine1: (j['addressLine1'] ?? '').toString(),
        addressLine2: _str(j['addressLine2']),
        reference: _str(j['reference']),
        latitude: _doubleOrNull(j['latitude']),
        longitude: _doubleOrNull(j['longitude']),
        isDefault: j['isDefault'] == true,
      );
}

/// Datos del formulario de dirección (crear / editar).
class AddressDraft {
  AddressDraft({
    this.label = '',
    this.addressType = AddressType.home,
    this.contactName = '',
    this.phone = '',
    this.country = 'Guatemala',
    this.state = '',
    this.city = '',
    this.zone = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.reference = '',
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  String label;
  AddressType addressType;
  String contactName;
  String phone;
  String country;
  String state;
  String city;
  String zone;
  String addressLine1;
  String addressLine2;
  String reference;
  double? latitude;
  double? longitude;
  bool isDefault;

  bool get hasLocation => latitude != null && longitude != null;

  factory AddressDraft.fromAddress(BuyerAddress a) => AddressDraft(
        label: a.label,
        addressType: a.addressType,
        contactName: a.contactName,
        phone: a.phone ?? '',
        country: a.country,
        state: a.state ?? '',
        city: a.city ?? '',
        zone: a.zone ?? '',
        addressLine1: a.addressLine1,
        addressLine2: a.addressLine2 ?? '',
        reference: a.reference ?? '',
        latitude: a.latitude,
        longitude: a.longitude,
        isDefault: a.isDefault,
      );

  /// En edición, los opcionales vacíos viajan como null (los borra).
  Map<String, dynamic> toJson({required bool editing}) {
    Object? opt(String v) => v.trim().isEmpty ? (editing ? null : _omit) : v.trim();
    // El backend acepta 7 decimales (~1 cm) y exige latitud y longitud juntas.
    Object? coord(double? v) =>
        hasLocation ? double.parse(v!.toStringAsFixed(7)) : (editing ? null : _omit);
    final map = <String, dynamic>{
      'label': label.trim(),
      'addressType': addressType.wire,
      'contactName': contactName.trim(),
      'phone': opt(phone),
      'country': country.trim().isEmpty ? 'Guatemala' : country.trim(),
      'state': opt(state),
      'city': opt(city),
      'zone': opt(zone),
      'addressLine1': addressLine1.trim(),
      'addressLine2': opt(addressLine2),
      'reference': opt(reference),
      'latitude': coord(latitude),
      'longitude': coord(longitude),
      if (!editing || isDefault) 'isDefault': isDefault,
    };
    map.removeWhere((_, v) => identical(v, _omit));
    return map;
  }
}

const Object _omit = Object();

// ---------------------------------------------------------------- carritos

class CartItem {
  const CartItem({
    required this.id,
    required this.productId,
    required this.name,
    this.unitName,
    this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  final int id;
  final int productId;
  final String name;
  final String? unitName;
  final String? imageUrl;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        id: _int(j['id']),
        productId: _int(j['productId']),
        name: (j['name'] ?? '').toString(),
        unitName: _str(j['unitName']),
        imageUrl: _str(j['imageUrl']),
        unitPrice: _double(j['unitPrice']),
        quantity: _int(j['quantity']),
        lineTotal: _double(j['lineTotal']),
      );
}

class Cart {
  const Cart({
    required this.id,
    required this.storeId,
    required this.storeName,
    this.storeLogoUrl,
    this.storeAccentColor,
    required this.items,
    required this.itemsCount,
    required this.subtotal,
  });

  final int id;
  final int storeId;
  final String storeName;
  final String? storeLogoUrl;
  final String? storeAccentColor;
  final List<CartItem> items;

  /// Unidades totales (suma de cantidades).
  final int itemsCount;
  final double subtotal;

  factory Cart.fromJson(Map<String, dynamic> j) => Cart(
        id: _int(j['id']),
        storeId: _int(j['storeId']),
        storeName: (j['storeName'] ?? '').toString(),
        storeLogoUrl: _str(j['storeLogoUrl']),
        storeAccentColor: _str(j['storeAccentColor']),
        items: (j['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CartItem.fromJson)
            .toList(),
        itemsCount: _int(j['itemsCount']),
        subtotal: _double(j['subtotal']),
      );
}

// ---------------------------------------------------------------- pedidos

class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.orderNumber,
    required this.storeId,
    required this.storeName,
    this.storeLogoUrl,
    required this.status,
    required this.fulfillmentType,
    required this.paymentMethod,
    required this.total,
    required this.itemsCount,
    this.createdAt,
  });

  final int id;
  final String orderNumber;
  final int storeId;
  final String storeName;
  final String? storeLogoUrl;
  final OrderStatus status;
  final FulfillmentType fulfillmentType;
  final PaymentMethod paymentMethod;
  final double total;
  final int itemsCount;
  final DateTime? createdAt;

  factory OrderSummary.fromJson(Map<String, dynamic> j) => OrderSummary(
        id: _int(j['id']),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        storeId: _int(j['storeId']),
        storeName: (j['storeName'] ?? '').toString(),
        storeLogoUrl: _str(j['storeLogoUrl']),
        status: OrderStatus.parse(j['status']),
        fulfillmentType: FulfillmentType.parse(j['fulfillmentType']),
        paymentMethod: PaymentMethod.parse(j['paymentMethod']),
        total: _double(j['total']),
        itemsCount: _int(j['itemsCount']),
        createdAt: _date(j['createdAt']),
      );
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.name,
    this.unitName,
    this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  final int productId;
  final String name;
  final String? unitName;
  final String? imageUrl;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        productId: _int(j['productId']),
        name: (j['name'] ?? '').toString(),
        unitName: _str(j['unitName']),
        imageUrl: _str(j['imageUrl']),
        unitPrice: _double(j['unitPrice']),
        quantity: _int(j['quantity']),
        lineTotal: _double(j['lineTotal']),
      );
}

class OrderEvent {
  const OrderEvent({required this.status, this.at, this.note, required this.bySeller});
  final OrderStatus status;
  final DateTime? at;
  final String? note;
  final bool bySeller;

  factory OrderEvent.fromJson(Map<String, dynamic> j) => OrderEvent(
        status: OrderStatus.parse(j['status']),
        at: _date(j['at']),
        note: _str(j['note']),
        bySeller: j['by'] == 'seller',
      );
}

/// Foto de la dirección guardada en el pedido.
class OrderAddress {
  const OrderAddress({
    required this.label,
    required this.contactName,
    this.phone,
    required this.fullAddress,
    this.reference,
  });

  final String label;
  final String contactName;
  final String? phone;
  final String fullAddress;
  final String? reference;

  factory OrderAddress.fromJson(Map<String, dynamic> j) => OrderAddress(
        label: (j['label'] ?? '').toString(),
        contactName: (j['contactName'] ?? '').toString(),
        phone: _str(j['phone']),
        fullAddress: [j['addressLine1'], j['addressLine2'], j['zone'], j['city'], j['state']]
            .whereType<String>()
            .where((s) => s.trim().isNotEmpty)
            .join(', '),
        reference: _str(j['reference']),
      );
}

class OrderDetail extends OrderSummary {
  const OrderDetail({
    required super.id,
    required super.orderNumber,
    required super.storeId,
    required super.storeName,
    super.storeLogoUrl,
    required super.status,
    required super.fulfillmentType,
    required super.paymentMethod,
    required super.total,
    required super.itemsCount,
    super.createdAt,
    required this.subtotal,
    required this.deliveryFee,
    this.deliveryAddress,
    this.notes,
    this.paymentReference,
    required this.items,
    required this.history,
    required this.isSeller,
    required this.allowedActions,
  });

  final double subtotal;
  final double deliveryFee;
  final OrderAddress? deliveryAddress;
  final String? notes;
  final String? paymentReference;
  final List<OrderItem> items;
  final List<OrderEvent> history;

  /// true si quien consulta es el vendedor (si no, el comprador).
  final bool isSeller;
  final List<OrderAction> allowedActions;

  factory OrderDetail.fromJson(Map<String, dynamic> j) {
    final s = OrderSummary.fromJson(j);
    final addr = j['deliveryAddress'];
    return OrderDetail(
      id: s.id,
      orderNumber: s.orderNumber,
      storeId: s.storeId,
      storeName: s.storeName,
      storeLogoUrl: s.storeLogoUrl,
      status: s.status,
      fulfillmentType: s.fulfillmentType,
      paymentMethod: s.paymentMethod,
      total: s.total,
      itemsCount: s.itemsCount,
      createdAt: s.createdAt,
      subtotal: _double(j['subtotal']),
      deliveryFee: _double(j['deliveryFee']),
      deliveryAddress: addr is Map<String, dynamic> ? OrderAddress.fromJson(addr) : null,
      notes: _str(j['notes']),
      paymentReference: _str(j['paymentReference']),
      items: (j['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
      history: (j['history'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OrderEvent.fromJson)
          .toList(),
      isSeller: j['role'] == 'seller',
      allowedActions: (j['allowedActions'] as List? ?? const [])
          .map(OrderAction.tryParse)
          .whereType<OrderAction>()
          .toList(),
    );
  }
}

class OrderCounts {
  const OrderCounts({this.active = 0, this.completed = 0, this.cancelled = 0});
  final int active;
  final int completed;
  final int cancelled;

  int of(OrderGroup g) => switch (g) {
        OrderGroup.active => active,
        OrderGroup.completed => completed,
        OrderGroup.cancelled => cancelled,
      };

  factory OrderCounts.fromJson(Map<String, dynamic>? j) => j == null
      ? const OrderCounts()
      : OrderCounts(active: _int(j['active']), completed: _int(j['completed']), cancelled: _int(j['cancelled']));
}

class OrderPage {
  const OrderPage({required this.items, required this.counts});
  final List<OrderSummary> items;
  final OrderCounts counts;

  factory OrderPage.fromJson(Map<String, dynamic> j) => OrderPage(
        items: (j['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(OrderSummary.fromJson)
            .toList(),
        counts: OrderCounts.fromJson(j['counts'] as Map<String, dynamic>?),
      );
}

/// Datos del checkout. `expectedTotal` es lo que el comprador ve y acepta pagar.
class CheckoutDraft {
  const CheckoutDraft({
    required this.cartId,
    required this.fulfillmentType,
    required this.paymentMethod,
    this.addressId,
    this.notes,
    this.paymentReference,
    required this.expectedTotal,
  });

  final int cartId;
  final FulfillmentType fulfillmentType;
  final PaymentMethod paymentMethod;
  final int? addressId;
  final String? notes;
  final String? paymentReference;
  final double expectedTotal;

  Map<String, dynamic> toJson() => {
        'cartId': cartId,
        'fulfillmentType': fulfillmentType.wire,
        'paymentMethod': paymentMethod.wire,
        if (fulfillmentType != FulfillmentType.pickup && addressId != null) 'addressId': addressId,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
        if (paymentMethod != PaymentMethod.cash && paymentReference != null && paymentReference!.trim().isNotEmpty)
          'paymentReference': paymentReference!.trim(),
        'expectedTotal': double.parse(expectedTotal.toStringAsFixed(2)),
      };
}

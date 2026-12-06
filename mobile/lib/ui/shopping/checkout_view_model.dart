import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/mini_store.dart';
import '../../domain/models/shopping_models.dart';

/// ViewModel del checkout. Carga el carrito, las opciones REALES de la tienda
/// (entregas y pagos que ofrece) y las direcciones del comprador. El total que se
/// muestra es el que se envía como `expectedTotal`: si el servidor calcula otro
/// (cambió un precio), responde 409 y aquí se recarga el carrito.
class CheckoutViewModel extends ChangeNotifier {
  CheckoutViewModel(this._shopping, this._stores, this.cartId) {
    load();
  }

  final ShoppingRepository _shopping;
  final StoreRepository _stores;
  final int cartId;

  /// Una sola clave por pantalla: reintentar el mismo "Confirmar" no duplica el pedido.
  final String idempotencyKey = _randomKey();

  Cart? cart;
  bool storeOpen = true;
  List<FulfillmentType> fulfillmentOptions = const [];
  List<PaymentMethod> paymentOptions = const [];
  List<BuyerAddress> addresses = const [];

  FulfillmentType? fulfillment;
  PaymentMethod? payment;
  BuyerAddress? address;
  String notes = '';
  String reference = '';

  bool loading = true;
  bool submitting = false;
  String? error;

  bool get needsAddress => fulfillment != null && fulfillment != FulfillmentType.pickup;
  double get fee => fulfillment?.fee ?? 0;
  double get total => (cart?.subtotal ?? 0) + fee;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    final c = await _shopping.getCart(cartId);
    switch (c) {
      case Ok(:final value):
        cart = value;
      case Err(:final failure):
        error = messageFor(failure);
        loading = false;
        notifyListeners();
        return;
    }
    final storeFuture = _stores.getStore(cart!.storeId);
    final addrsFuture = _shopping.listAddresses();
    final Result<MiniStore> store = await storeFuture;
    final Result<List<BuyerAddress>> addrs = await addrsFuture;
    switch (store) {
      case Ok(:final value):
        storeOpen = value.isOpen;
        fulfillmentOptions = FulfillmentType.values.where((f) => value.deliveryOptions.contains(f.wire)).toList();
        paymentOptions = PaymentMethod.values.where((p) => value.paymentMethods.contains(p.wire)).toList();
      case Err(:final failure):
        error = messageFor(failure);
    }
    if (addrs case Ok(:final value)) {
      addresses = value;
      address ??= addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;
    }
    fulfillment ??= fulfillmentOptions.contains(FulfillmentType.delivery)
        ? FulfillmentType.delivery
        : fulfillmentOptions.firstOrNull;
    payment ??= paymentOptions.firstOrNull;
    loading = false;
    notifyListeners();
  }

  void setFulfillment(FulfillmentType f) {
    fulfillment = f;
    notifyListeners();
  }

  void setPayment(PaymentMethod p) {
    payment = p;
    notifyListeners();
  }

  void setAddress(BuyerAddress a) {
    address = a;
    notifyListeners();
  }

  /// Primer problema que impide confirmar, o null.
  String? validate() {
    if (cart == null || cart!.items.isEmpty) return 'El carrito está vacío.';
    if (!storeOpen) return 'La tienda está cerrada en este momento y no recibe pedidos.';
    if (fulfillment == null) return 'La tienda no tiene modalidades de entrega configuradas.';
    if (payment == null) return 'La tienda no tiene métodos de pago configurados.';
    if (needsAddress && address == null) return 'Selecciona una dirección de entrega.';
    return null;
  }

  /// Crea el pedido. Devuelve el pedido o un mensaje de error (en 409 recarga el carrito).
  Future<({OrderDetail? order, String? error})> submit() async {
    final invalid = validate();
    if (invalid != null) return (order: null, error: invalid);
    submitting = true;
    notifyListeners();
    final result = await _shopping.checkout(
      CheckoutDraft(
        cartId: cartId,
        fulfillmentType: fulfillment!,
        paymentMethod: payment!,
        addressId: needsAddress ? address!.id : null,
        notes: notes,
        paymentReference: payment == PaymentMethod.cash ? null : reference,
        expectedTotal: total,
      ),
      idempotencyKey,
    );
    submitting = false;
    switch (result) {
      case Ok(:final value):
        notifyListeners();
        return (order: value, error: null);
      case Err(:final failure):
        // Precio o disponibilidad cambiaron: se muestra el carrito actualizado.
        final fresh = await _shopping.getCart(cartId);
        if (fresh case Ok(:final value)) cart = value;
        notifyListeners();
        return (order: null, error: messageFor(failure));
    }
  }

  static String _randomKey() {
    final r = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return 'co-${List.generate(24, (_) => chars[r.nextInt(chars.length)]).join()}';
  }
}

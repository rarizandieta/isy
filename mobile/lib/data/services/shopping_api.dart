import 'dart:convert';

import '../../domain/models/shopping_models.dart';
import 'json_api.dart';

/// Cliente de la API de Compras (microservicio `shopping`, vía gateway). El
/// gateway valida el token e inyecta la identidad: aquí nunca se envía el
/// usuario ni precios (el servidor los toma de ministores).
class ShoppingApi extends JsonApi {
  ShoppingApi({super.client, super.baseUrl});

  List<T> _list<T>(dynamic decoded, T Function(Map<String, dynamic>) f) => decoded is List
      ? decoded.whereType<Map<String, dynamic>>().map(f).toList()
      : <T>[];

  // --- Direcciones ---

  Future<List<BuyerAddress>> listAddresses(String token) async {
    final decoded = await sendRaw(() => httpClient.get(uri('/addresses'), headers: bearer(token)));
    return _list(decoded, BuyerAddress.fromJson);
  }

  Future<BuyerAddress> createAddress(String token, AddressDraft draft) async {
    final json = await sendJson(
      () => httpClient.post(
        uri('/addresses'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson(editing: false)),
      ),
    );
    return BuyerAddress.fromJson(json);
  }

  Future<BuyerAddress> updateAddress(String token, int id, AddressDraft draft) async {
    final json = await sendJson(
      () => httpClient.patch(
        uri('/addresses/$id'),
        headers: bearerJson(token),
        body: jsonEncode(draft.toJson(editing: true)),
      ),
    );
    return BuyerAddress.fromJson(json);
  }

  Future<BuyerAddress> setDefaultAddress(String token, int id) async {
    final json = await sendJson(() => httpClient.post(uri('/addresses/$id/default'), headers: bearer(token)));
    return BuyerAddress.fromJson(json);
  }

  Future<void> deleteAddress(String token, int id) async {
    await sendRaw(() => httpClient.delete(uri('/addresses/$id'), headers: bearer(token)), expectBody: false);
  }

  // --- Carritos ---

  Future<List<Cart>> listCarts(String token) async {
    final decoded = await sendRaw(() => httpClient.get(uri('/carts'), headers: bearer(token)));
    return _list(decoded, Cart.fromJson);
  }

  Future<Cart> getCart(String token, int cartId) async {
    final json = await sendJson(() => httpClient.get(uri('/carts/$cartId'), headers: bearer(token)));
    return Cart.fromJson(json);
  }

  /// Solo qué y cuánto: el precio lo pone el servidor.
  Future<Cart> addToCart(String token, {required int storeId, required int productId, required int quantity}) async {
    final json = await sendJson(
      () => httpClient.post(
        uri('/carts/items'),
        headers: bearerJson(token),
        body: jsonEncode({'storeId': storeId, 'productId': productId, 'quantity': quantity}),
      ),
    );
    return Cart.fromJson(json);
  }

  Future<Cart> updateCartItem(String token, int cartId, int itemId, int quantity) async {
    final json = await sendJson(
      () => httpClient.patch(
        uri('/carts/$cartId/items/$itemId'),
        headers: bearerJson(token),
        body: jsonEncode({'quantity': quantity}),
      ),
    );
    return Cart.fromJson(json);
  }

  Future<void> removeCartItem(String token, int cartId, int itemId) async {
    await sendRaw(
      () => httpClient.delete(uri('/carts/$cartId/items/$itemId'), headers: bearer(token)),
      expectBody: false,
    );
  }

  Future<void> deleteCart(String token, int cartId) async {
    await sendRaw(() => httpClient.delete(uri('/carts/$cartId'), headers: bearer(token)), expectBody: false);
  }

  // --- Pedidos ---

  /// Checkout. `idempotencyKey` hace seguro el reintento (mismo pedido).
  Future<OrderDetail> checkout(String token, CheckoutDraft draft, String idempotencyKey) async {
    final json = await sendJson(
      () => httpClient.post(
        uri('/orders'),
        headers: {...bearerJson(token), 'Idempotency-Key': idempotencyKey},
        body: jsonEncode(draft.toJson()),
      ),
    );
    return OrderDetail.fromJson(json);
  }

  Future<OrderPage> listMyOrders(String token, {OrderGroup? group, int limit = 50}) async {
    final g = group == null ? '' : '&group=${group.wire}';
    final json = await sendJson(() => httpClient.get(uri('/orders/mine?limit=$limit$g'), headers: bearer(token)));
    return OrderPage.fromJson(json);
  }

  Future<OrderPage> listReceivedOrders(String token, {OrderGroup? group, int limit = 50}) async {
    final g = group == null ? '' : '&group=${group.wire}';
    final json = await sendJson(() => httpClient.get(uri('/orders/received?limit=$limit$g'), headers: bearer(token)));
    return OrderPage.fromJson(json);
  }

  Future<OrderDetail> getOrder(String token, int id) async {
    final json = await sendJson(() => httpClient.get(uri('/orders/$id'), headers: bearer(token)));
    return OrderDetail.fromJson(json);
  }

  Future<OrderDetail> runAction(String token, int id, OrderAction action, {String? note, String? reference}) async {
    final body = <String, dynamic>{
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (reference != null && reference.trim().isNotEmpty) 'reference': reference.trim(),
    };
    final json = await sendJson(
      () => httpClient.post(
        uri('/orders/$id/actions/${action.wire}'),
        headers: bearerJson(token),
        body: jsonEncode(body),
      ),
    );
    return OrderDetail.fromJson(json);
  }
}

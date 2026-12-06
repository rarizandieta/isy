import '../../core/result.dart';
import '../../domain/failure.dart';
import '../../domain/models/shopping_models.dart';
import '../api_exception.dart';
import '../services/shopping_api.dart';
import 'auth_repository.dart';
import 'shopping_repository.dart';

/// Implementación del repositorio de Compras. Toma el access token del
/// [AuthRepository] y delega en [ShoppingApi].
class ShoppingRepositoryImpl implements ShoppingRepository {
  ShoppingRepositoryImpl(this._api, this._auth);

  final ShoppingApi _api;
  final AuthRepository _auth;

  @override
  Future<Result<List<BuyerAddress>>> listAddresses() => _guard((t) => _api.listAddresses(t));

  @override
  Future<Result<BuyerAddress>> createAddress(AddressDraft draft) => _guard((t) => _api.createAddress(t, draft));

  @override
  Future<Result<BuyerAddress>> updateAddress(int id, AddressDraft draft) =>
      _guard((t) => _api.updateAddress(t, id, draft));

  @override
  Future<Result<BuyerAddress>> setDefaultAddress(int id) => _guard((t) => _api.setDefaultAddress(t, id));

  @override
  Future<Result<void>> deleteAddress(int id) => _guard((t) => _api.deleteAddress(t, id));

  @override
  Future<Result<List<Cart>>> listCarts() => _guard((t) => _api.listCarts(t));

  @override
  Future<Result<Cart>> getCart(int cartId) => _guard((t) => _api.getCart(t, cartId));

  @override
  Future<Result<Cart>> addToCart({required int storeId, required int productId, required int quantity}) =>
      _guard((t) => _api.addToCart(t, storeId: storeId, productId: productId, quantity: quantity));

  @override
  Future<Result<Cart>> updateCartItem(int cartId, int itemId, int quantity) =>
      _guard((t) => _api.updateCartItem(t, cartId, itemId, quantity));

  @override
  Future<Result<void>> removeCartItem(int cartId, int itemId) =>
      _guard((t) => _api.removeCartItem(t, cartId, itemId));

  @override
  Future<Result<void>> deleteCart(int cartId) => _guard((t) => _api.deleteCart(t, cartId));

  @override
  Future<Result<OrderDetail>> checkout(CheckoutDraft draft, String idempotencyKey) =>
      _guard((t) => _api.checkout(t, draft, idempotencyKey));

  @override
  Future<Result<OrderPage>> listMyOrders({OrderGroup? group}) => _guard((t) => _api.listMyOrders(t, group: group));

  @override
  Future<Result<OrderPage>> listReceivedOrders({OrderGroup? group}) =>
      _guard((t) => _api.listReceivedOrders(t, group: group));

  @override
  Future<Result<OrderDetail>> getOrder(int id) => _guard((t) => _api.getOrder(t, id));

  @override
  Future<Result<OrderDetail>> runAction(int id, OrderAction action, {String? note, String? reference}) =>
      _guard((t) => _api.runAction(t, id, action, note: note, reference: reference));

  Future<Result<T>> _guard<T>(Future<T> Function(String token) action) async {
    final token = _auth.accessToken;
    if (token == null) {
      return Err<T>(const Failure(FailureKind.unknown, 'Tu sesión expiró. Inicia sesión de nuevo.'));
    }
    try {
      return Ok<T>(await action(token));
    } catch (e) {
      return Err<T>(_failureOf(e));
    }
  }

  /// Los 400/403/404/409/503 de Compras traen un mensaje en español del backend
  /// (p. ej. "El total cambió…", "El producto está agotado."): se muestra tal cual.
  Failure _failureOf(Object e) {
    if (e is ApiException) {
      if (e.statusCode == 401) {
        return const Failure(FailureKind.unknown, 'Tu sesión expiró. Inicia sesión de nuevo.');
      }
      return Failure(FailureKind.unknown, e.message);
    }
    if (e is NetworkException) return Failure(FailureKind.network, e.message);
    return const Failure(FailureKind.unknown);
  }
}

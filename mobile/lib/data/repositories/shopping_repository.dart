import '../../core/result.dart';
import '../../domain/models/shopping_models.dart';

/// Contrato del repositorio de Compras (direcciones, carritos y pedidos).
abstract class ShoppingRepository {
  Future<Result<List<BuyerAddress>>> listAddresses();
  Future<Result<BuyerAddress>> createAddress(AddressDraft draft);
  Future<Result<BuyerAddress>> updateAddress(int id, AddressDraft draft);
  Future<Result<BuyerAddress>> setDefaultAddress(int id);
  Future<Result<void>> deleteAddress(int id);

  Future<Result<List<Cart>>> listCarts();
  Future<Result<Cart>> getCart(int cartId);
  Future<Result<Cart>> addToCart({required int storeId, required int productId, required int quantity});
  Future<Result<Cart>> updateCartItem(int cartId, int itemId, int quantity);
  Future<Result<void>> removeCartItem(int cartId, int itemId);
  Future<Result<void>> deleteCart(int cartId);

  Future<Result<OrderDetail>> checkout(CheckoutDraft draft, String idempotencyKey);
  Future<Result<OrderPage>> listMyOrders({OrderGroup? group});
  Future<Result<OrderPage>> listReceivedOrders({OrderGroup? group});
  Future<Result<OrderDetail>> getOrder(int id);
  Future<Result<OrderDetail>> runAction(int id, OrderAction action, {String? note, String? reference});
}

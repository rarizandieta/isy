import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../domain/models/profile.dart';
import '../../domain/models/shopping_models.dart';

/// Estado de compras del comprador compartido por la app: carritos activos (uno
/// por tienda) y el número de pedidos activos. Alimenta los contadores de la
/// barra inferior y lo usan el detalle de producto, el carrito y el checkout.
///
/// Solo carga datos cuando el perfil activo es COMPRADOR (el backend exige ese
/// perfil); al cambiar de perfil o cerrar sesión se limpia o se recarga solo.
class ShoppingState extends ChangeNotifier {
  ShoppingState(this._repo, this._auth) {
    _auth.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final ShoppingRepository _repo;
  final AuthRepository _auth;

  int? _loadedForProfile;

  List<Cart> _carts = const [];
  List<Cart> get carts => _carts;

  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  int _activeOrders = 0;
  int get activeOrdersCount => _activeOrders;

  int get activeCartsCount => _carts.length;
  int get totalItemsCount => _carts.fold(0, (n, c) => n + c.itemsCount);

  bool get isBuyerActive => _auth.activeProfile?.type == ProfileType.buyer;

  Cart? cartById(int id) {
    for (final c in _carts) {
      if (c.id == id) return c;
    }
    return null;
  }

  Cart? cartForStore(int storeId) {
    for (final c in _carts) {
      if (c.storeId == storeId) return c;
    }
    return null;
  }

  void _onAuthChanged() {
    final profile = _auth.activeProfile;
    if (profile == null || profile.type != ProfileType.buyer) {
      if (_loadedForProfile != null || _carts.isNotEmpty) {
        _loadedForProfile = null;
        _carts = const [];
        _activeOrders = 0;
        notifyListeners();
      }
      return;
    }
    if (_loadedForProfile != profile.id) {
      _loadedForProfile = profile.id;
      refresh();
    }
  }

  /// Recarga carritos y contador de pedidos activos.
  Future<void> refresh() async {
    if (!isBuyerActive) return;
    _loading = true;
    _error = null;
    notifyListeners();
    final results = await Future.wait([_repo.listCarts(), _repo.listMyOrders(group: OrderGroup.active)]);
    final carts = results[0] as Result<List<Cart>>;
    final orders = results[1] as Result<OrderPage>;
    switch (carts) {
      case Ok(:final value):
        _carts = value;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    if (orders case Ok(:final value)) _activeOrders = value.counts.active;
    _loading = false;
    notifyListeners();
  }

  /// Agrega al carrito de su tienda. Devuelve el carrito actualizado o un error.
  Future<({Cart? cart, String? error})> add({required int storeId, required int productId, int quantity = 1}) async {
    final result = await _repo.addToCart(storeId: storeId, productId: productId, quantity: quantity);
    switch (result) {
      case Ok(:final value):
        _replace(value);
        return (cart: value, error: null);
      case Err(:final failure):
        return (cart: null, error: messageFor(failure));
    }
  }

  /// Cambia la cantidad (si llega a 0, quita el producto). Devuelve un error o null.
  Future<String?> setQuantity(Cart cart, CartItem item, int quantity) async {
    if (quantity <= 0) return removeItem(cart, item);
    final result = await _repo.updateCartItem(cart.id, item.id, quantity);
    switch (result) {
      case Ok(:final value):
        _replace(value);
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }

  Future<String?> removeItem(Cart cart, CartItem item) async {
    final result = await _repo.removeCartItem(cart.id, item.id);
    switch (result) {
      case Ok():
        final items = cart.items.where((i) => i.id != item.id).toList();
        if (items.isEmpty) {
          _carts = _carts.where((c) => c.id != cart.id).toList();
          notifyListeners();
        } else {
          // El subtotal lo recalcula el servidor: se recarga ese carrito.
          final fresh = await _repo.getCart(cart.id);
          if (fresh case Ok(:final value)) _replace(value);
        }
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }

  Future<String?> clear(Cart cart) async {
    final result = await _repo.deleteCart(cart.id);
    switch (result) {
      case Ok():
        _carts = _carts.where((c) => c.id != cart.id).toList();
        notifyListeners();
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }

  /// Tras un checkout exitoso: el carrito ya no está activo.
  void onCheckedOut(int cartId) {
    _carts = _carts.where((c) => c.id != cartId).toList();
    _activeOrders += 1;
    notifyListeners();
  }

  void setActiveOrders(int n) {
    if (n == _activeOrders) return;
    _activeOrders = n;
    notifyListeners();
  }

  void _replace(Cart cart) {
    final i = _carts.indexWhere((c) => c.id == cart.id);
    _carts = i >= 0 ? ([..._carts]..[i] = cart) : [cart, ..._carts];
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../domain/models/auth_user.dart';
import '../../domain/models/mini_store.dart';
import '../../domain/models/profile.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel de la pantalla Cuenta. Expone la sesión (usuario + perfiles +
/// perfil activo) desde [AuthRepository] y, cuando el perfil activo es vendedor,
/// resuelve si ya tiene Mini Tienda (para decidir "Crear" vs "Configurar").
class AccountViewModel extends ChangeNotifier {
  AccountViewModel(this._auth, this._store, this._services) {
    _auth.addListener(_onAuthChanged);
    _init();
  }

  final AuthRepository _auth;
  final StoreRepository _store;
  final ServiceRepository _services;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  bool _storeLoading = false;
  bool get storeLoading => _storeLoading;

  MiniStore? _myStore;
  MiniStore? get myStore => _myStore;

  bool _servicesLoading = false;
  bool get servicesLoading => _servicesLoading;

  List<ServicePage> _myPages = const [];
  List<ServicePage> get myPages => _myPages;

  /// Solicitudes nuevas sin atender en todas mis páginas (badge).
  int get newRequestCount =>
      _myPages.fold(0, (s, p) => s + p.stats.newRequestCount);

  // --- Passthrough de la sesión ---
  AuthUser? get user => _auth.currentUser;
  List<Profile> get profiles => _auth.profiles;
  Profile? get activeProfile => _auth.activeProfile;
  bool get isSellerActive => _auth.activeProfile?.type == ProfileType.seller;
  bool get isBuyerActive => _auth.activeProfile?.type == ProfileType.buyer;
  bool get isServiceActive =>
      _auth.activeProfile?.type == ProfileType.serviceProvider;

  Future<void> _init() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _auth.loadProfiles();
    if (result case Err(:final failure)) {
      _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
    await _refreshStore();
    await _refreshServices();
  }

  /// Recarga perfiles + estado de la tienda (al volver de otra pantalla).
  Future<void> refresh() async {
    await _auth.loadProfiles();
    await _refreshStore();
    await _refreshServices();
  }

  /// Cambia el perfil activo; devuelve un mensaje de error o null si tuvo éxito.
  Future<String?> switchProfile(int profileId) async {
    final result = await _auth.switchProfile(profileId);
    switch (result) {
      case Ok():
        await _refreshStore();
        await _refreshServices();
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }

  Future<void> logout() => _auth.logout();

  /// Consulta la Mini Tienda del perfil activo solo si es vendedor.
  Future<void> _refreshStore() async {
    final active = _auth.activeProfile;
    if (active == null || active.type != ProfileType.seller) {
      _myStore = null;
      notifyListeners();
      return;
    }
    _storeLoading = true;
    notifyListeners();
    final result = await _store.getMyStore();
    _storeLoading = false;
    switch (result) {
      case Ok(:final value):
        _myStore = value;
      case Err():
        _myStore = null;
    }
    notifyListeners();
  }

  /// Carga las páginas de servicios del perfil activo si es proveedor.
  Future<void> _refreshServices() async {
    if (!isServiceActive) {
      _myPages = const [];
      notifyListeners();
      return;
    }
    _servicesLoading = true;
    notifyListeners();
    final result = await _services.listMyPages();
    _servicesLoading = false;
    _myPages = switch (result) {
      Ok(:final value) => value,
      Err() => const [],
    };
    notifyListeners();
  }

  void _onAuthChanged() => notifyListeners();

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/feed_item.dart';

/// ViewModel del feed de Inicio. Carga la primera página al crearse y soporta
/// "pull to refresh", búsqueda en el servidor y paginación incremental (scroll
/// infinito) por offset.
class FeedViewModel extends ChangeNotifier {
  FeedViewModel(this._store) {
    load();
  }

  final StoreRepository _store;
  static const int _pageSize = 20;
  static const Duration _searchDelay = Duration(milliseconds: 350);

  final List<FeedItem> _items = [];
  List<FeedItem> get items => List.unmodifiable(_items);

  bool _loading = false;
  bool get loading => _loading;

  bool _loadingMore = false;
  bool get loadingMore => _loadingMore;

  String? _error;
  String? get error => _error;

  int _total = 0;
  int get total => _total;

  List<FeedStoreMatch> _stores = const [];

  /// Tiendas que coinciden con [query] (vacía si no se está buscando).
  List<FeedStoreMatch> get stores => _stores;

  /// Texto pedido y texto al que corresponden los [items] mostrados: difieren
  /// mientras llega la respuesta.
  String _requestedQuery = '';
  String _query = '';
  String get query => _query;

  Timer? _searchTimer;

  /// Identifica la última carga, para descartar respuestas de búsquedas anteriores.
  int _loadId = 0;
  bool _disposed = false;

  /// ¿Quedan más productos por cargar?
  bool get hasMore => _items.length < _total;

  /// Lista cargada, sin error y vacía (para pintar el estado vacío).
  bool get isEmpty => !_loading && _error == null && _items.isEmpty;

  /// Busca en el servidor tras una pausa breve, para no pedir en cada tecla.
  void search(String text) {
    final query = text.trim();
    if (query == _requestedQuery) return;
    _requestedQuery = query;
    _searchTimer?.cancel();
    _searchTimer = Timer(query.isEmpty ? Duration.zero : _searchDelay, load);
  }

  /// Primera carga / recarga completa (reemplaza la lista).
  Future<void> load() async {
    _searchTimer?.cancel();
    final id = ++_loadId;
    final query = _requestedQuery;
    _loading = true;
    _loadingMore = false;
    _error = null;
    notifyListeners();

    final result = await _store.listFeed(limit: _pageSize, offset: 0, query: query);
    if (_disposed || id != _loadId) return;
    switch (result) {
      case Ok(:final value):
        _items
          ..clear()
          ..addAll(value.items);
        _stores = value.stores;
        _total = value.total;
        _query = query;
      case Err(:final failure):
        _error = messageFor(failure);
        // Los resultados de otra búsqueda no deben pasar por los de esta.
        if (query != _query) {
          _items.clear();
          _stores = const [];
          _total = 0;
          _query = query;
        }
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() => load();

  /// Carga la siguiente página y la añade al final. Silenciosa ante error (el
  /// usuario puede reintentar volviendo a desplazarse).
  Future<void> loadMore() async {
    if (_loadingMore || _loading || !hasMore) return;
    final id = _loadId;
    _loadingMore = true;
    notifyListeners();

    final result = await _store.listFeed(limit: _pageSize, offset: _items.length, query: _query);
    if (_disposed || id != _loadId) return;
    switch (result) {
      case Ok(:final value):
        _items.addAll(value.items);
        _total = value.total;
      case Err():
        break;
    }
    _loadingMore = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    super.dispose();
  }
}

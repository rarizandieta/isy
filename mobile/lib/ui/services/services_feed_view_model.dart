import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel del feed público de servicios, con paginación por `offset` y
/// carga de la siguiente página al llegar al final (usa `total` del backend,
/// igual que el feed de productos).
class ServicesFeedViewModel extends ChangeNotifier {
  ServicesFeedViewModel(this._repo) {
    refresh();
  }

  static const int _pageSize = 20;

  final ServiceRepository _repo;

  final List<ServiceFeedItem> _items = [];
  List<ServiceFeedItem> get items => List.unmodifiable(_items);

  bool _loading = true;
  bool get loading => _loading;

  bool _loadingMore = false;
  bool get loadingMore => _loadingMore;

  int _total = 0;
  bool get hasMore => _items.length < _total;

  String? _error;
  String? get error => _error;

  bool get isEmpty => !_loading && _error == null && _items.isEmpty;

  Future<void> refresh() async {
    _loading = _items.isEmpty;
    _error = null;
    notifyListeners();
    switch (await _repo.listFeed(limit: _pageSize, offset: 0)) {
      case Ok(:final value):
        _items
          ..clear()
          ..addAll(value.items);
        _total = value.total;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !hasMore) return;
    _loadingMore = true;
    notifyListeners();
    switch (await _repo.listFeed(limit: _pageSize, offset: _items.length)) {
      case Ok(:final value):
        _items.addAll(value.items);
        _total = value.total;
      case Err():
        break;
    }
    _loadingMore = false;
    notifyListeners();
  }
}

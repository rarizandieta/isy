import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel del feed público de servicios (pestaña Explorar), con paginación
/// por `offset` y carga de la siguiente página al llegar al final.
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

  bool _hasMore = true;

  String? _error;
  String? get error => _error;

  Future<void> refresh() async {
    _loading = _items.isEmpty;
    _error = null;
    notifyListeners();
    switch (await _repo.listFeed(limit: _pageSize, offset: 0)) {
      case Ok(:final value):
        _items
          ..clear()
          ..addAll(value);
        _hasMore = value.length >= _pageSize;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();
    switch (await _repo.listFeed(limit: _pageSize, offset: _items.length)) {
      case Ok(:final value):
        _items.addAll(value);
        _hasMore = value.length >= _pageSize;
      case Err():
        _hasMore = false;
    }
    _loadingMore = false;
    notifyListeners();
  }
}

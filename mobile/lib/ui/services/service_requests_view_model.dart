import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel de las bandejas de solicitudes: "Recibidas" (proveedor) o "Mis
/// solicitudes" (cliente), agrupadas en Nuevas / Activas / Cerradas.
class ServiceRequestsViewModel extends ChangeNotifier {
  ServiceRequestsViewModel(this._repo, {required this.received, this.pageId}) {
    load(RequestGroup.newer);
  }

  final ServiceRepository _repo;
  final bool received;
  final int? pageId;

  RequestGroup _group = RequestGroup.newer;
  RequestGroup get group => _group;

  RequestCounts _counts = const RequestCounts();
  RequestCounts get counts => _counts;

  final Map<RequestGroup, List<ServiceRequestItem>> _items = {};
  List<ServiceRequestItem> itemsOf(RequestGroup g) => _items[g] ?? const [];

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  Future<void> select(RequestGroup g) {
    _group = g;
    notifyListeners();
    return load(g);
  }

  Future<void> reload() => load(_group);

  Future<void> load(RequestGroup g) async {
    _loading = !_items.containsKey(g);
    _error = null;
    notifyListeners();
    final result = received
        ? await _repo.listReceivedRequests(group: g, pageId: pageId)
        : await _repo.listMyRequests(group: g);
    switch (result) {
      case Ok(:final value):
        _items[g] = value.items;
        _counts = value.counts;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
  }
}

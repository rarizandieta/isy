import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel de la página de servicios (vista de visitante o de dueño).
class ServicePageViewModel extends ChangeNotifier {
  ServicePageViewModel(this._repo, this.pageId) {
    load();
  }

  final ServiceRepository _repo;
  final int pageId;

  ServicePage? _page;
  ServicePage? get page => _page;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = _page == null;
    _error = null;
    notifyListeners();
    switch (await _repo.getPage(pageId)) {
      case Ok(:final value):
        _page = value;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
  }

  /// Publica/oculta un servicio. Devuelve un mensaje de error o null.
  Future<String?> setPublished(ServiceOffering o, bool published) async {
    switch (await _repo.setOfferingStatus(pageId, o.id, published: published)) {
      case Ok():
        await load();
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }

  Future<String?> deleteOffering(ServiceOffering o) async {
    switch (await _repo.deleteOffering(pageId, o.id)) {
      case Ok():
        await load();
        return null;
      case Err(:final failure):
        return messageFor(failure);
    }
  }
}

import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel del detalle de una solicitud (cliente o proveedor).
class ServiceRequestDetailViewModel extends ChangeNotifier {
  ServiceRequestDetailViewModel(this._repo, this.requestId) {
    load();
  }

  final ServiceRepository _repo;
  final int requestId;

  ServiceRequestDetail? _detail;
  ServiceRequestDetail? get detail => _detail;

  bool _loading = true;
  bool get loading => _loading;

  bool _acting = false;
  bool get acting => _acting;

  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = _detail == null;
    _error = null;
    notifyListeners();
    switch (await _repo.getRequest(requestId)) {
      case Ok(:final value):
        _detail = value;
      case Err(:final failure):
        _error = messageFor(failure);
    }
    _loading = false;
    notifyListeners();
  }

  /// Ejecuta una acción del ciclo de vida. Devuelve un error o null.
  Future<String?> act(RequestAction action, {double? amount, String? note}) async {
    _acting = true;
    notifyListeners();
    final result = await _repo.runAction(requestId, action, amount: amount, note: note);
    _acting = false;
    String? error;
    switch (result) {
      case Ok(:final value):
        _detail = value;
      case Err(:final failure):
        error = messageFor(failure);
    }
    notifyListeners();
    return error;
  }

  Future<({Uint8List? bytes, String? error})> download(FileInfo file) async {
    return switch (await _repo.downloadFile(requestId, file.id)) {
      Ok(:final value) => (bytes: value, error: null),
      Err(:final failure) => (bytes: null, error: messageFor(failure)),
    };
  }
}

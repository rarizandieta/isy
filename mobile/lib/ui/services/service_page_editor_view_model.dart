import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// ViewModel del editor de página de servicios (crear / editar).
class ServicePageEditorViewModel extends ChangeNotifier {
  ServicePageEditorViewModel(this._repo, {this.existing, String? suggestedName})
      : draft = existing != null
            ? PageDraft.fromPage(existing)
            : PageDraft(name: suggestedName ?? '') {
    _loadCatalog();
  }

  final ServiceRepository _repo;
  final ServicePage? existing;
  final PageDraft draft;

  bool get isEditing => existing != null;

  TemplateCatalog? _catalog;
  TemplateCatalog? get catalog => _catalog;

  bool _saving = false;
  bool get saving => _saving;

  Future<void> _loadCatalog() async {
    if (await _repo.getTemplates() case Ok(:final value)) {
      _catalog = value;
      notifyListeners();
    }
  }

  void touch() => notifyListeners();

  void toggleMode(ServiceMode m) {
    if (draft.modes.contains(m)) {
      if (draft.modes.length > 1) draft.modes.remove(m);
    } else {
      draft.modes.add(m);
    }
    notifyListeners();
  }

  void togglePayment(PaymentMethod p) {
    if (draft.paymentMethods.contains(p)) {
      if (draft.paymentMethods.length > 1) draft.paymentMethods.remove(p);
    } else {
      draft.paymentMethods.add(p);
    }
    notifyListeners();
  }

  String? validate() {
    if (draft.name.trim().isEmpty) return 'Escribe el nombre de tu página.';
    if (draft.modes.isEmpty) return 'Elige al menos una modalidad de atención.';
    if (draft.paymentMethods.isEmpty) return 'Elige al menos un método de pago.';
    return null;
  }

  /// Guarda. Devuelve la página o un mensaje de error.
  Future<({ServicePage? page, String? error})> save() async {
    final invalid = validate();
    if (invalid != null) return (page: null, error: invalid);
    _saving = true;
    notifyListeners();
    final result = isEditing
        ? await _repo.updatePage(existing!.id, draft)
        : await _repo.createPage(draft);
    _saving = false;
    notifyListeners();
    return switch (result) {
      Ok(:final value) => (page: value, error: null),
      Err(:final failure) => (page: null, error: messageFor(failure)),
    };
  }

  Future<String?> delete() async {
    if (existing == null) return null;
    return switch (await _repo.deletePage(existing!.id)) {
      Ok() => null,
      Err(:final failure) => messageFor(failure),
    };
  }
}

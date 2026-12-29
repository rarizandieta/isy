import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../domain/models/coverage_zone.dart';
import '../../domain/models/service_models.dart';

/// ViewModel del editor de página de servicios (crear / editar).
class ServicePageEditorViewModel extends ChangeNotifier {
  ServicePageEditorViewModel(this._repo, this._coverage, {this.existing, String? suggestedName})
      : draft = existing != null
            ? PageDraft.fromPage(existing)
            : PageDraft(name: suggestedName ?? '') {
    _loadCatalog();
    _loadCoverage();
  }

  final ServiceRepository _repo;

  /// El catálogo de condados y sectores lo posee ministores (se lee desde su repositorio).
  final StoreRepository _coverage;
  final ServicePage? existing;
  final PageDraft draft;

  bool get isEditing => existing != null;

  TemplateCatalog? _catalog;
  TemplateCatalog? get catalog => _catalog;

  List<CoverageZone> _coverageZones = const [];
  List<CoverageZone> get coverageZones => _coverageZones;

  bool _saving = false;
  bool get saving => _saving;

  Future<void> _loadCatalog() async {
    if (await _repo.getTemplates() case Ok(:final value)) {
      _catalog = value;
      notifyListeners();
    }
  }

  /// Catálogo de cobertura. Best-effort: si falla, el selector muestra su aviso.
  Future<void> _loadCoverage() async {
    if (await _coverage.listCoverageZones() case Ok(:final value)) {
      _coverageZones = value;
      notifyListeners();
    }
  }

  /// Condado completo: sus sectores sueltos ya quedan incluidos.
  void toggleCoverageZone(CoverageZone z) {
    if (!draft.coverageZoneIds.remove(z.id)) {
      draft.coverageZoneIds.add(z.id);
      draft.coverageSectorIds.removeAll(z.sectors.map((s) => s.id));
    }
    notifyListeners();
  }

  void toggleCoverageSector(CoverageZone z, CoverageSector s) {
    if (!draft.coverageSectorIds.remove(s.id)) {
      draft.coverageSectorIds.add(s.id);
      // Si ya marcó todos los sectores, equivale a cubrir el condado completo.
      if (z.sectors.every((x) => draft.coverageSectorIds.contains(x.id))) {
        draft.coverageSectorIds.removeAll(z.sectors.map((x) => x.id));
        draft.coverageZoneIds.add(z.id);
      }
    }
    notifyListeners();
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

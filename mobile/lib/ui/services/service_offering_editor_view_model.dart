import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

const List<String> kDefaultUnits = ['servicio', 'hora', 'visita', 'sesión', 'persona', 'página', 'm²', 'lavado'];

/// ViewModel del editor de un servicio (datos + constructor de formulario).
class ServiceOfferingEditorViewModel extends ChangeNotifier {
  ServiceOfferingEditorViewModel(this._repo, this.pageId, {this.existing})
      : draft = existing != null ? OfferingDraft.fromOffering(existing) : OfferingDraft() {
    _loadUnits();
  }

  final ServiceRepository _repo;
  final int pageId;
  final ServiceOffering? existing;
  final OfferingDraft draft;

  bool get isEditing => existing != null;

  List<String> _units = kDefaultUnits;
  List<String> get units => _units;

  bool _saving = false;
  bool get saving => _saving;

  Future<void> _loadUnits() async {
    if (await _repo.getTemplates() case Ok(:final value) when value.units.isNotEmpty) {
      _units = value.units;
      notifyListeners();
    }
  }

  void touch() => notifyListeners();

  void setFlow(ServiceFlow f) {
    draft.flow = f;
    notifyListeners();
  }

  void setPricing(PricingModel p) {
    draft.pricing = p;
    if (!p.needsPrice) draft.price = null;
    notifyListeners();
  }

  // --- Constructor de formulario ---

  void addField(RequestField f) {
    draft.fields.add(f);
    _normalizeQuantity(f);
    notifyListeners();
  }

  void replaceField(int index, RequestField f) {
    draft.fields[index] = f;
    _normalizeQuantity(f);
    notifyListeners();
  }

  void removeField(int index) {
    draft.fields.removeAt(index);
    notifyListeners();
  }

  void moveField(int oldIndex, int newIndex) {
    final f = draft.fields.removeAt(oldIndex);
    draft.fields.insert(newIndex, f);
    notifyListeners();
  }

  /// Solo un campo numérico puede ser la "cantidad" del estimado.
  void _normalizeQuantity(RequestField changed) {
    if (!changed.isQuantity) return;
    for (final f in draft.fields) {
      if (!identical(f, changed)) f.isQuantity = false;
    }
  }

  String? validate() {
    if (draft.name.trim().isEmpty) return 'Escribe el nombre del servicio.';
    if (draft.pricing.needsPrice && (draft.price == null || draft.price! <= 0)) {
      return 'Indica un precio mayor a 0 o cambia el tipo de precio.';
    }
    for (final f in draft.fields) {
      if (f.label.trim().isEmpty) return 'Todos los campos del formulario necesitan una etiqueta.';
      if (f.type.hasOptions) {
        final valid = f.options.where((o) => o.label.trim().isNotEmpty).length;
        if (valid < 2) return 'El campo "${f.label}" necesita al menos 2 opciones.';
      }
    }
    return null;
  }

  /// Guarda. Devuelve el servicio o un mensaje de error.
  Future<({ServiceOffering? offering, String? error})> save() async {
    final invalid = validate();
    if (invalid != null) return (offering: null, error: invalid);
    for (final f in draft.fields) {
      f.options = f.options.where((o) => o.label.trim().isNotEmpty).toList();
    }
    _saving = true;
    notifyListeners();
    final result = isEditing
        ? await _repo.updateOffering(pageId, existing!.id, draft)
        : await _repo.createOffering(pageId, draft);
    _saving = false;
    notifyListeners();
    return switch (result) {
      Ok(:final value) => (offering: value, error: null),
      Err(:final failure) => (offering: null, error: messageFor(failure)),
    };
  }

  /// Servicio "virtual" para la vista previa del formulario del cliente.
  ServiceOffering previewOffering() => ServiceOffering(
        id: existing?.id ?? 0,
        pageId: pageId,
        name: draft.name.trim().isEmpty ? 'Vista previa' : draft.name.trim(),
        description: draft.description,
        flow: draft.flow,
        pricing: draft.pricing,
        price: draft.price,
        unit: draft.unit,
        durationMinutes: draft.durationMinutes,
        isFeatured: draft.isFeatured,
        isPublished: draft.publish,
        fields: draft.fields.map((f) => f.copy()).toList(),
      );
}

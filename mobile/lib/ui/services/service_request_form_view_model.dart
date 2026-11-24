import 'package:flutter/foundation.dart';

import '../../core/errors/error_mapper.dart';
import '../../core/result.dart';
import '../../data/repositories/service_repository.dart';
import '../../domain/models/service_models.dart';

/// Límites de adjuntos (los mismos que valida el backend).
const int kMaxFileBytes = 10 * 1024 * 1024;
const int kMaxFiles = 8;
const int kMaxTotalBytes = 25 * 1024 * 1024;

/// ViewModel del formulario de solicitud. Las respuestas se indexan por la
/// posición del campo (así también funciona la vista previa, sin ids).
class ServiceRequestFormViewModel extends ChangeNotifier {
  ServiceRequestFormViewModel(this._repo, this.page, this.offering) {
    mode = page.modes.isNotEmpty ? page.modes.first : null;
  }

  final ServiceRepository _repo;
  final ServicePage page;
  final ServiceOffering offering;

  ServiceMode? mode;
  DateTime? date;
  ({int hour, int minute})? time;
  String clientName = '';
  String note = '';

  final Map<int, String> text = {};
  final Map<int, Set<String>> multi = {};
  final Map<int, bool> toggles = {};
  final Map<int, List<PickedAttachment>> files = {};

  bool _sending = false;
  bool get sending => _sending;

  bool get isBooking => offering.flow == ServiceFlow.booking;

  void touch() => notifyListeners();

  void setMode(ServiceMode m) {
    mode = m;
    notifyListeners();
  }

  void setDate(DateTime d) {
    date = d;
    notifyListeners();
  }

  void setTime(int hour, int minute) {
    time = (hour: hour, minute: minute);
    notifyListeners();
  }

  void setText(int i, String v) {
    text[i] = v;
    notifyListeners();
  }

  void toggleMulti(int i, String label) {
    final set = multi.putIfAbsent(i, () => <String>{});
    set.contains(label) ? set.remove(label) : set.add(label);
    notifyListeners();
  }

  void setToggle(int i, bool v) {
    toggles[i] = v;
    notifyListeners();
  }

  // --- Adjuntos ---

  int get _fileCount => files.values.fold(0, (s, l) => s + l.length);
  int get _totalBytes => files.values.fold(0, (s, l) => s + l.fold(0, (a, f) => a + f.bytes.length));

  /// Agrega archivos al campo [i]. Devuelve un mensaje si algo se rechazó.
  String? addFiles(int i, List<PickedAttachment> picked) {
    String? error;
    final list = files.putIfAbsent(i, () => []);
    for (final f in picked) {
      if (f.bytes.isEmpty) {
        error = '"${f.fileName}" está vacío.';
      } else if (f.bytes.length > kMaxFileBytes) {
        error = '"${f.fileName}" supera los 10 MB.';
      } else if (_fileCount >= kMaxFiles) {
        error = 'Máximo $kMaxFiles archivos por solicitud.';
      } else if (_totalBytes + f.bytes.length > kMaxTotalBytes) {
        error = 'La solicitud no puede pasar de 25 MB en total.';
      } else {
        list.add(f);
      }
    }
    notifyListeners();
    return error;
  }

  void removeFile(int i, int index) {
    files[i]?.removeAt(index);
    notifyListeners();
  }

  // --- Estimado informativo (el definitivo lo calcula el servidor) ---

  /// `(precio + extras) × cantidad`; null si el precio no es numérico.
  double? get estimate {
    final base = offering.price;
    if (!offering.pricing.needsPrice || base == null) return null;
    var extras = 0.0;
    var quantity = 1;
    for (var i = 0; i < offering.fields.length; i++) {
      final f = offering.fields[i];
      if (f.type == FieldType.choice) {
        final v = text[i];
        for (final o in f.options) {
          if (o.label == v) extras += o.extra;
        }
      } else if (f.type == FieldType.multiChoice) {
        for (final o in f.options) {
          if (multi[i]?.contains(o.label) ?? false) extras += o.extra;
        }
      } else if (f.type == FieldType.number && f.isQuantity) {
        final n = int.tryParse(text[i]?.trim() ?? '');
        if (n != null && n >= 1) quantity = n;
      }
    }
    return (base + extras) * quantity;
  }

  /// Primer problema del formulario, o null si está listo para enviar.
  String? validate() {
    if (isBooking && (date == null || time == null)) return 'Elige la fecha y la hora de tu cita.';
    for (var i = 0; i < offering.fields.length; i++) {
      final f = offering.fields[i];
      if (f.type.isFile) {
        if (f.isRequired && (files[i] ?? const []).isEmpty) return 'Adjunta un archivo en "${f.label}".';
        continue;
      }
      if (!f.isRequired) continue;
      final blank = switch (f.type) {
        FieldType.multiChoice => (multi[i] ?? const {}).isEmpty,
        FieldType.toggle => false,
        _ => (text[i] ?? '').trim().isEmpty,
      };
      if (blank) return 'Completa "${f.label}".';
    }
    return null;
  }

  static String _dateWire(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _timeWire(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  /// Envía la solicitud. Devuelve el detalle creado o un mensaje de error.
  Future<({ServiceRequestDetail? request, String? error})> submit() async {
    final invalid = validate();
    if (invalid != null) return (request: null, error: invalid);

    final answers = <AnswerInput>[];
    for (var i = 0; i < offering.fields.length; i++) {
      final f = offering.fields[i];
      final id = f.id;
      if (id == null) continue;
      switch (f.type) {
        case FieldType.multiChoice:
          final v = multi[i];
          if (v != null && v.isNotEmpty) answers.add(AnswerInput(fieldId: id, values: v.toList()));
        case FieldType.toggle:
          answers.add(AnswerInput(fieldId: id, value: (toggles[i] ?? false) ? 'true' : 'false'));
        case FieldType.file || FieldType.photo:
          final l = files[i] ?? const [];
          if (l.isNotEmpty) answers.add(AnswerInput(fieldId: id, files: l));
        default:
          final v = (text[i] ?? '').trim();
          if (v.isNotEmpty) answers.add(AnswerInput(fieldId: id, value: v));
      }
    }

    DateTime? scheduled;
    if (isBooking && date != null && time != null) {
      scheduled = DateTime(date!.year, date!.month, date!.day, time!.hour, time!.minute);
    }

    _sending = true;
    notifyListeners();
    final result = await _repo.createRequest(RequestDraft(
      offeringId: offering.id,
      mode: mode,
      scheduledAt: scheduled,
      note: note,
      clientName: clientName,
      answers: answers,
    ));
    _sending = false;
    notifyListeners();
    return switch (result) {
      Ok(:final value) => (request: value, error: null),
      Err(:final failure) => (request: null, error: messageFor(failure)),
    };
  }

  /// Valores formateados para campos fecha/hora (se guardan como texto).
  String dateWire(DateTime d) => _dateWire(d);
  String timeWire(int h, int m) => _timeWire(h, m);
}

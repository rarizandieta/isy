import 'package:flutter/material.dart';

import '../core/formatting.dart';
import 'mini_store.dart';
import 'store_product.dart';

/// Cómo se contrata un servicio.
enum ServiceFlow { booking, quote, order }

extension ServiceFlowX on ServiceFlow {
  String get label => switch (this) {
        ServiceFlow.booking => 'Con cita',
        ServiceFlow.quote => 'Con cotización',
        ServiceFlow.order => 'Pedido directo',
      };

  String get hint => switch (this) {
        ServiceFlow.booking => 'El cliente elige fecha y hora',
        ServiceFlow.quote =>
          'El cliente describe lo que necesita y tú le envías un precio',
        ServiceFlow.order => 'El cliente envía su pedido y tú lo confirmas',
      };

  String get cta => switch (this) {
        ServiceFlow.booking => 'Agendar cita',
        ServiceFlow.quote => 'Pedir cotización',
        ServiceFlow.order => 'Hacer pedido',
      };

  IconData get icon => switch (this) {
        ServiceFlow.booking => Icons.event_available_outlined,
        ServiceFlow.quote => Icons.request_quote_outlined,
        ServiceFlow.order => Icons.receipt_long_outlined,
      };
}

/// Dónde se presta el servicio.
enum ServiceMode { inPerson, atClient, online }

extension ServiceModeX on ServiceMode {
  String get label => switch (this) {
        ServiceMode.inPerson => 'En mi local',
        ServiceMode.atClient => 'A domicilio',
        ServiceMode.online => 'En línea',
      };

  /// Etiqueta desde la perspectiva del cliente.
  String get clientLabel => switch (this) {
        ServiceMode.inPerson => 'Ir al local',
        ServiceMode.atClient => 'Que vayan a mi domicilio',
        ServiceMode.online => 'En línea',
      };

  IconData get icon => switch (this) {
        ServiceMode.inPerson => Icons.storefront_outlined,
        ServiceMode.atClient => Icons.home_repair_service_outlined,
        ServiceMode.online => Icons.videocam_outlined,
      };
}

/// Cómo se cobra un servicio.
enum PricingModel { fixed, from, perUnit, quote, free }

extension PricingModelX on PricingModel {
  String get label => switch (this) {
        PricingModel.fixed => 'Precio fijo',
        PricingModel.from => 'Desde',
        PricingModel.perUnit => 'Por unidad',
        PricingModel.quote => 'A cotizar',
        PricingModel.free => 'Gratis',
      };

  bool get needsPrice =>
      this == PricingModel.fixed ||
      this == PricingModel.from ||
      this == PricingModel.perUnit;
}

/// Tipos de campo del formulario de solicitud.
enum FieldType {
  text,
  longText,
  number,
  choice,
  multiChoice,
  toggle,
  date,
  time,
  address,
  file,
  photo,
}

extension FieldTypeX on FieldType {
  String get label => switch (this) {
        FieldType.text => 'Texto corto',
        FieldType.longText => 'Texto largo',
        FieldType.number => 'Número',
        FieldType.choice => 'Opción única',
        FieldType.multiChoice => 'Opción múltiple',
        FieldType.toggle => 'Sí / No',
        FieldType.date => 'Fecha',
        FieldType.time => 'Hora',
        FieldType.address => 'Dirección',
        FieldType.file => 'Archivos adjuntos',
        FieldType.photo => 'Fotos',
      };

  IconData get icon => switch (this) {
        FieldType.text => Icons.short_text,
        FieldType.longText => Icons.notes,
        FieldType.number => Icons.pin_outlined,
        FieldType.choice => Icons.radio_button_checked,
        FieldType.multiChoice => Icons.checklist,
        FieldType.toggle => Icons.toggle_on_outlined,
        FieldType.date => Icons.calendar_today_outlined,
        FieldType.time => Icons.schedule,
        FieldType.address => Icons.place_outlined,
        FieldType.file => Icons.attach_file,
        FieldType.photo => Icons.photo_camera_outlined,
      };

  bool get hasOptions =>
      this == FieldType.choice || this == FieldType.multiChoice;

  bool get isAttachment => this == FieldType.file || this == FieldType.photo;
}

/// Estados de una solicitud.
enum RequestStatus {
  pending,
  quoted,
  accepted,
  inProgress,
  ready,
  completed,
  rejected,
  cancelled,
}

extension RequestStatusX on RequestStatus {
  String get label => switch (this) {
        RequestStatus.pending => 'Nueva',
        RequestStatus.quoted => 'Cotizada',
        RequestStatus.accepted => 'Aceptada',
        RequestStatus.inProgress => 'En proceso',
        RequestStatus.ready => 'Lista',
        RequestStatus.completed => 'Completada',
        RequestStatus.rejected => 'Rechazada',
        RequestStatus.cancelled => 'Cancelada',
      };

  Color get color => switch (this) {
        RequestStatus.pending => const Color(0xFFEF6C00),
        RequestStatus.quoted => const Color(0xFF8E24AA),
        RequestStatus.accepted => const Color(0xFF1E88E5),
        RequestStatus.inProgress => const Color(0xFF00897B),
        RequestStatus.ready => const Color(0xFF43A047),
        RequestStatus.completed => const Color(0xFF2E7D32),
        RequestStatus.rejected => const Color(0xFFC62828),
        RequestStatus.cancelled => const Color(0xFF757575),
      };

  IconData get icon => switch (this) {
        RequestStatus.pending => Icons.fiber_new_outlined,
        RequestStatus.quoted => Icons.request_quote_outlined,
        RequestStatus.accepted => Icons.thumb_up_alt_outlined,
        RequestStatus.inProgress => Icons.build_circle_outlined,
        RequestStatus.ready => Icons.inventory_2_outlined,
        RequestStatus.completed => Icons.check_circle_outline,
        RequestStatus.rejected => Icons.block,
        RequestStatus.cancelled => Icons.cancel_outlined,
      };

  /// Cerrada = ya no admite más acciones.
  bool get isClosed =>
      this == RequestStatus.completed ||
      this == RequestStatus.rejected ||
      this == RequestStatus.cancelled;
}

/// Giros comunes (presets). Incluye "Otro" para libertad total.
const List<String> kServiceCategories = [
  'Belleza y cuidado personal',
  'Plomería y reparaciones',
  'Copias e impresiones',
  'Jardinería',
  'Lavado de autos',
  'Limpieza',
  'Clases y tutorías',
  'Salud y bienestar',
  'Transporte y mudanzas',
  'Eventos',
  'Otro',
];

/// Unidades de cobro comunes.
const List<String> kServiceUnits = [
  'servicio',
  'hora',
  'visita',
  'sesión',
  'persona',
  'página',
  'm²',
  'lavado',
  'kilómetro',
];

/// Opción de un campo de selección, con costo extra opcional.
class FieldOption {
  final String label;
  final double extra;

  const FieldOption(this.label, [this.extra = 0]);
}

/// Pregunta del formulario de solicitud definida por el proveedor.
class RequestField {
  final String id;
  final String label;
  final FieldType type;
  final bool required;
  final String hint;
  final List<FieldOption> options;

  /// Solo para campos numéricos: multiplica el estimado (ej. nº de copias).
  final bool isQuantity;

  const RequestField({
    required this.id,
    required this.label,
    required this.type,
    this.required = false,
    this.hint = '',
    this.options = const [],
    this.isQuantity = false,
  });

  RequestField copyWith({
    String? label,
    FieldType? type,
    bool? required,
    String? hint,
    List<FieldOption>? options,
    bool? isQuantity,
  }) {
    return RequestField(
      id: id,
      label: label ?? this.label,
      type: type ?? this.type,
      required: required ?? this.required,
      hint: hint ?? this.hint,
      options: options ?? this.options,
      isQuantity: isQuantity ?? this.isQuantity,
    );
  }

  double extraFor(String optionLabel) {
    for (final o in options) {
      if (o.label == optionLabel) return o.extra;
    }
    return 0;
  }
}

/// Página pública de un perfil de servicios.
class ServicePage {
  final String id;
  final String providerProfileId;
  final String name;
  final String tagline;
  final String description;
  final String category;
  final int coverSeed;
  final int accentColor;
  final bool isAvailable;
  final String schedule;
  final String zone;
  final Set<ServiceMode> modes;
  final Set<PaymentMethod> payments;

  const ServicePage({
    required this.id,
    required this.providerProfileId,
    required this.name,
    this.tagline = '',
    this.description = '',
    this.category = 'Otro',
    this.coverSeed = 1,
    this.accentColor = 0xFF1565C0,
    this.isAvailable = true,
    this.schedule = '',
    this.zone = '',
    this.modes = const {ServiceMode.inPerson},
    this.payments = const {PaymentMethod.cash},
  });

  Color get accent => Color(accentColor);

  ServicePage copyWith({
    String? name,
    String? tagline,
    String? description,
    String? category,
    int? accentColor,
    bool? isAvailable,
    String? schedule,
    String? zone,
    Set<ServiceMode>? modes,
    Set<PaymentMethod>? payments,
  }) {
    return ServicePage(
      id: id,
      providerProfileId: providerProfileId,
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      description: description ?? this.description,
      category: category ?? this.category,
      coverSeed: coverSeed,
      accentColor: accentColor ?? this.accentColor,
      isAvailable: isAvailable ?? this.isAvailable,
      schedule: schedule ?? this.schedule,
      zone: zone ?? this.zone,
      modes: modes ?? this.modes,
      payments: payments ?? this.payments,
    );
  }
}

/// Un servicio del catálogo de una página.
class ServiceOffering {
  final String id;
  final String pageId;
  final String name;
  final String description;
  final ServiceFlow flow;
  final PricingModel pricing;
  final double? price;
  final String unit;
  final int? durationMinutes;
  final List<RequestField> fields;
  final ProductStatus status;
  final bool isFeatured;
  final int imageSeed;

  const ServiceOffering({
    required this.id,
    required this.pageId,
    required this.name,
    this.description = '',
    this.flow = ServiceFlow.quote,
    this.pricing = PricingModel.quote,
    this.price,
    this.unit = 'servicio',
    this.durationMinutes,
    this.fields = const [],
    this.status = ProductStatus.draft,
    this.isFeatured = false,
    this.imageSeed = 1,
  });

  bool get isPublished => status == ProductStatus.published;

  /// Campo numérico marcado como cantidad (si existe).
  RequestField? get quantityField {
    for (final f in fields) {
      if (f.isQuantity && f.type == FieldType.number) return f;
    }
    return null;
  }

  /// Texto de precio para tarjetas y detalle.
  String get priceText {
    switch (pricing) {
      case PricingModel.fixed:
        return price == null ? 'Precio fijo' : priceLabel(price);
      case PricingModel.from:
        return price == null ? 'Desde…' : 'Desde ${priceLabel(price)}';
      case PricingModel.perUnit:
        return price == null ? 'Por $unit' : '${priceLabel(price)} / $unit';
      case PricingModel.quote:
        return 'A cotizar';
      case PricingModel.free:
        return 'Gratis';
    }
  }

  /// Estimado = (precio + extras por unidad) × cantidad. Nulo si no aplica.
  double? estimate({int quantity = 1, double extrasPerUnit = 0}) {
    switch (pricing) {
      case PricingModel.quote:
        return null;
      case PricingModel.free:
        return 0;
      case PricingModel.fixed:
      case PricingModel.from:
      case PricingModel.perUnit:
        if (price == null) return null;
        return (price! + extrasPerUnit) * quantity;
    }
  }

  String? get durationText {
    final d = durationMinutes;
    if (d == null) return null;
    if (d < 60) return '$d min';
    final h = d ~/ 60;
    final m = d % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  ServiceOffering copyWith({
    String? name,
    String? description,
    ServiceFlow? flow,
    PricingModel? pricing,
    double? price,
    String? unit,
    int? durationMinutes,
    List<RequestField>? fields,
    ProductStatus? status,
    bool? isFeatured,
  }) {
    return ServiceOffering(
      id: id,
      pageId: pageId,
      name: name ?? this.name,
      description: description ?? this.description,
      flow: flow ?? this.flow,
      pricing: pricing ?? this.pricing,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      fields: fields ?? this.fields,
      status: status ?? this.status,
      isFeatured: isFeatured ?? this.isFeatured,
      imageSeed: imageSeed,
    );
  }
}

/// Respuesta del cliente a un campo (snapshot: no depende de ediciones futuras).
class RequestAnswer {
  final String label;
  final FieldType type;
  final String value;
  final List<String> files;

  const RequestAnswer({
    required this.label,
    required this.type,
    this.value = '',
    this.files = const [],
  });
}

/// Evento en la línea de tiempo de una solicitud.
class StatusEvent {
  final RequestStatus status;
  final DateTime at;
  final String? note;

  const StatusEvent({required this.status, required this.at, this.note});
}

/// Solicitud de un cliente a un servicio.
class ServiceRequest {
  final String id;
  final String pageId;
  final String offeringId;
  final String pageName;
  final String offeringName;
  final String unit;
  final ServiceFlow flow;
  final String clientName;
  final bool clientIsMe;
  final List<RequestAnswer> answers;
  final ServiceMode? mode;
  final DateTime? scheduledAt;
  final String note;
  final double? estimate;
  final double? quote;
  final RequestStatus status;
  final List<StatusEvent> history;
  final DateTime createdAt;

  const ServiceRequest({
    required this.id,
    required this.pageId,
    required this.offeringId,
    required this.pageName,
    required this.offeringName,
    required this.unit,
    required this.flow,
    required this.clientName,
    required this.clientIsMe,
    required this.answers,
    required this.status,
    required this.history,
    required this.createdAt,
    this.mode,
    this.scheduledAt,
    this.note = '',
    this.estimate,
    this.quote,
  });

  /// Precio vigente: la cotización si existe, si no el estimado.
  double? get total => quote ?? estimate;

  int get fileCount => answers.fold(0, (n, a) => n + a.files.length);

  ServiceRequest copyWith({
    RequestStatus? status,
    double? quote,
    List<StatusEvent>? history,
  }) {
    return ServiceRequest(
      id: id,
      pageId: pageId,
      offeringId: offeringId,
      pageName: pageName,
      offeringName: offeringName,
      unit: unit,
      flow: flow,
      clientName: clientName,
      clientIsMe: clientIsMe,
      answers: answers,
      mode: mode,
      scheduledAt: scheduledAt,
      note: note,
      estimate: estimate,
      quote: quote ?? this.quote,
      status: status ?? this.status,
      history: history ?? this.history,
      createdAt: createdAt,
    );
  }
}

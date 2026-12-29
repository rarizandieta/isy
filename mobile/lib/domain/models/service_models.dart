/// Modelos del módulo de Servicios (microservicio `servicios`, vía gateway).
/// Los enums conservan el valor "wire" del backend para (de)serializar.
library;

import 'coverage_zone.dart';

double? _toDouble(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int? _toInt(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

T _enumByWire<T>(Iterable<T> values, String Function(T) wire, Object? raw, T fallback) {
  for (final v in values) {
    if (wire(v) == raw) return v;
  }
  return fallback;
}

// ---------------------------------------------------------------- enums

enum ServiceFlow {
  booking('booking', 'Cita'),
  quote('quote', 'Cotización'),
  order('order', 'Pedido');

  const ServiceFlow(this.wire, this.label);
  final String wire;
  final String label;
  static ServiceFlow parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, ServiceFlow.booking);
}

enum ServiceMode {
  inPerson('in_person', 'En el local'),
  atClient('at_client', 'A domicilio'),
  online('online', 'En línea');

  const ServiceMode(this.wire, this.label);
  final String wire;
  final String label;
  static ServiceMode parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, ServiceMode.inPerson);
}

enum PaymentMethod {
  cash('cash', 'Efectivo'),
  transfer('transfer', 'Transferencia'),
  card('card', 'Tarjeta');

  const PaymentMethod(this.wire, this.label);
  final String wire;
  final String label;
  static PaymentMethod parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, PaymentMethod.cash);
}

enum PricingModel {
  fixed('fixed', 'Precio fijo'),
  from('from', 'Desde'),
  perUnit('per_unit', 'Por unidad'),
  quote('quote', 'Cotizar'),
  free('free', 'Gratis');

  const PricingModel(this.wire, this.label);
  final String wire;
  final String label;

  /// ¿Requiere un precio numérico (> 0)?
  bool get needsPrice => this == fixed || this == from || this == perUnit;

  static PricingModel parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, PricingModel.fixed);
}

enum FieldType {
  text('text', 'Texto corto'),
  longText('long_text', 'Texto largo'),
  number('number', 'Número'),
  choice('choice', 'Elegir una'),
  multiChoice('multi_choice', 'Elegir varias'),
  toggle('toggle', 'Sí / No'),
  date('date', 'Fecha'),
  time('time', 'Hora'),
  address('address', 'Dirección'),
  file('file', 'Archivo'),
  photo('photo', 'Foto');

  const FieldType(this.wire, this.label);
  final String wire;
  final String label;

  bool get hasOptions => this == choice || this == multiChoice;
  bool get isFile => this == file || this == photo;

  static FieldType parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, FieldType.text);
}

enum RequestStatus {
  pending('pending', 'Pendiente'),
  quoted('quoted', 'Cotizada'),
  accepted('accepted', 'Aceptada'),
  inProgress('in_progress', 'En curso'),
  ready('ready', 'Lista'),
  completed('completed', 'Completada'),
  rejected('rejected', 'Rechazada'),
  cancelled('cancelled', 'Cancelada');

  const RequestStatus(this.wire, this.label);
  final String wire;
  final String label;
  static RequestStatus parse(Object? raw) =>
      _enumByWire(values, (e) => e.wire, raw, RequestStatus.pending);
}

/// Acciones del ciclo de vida de una solicitud (`POST .../actions/:action`).
enum RequestAction {
  quote('quote', 'Enviar cotización'),
  accept('accept', 'Aceptar'),
  reject('reject', 'Rechazar'),
  start('start', 'Iniciar'),
  ready('ready', 'Marcar lista'),
  complete('complete', 'Completar'),
  cancel('cancel', 'Cancelar');

  const RequestAction(this.wire, this.label);
  final String wire;
  final String label;
  static RequestAction? tryParse(Object? raw) {
    for (final v in values) {
      if (v.wire == raw) return v;
    }
    return null;
  }
}

enum RequestGroup {
  newer('new', 'Nuevas'),
  active('active', 'Activas'),
  closed('closed', 'Cerradas');

  const RequestGroup(this.wire, this.label);
  final String wire;
  final String label;
}

// ---------------------------------------------------------------- formulario

class FieldOption {
  FieldOption({required this.label, this.extra = 0});
  String label;
  double extra;

  factory FieldOption.fromJson(Map<String, dynamic> j) =>
      FieldOption(label: (j['label'] ?? '').toString(), extra: _toDouble(j['extra']) ?? 0);

  Map<String, dynamic> toJson() => {
        'label': label.trim(),
        if (extra > 0) 'extra': extra,
      };
}

/// Campo del formulario de un servicio. Mutable: lo edita el constructor de
/// formulario. Con [id] el backend actualiza el campo; sin él lo crea.
class RequestField {
  RequestField({
    this.id,
    required this.label,
    this.type = FieldType.text,
    this.isRequired = false,
    this.hint,
    List<FieldOption>? options,
    this.isQuantity = false,
  }) : options = options ?? [];

  int? id;
  String label;
  FieldType type;
  bool isRequired;
  String? hint;
  List<FieldOption> options;
  bool isQuantity;

  factory RequestField.fromJson(Map<String, dynamic> j) => RequestField(
        id: _toInt(j['id']),
        label: (j['label'] ?? '').toString(),
        type: FieldType.parse(j['type']),
        isRequired: j['isRequired'] == true,
        hint: j['hint'] as String?,
        options: (j['options'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FieldOption.fromJson)
            .toList(),
        isQuantity: j['isQuantity'] == true,
      );

  RequestField copy({bool keepId = true}) => RequestField(
        id: keepId ? id : null,
        label: label,
        type: type,
        isRequired: isRequired,
        hint: hint,
        options: options.map((o) => FieldOption(label: o.label, extra: o.extra)).toList(),
        isQuantity: isQuantity,
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'label': label.trim(),
        'type': type.wire,
        'isRequired': isRequired,
        if (hint != null && hint!.trim().isNotEmpty) 'hint': hint!.trim(),
        if (type.hasOptions) 'options': options.map((o) => o.toJson()).toList(),
        if (type == FieldType.number && isQuantity) 'isQuantity': true,
      };
}

// ---------------------------------------------------------------- servicios

class ServiceOffering {
  const ServiceOffering({
    required this.id,
    required this.pageId,
    required this.name,
    this.description,
    required this.flow,
    required this.pricing,
    this.price,
    required this.unit,
    this.durationMinutes,
    required this.isFeatured,
    required this.isPublished,
    required this.fields,
  });

  final int id;
  final int pageId;
  final String name;
  final String? description;
  final ServiceFlow flow;
  final PricingModel pricing;
  final double? price;
  final String unit;
  final int? durationMinutes;
  final bool isFeatured;
  final bool isPublished;
  final List<RequestField> fields;

  factory ServiceOffering.fromJson(Map<String, dynamic> j) => ServiceOffering(
        id: _toInt(j['id']) ?? 0,
        pageId: _toInt(j['pageId']) ?? 0,
        name: (j['name'] ?? '').toString(),
        description: j['description'] as String?,
        flow: ServiceFlow.parse(j['flow']),
        pricing: PricingModel.parse(j['pricing']),
        price: _toDouble(j['price']),
        unit: (j['unit'] ?? 'servicio').toString(),
        durationMinutes: _toInt(j['durationMinutes']),
        isFeatured: j['isFeatured'] == true,
        isPublished: j['status'] == 'published',
        fields: (j['fields'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RequestField.fromJson)
            .toList(),
      );

  /// Texto de precio para tarjetas: "Q50.00 / hora", "Desde Q30.00", "Cotizar"…
  String priceLabel(String Function(double) format) {
    final p = price;
    switch (pricing) {
      case PricingModel.free:
        return 'Gratis';
      case PricingModel.quote:
        return 'A cotizar';
      case PricingModel.fixed:
        return p == null ? '' : '${format(p)} / $unit';
      case PricingModel.from:
        return p == null ? '' : 'Desde ${format(p)} / $unit';
      case PricingModel.perUnit:
        return p == null ? '' : '${format(p)} por $unit';
    }
  }
}

/// Borrador de un servicio (creación/edición y plantillas).
class OfferingDraft {
  OfferingDraft({
    this.name = '',
    this.description = '',
    this.flow = ServiceFlow.booking,
    this.pricing = PricingModel.fixed,
    this.price,
    this.unit = 'servicio',
    this.durationMinutes,
    this.isFeatured = false,
    this.publish = false,
    List<RequestField>? fields,
  }) : fields = fields ?? [];

  String name;
  String description;
  ServiceFlow flow;
  PricingModel pricing;
  double? price;
  String unit;
  int? durationMinutes;
  bool isFeatured;
  bool publish;
  List<RequestField> fields;

  factory OfferingDraft.fromOffering(ServiceOffering o) => OfferingDraft(
        name: o.name,
        description: o.description ?? '',
        flow: o.flow,
        pricing: o.pricing,
        price: o.price,
        unit: o.unit,
        durationMinutes: o.durationMinutes,
        isFeatured: o.isFeatured,
        publish: o.isPublished,
        fields: o.fields.map((f) => f.copy()).toList(),
      );

  factory OfferingDraft.fromTemplateJson(Map<String, dynamic> j) => OfferingDraft(
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        flow: ServiceFlow.parse(j['flow']),
        pricing: PricingModel.parse(j['pricing']),
        price: _toDouble(j['price']),
        unit: (j['unit'] ?? 'servicio').toString(),
        durationMinutes: _toInt(j['durationMinutes']),
        fields: (j['fields'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RequestField.fromJson)
            .toList(),
      );

  /// Cuerpo para POST/PATCH. En PATCH se envían los `fields` con sus ids.
  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'description': description.trim(),
        'flow': flow.wire,
        'pricing': pricing.wire,
        if (pricing.needsPrice && price != null) 'price': price,
        'unit': unit.trim().isEmpty ? 'servicio' : unit.trim(),
        if (durationMinutes != null) 'durationMinutes': durationMinutes,
        'isFeatured': isFeatured,
        'status': publish ? 'published' : 'draft',
        'fields': fields.map((f) => f.toJson()).toList(),
      };
}

// ---------------------------------------------------------------- páginas

class PageStats {
  const PageStats({this.offeringCount = 0, this.publishedCount = 0, this.newRequestCount = 0});
  final int offeringCount;
  final int publishedCount;
  final int newRequestCount;

  factory PageStats.fromJson(Map<String, dynamic>? j) => j == null
      ? const PageStats()
      : PageStats(
          offeringCount: _toInt(j['offeringCount']) ?? 0,
          publishedCount: _toInt(j['publishedCount']) ?? 0,
          newRequestCount: _toInt(j['newRequestCount']) ?? 0,
        );
}

class ServicePage {
  const ServicePage({
    required this.id,
    required this.providerProfileId,
    required this.name,
    this.tagline,
    this.description,
    required this.category,
    required this.accentColor,
    required this.isAvailable,
    this.schedule,
    this.zone,
    this.coverageZones = const [],
    this.coverageSectors = const [],
    this.logoUrl,
    this.coverUrl,
    required this.modes,
    required this.paymentMethods,
    required this.isOwner,
    required this.isMine,
    required this.stats,
    required this.offerings,
  });

  final int id;
  final int providerProfileId;
  final String name;
  final String? tagline;
  final String? description;
  final String category;
  final String accentColor;
  final bool isAvailable;
  final String? schedule;

  /// Texto libre HEREDADO (ya no se edita). Se muestra solo si no hay cobertura.
  final String? zone;

  /// Cobertura de entrega (solo con la modalidad a domicilio): condados completos y
  /// sectores sueltos, ya con nombre. Los ids vienen del catálogo de ministores.
  final List<({int id, String name})> coverageZones;
  final List<CoverageSector> coverageSectors;

  /// Una etiqueta por condado cubierto (vacío si no hay cobertura).
  List<String> get coverageSummary =>
      buildCoverageSummary(zoneNames: coverageZones.map((z) => z.name), sectors: coverageSectors);

  /// URLs relativas (/service-images/:id); se resuelven con mediaAbsoluteUrl.
  final String? logoUrl;
  final String? coverUrl;
  final List<ServiceMode> modes;
  final List<PaymentMethod> paymentMethods;
  final bool isOwner;
  final bool isMine;
  final PageStats stats;
  final List<ServiceOffering> offerings;

  factory ServicePage.fromJson(Map<String, dynamic> j) => ServicePage(
        id: _toInt(j['id']) ?? 0,
        providerProfileId: _toInt(j['providerProfileId']) ?? 0,
        name: (j['name'] ?? '').toString(),
        tagline: j['tagline'] as String?,
        description: j['description'] as String?,
        category: (j['category'] ?? '').toString(),
        accentColor: (j['accentColor'] ?? '#1E88E5').toString(),
        isAvailable: j['isAvailable'] != false,
        schedule: j['schedule'] as String?,
        zone: j['zone'] as String?,
        coverageZones: [
          for (final z in (j['coverageZones'] as List? ?? const []).whereType<Map<String, dynamic>>())
            (id: _toInt(z['id']) ?? 0, name: (z['name'] ?? '').toString()),
        ],
        coverageSectors: (j['coverageSectors'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CoverageSector.fromJson)
            .toList(),
        logoUrl: j['logoUrl'] as String?,
        coverUrl: j['coverUrl'] as String?,
        modes: (j['modes'] as List? ?? const []).map(ServiceMode.parse).toList(),
        paymentMethods: (j['paymentMethods'] as List? ?? const []).map(PaymentMethod.parse).toList(),
        isOwner: j['isOwner'] == true,
        isMine: j['isMine'] == true,
        stats: PageStats.fromJson(j['stats'] as Map<String, dynamic>?),
        offerings: (j['offerings'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ServiceOffering.fromJson)
            .toList(),
      );
}

class PageDraft {
  PageDraft({
    this.name = '',
    this.tagline = '',
    this.description = '',
    this.category = '',
    this.accentColor = '#EF6C00',
    this.isAvailable = true,
    this.schedule = '',
    Set<int>? coverageZoneIds,
    Set<int>? coverageSectorIds,
    List<ServiceMode>? modes,
    List<PaymentMethod>? paymentMethods,
    this.templateId,
    this.logoImageBase64,
    this.setLogoImage = false,
    this.coverImageBase64,
    this.setCoverImage = false,
  })  : coverageZoneIds = coverageZoneIds ?? {},
        coverageSectorIds = coverageSectorIds ?? {},
        modes = modes ?? [ServiceMode.inPerson],
        paymentMethods = paymentMethods ?? [PaymentMethod.cash];

  String name;
  String tagline;
  String description;
  String category;
  String accentColor;
  bool isAvailable;
  String schedule;

  /// Cobertura de entrega: condados completos y sectores sueltos (ids del catálogo).
  /// Solo aplica con la modalidad a domicilio; si no está marcada, viaja vacía.
  final Set<int> coverageZoneIds;
  final Set<int> coverageSectorIds;
  List<ServiceMode> modes;
  List<PaymentMethod> paymentMethods;

  /// Solo en creación: el backend precarga los servicios de la plantilla.
  String? templateId;

  // Imágenes de identidad (mismo contrato que StoreDraft). set* indica si el
  // campo viaja en el payload:
  //  - set=false        -> se omite (el backend deja la imagen como está).
  //  - set=true, valor  -> establece la imagen (data URI base64).
  //  - set=true, null   -> la quita.
  String? logoImageBase64;
  bool setLogoImage;
  String? coverImageBase64;
  bool setCoverImage;

  factory PageDraft.fromPage(ServicePage p) => PageDraft(
        name: p.name,
        tagline: p.tagline ?? '',
        description: p.description ?? '',
        category: p.category,
        accentColor: p.accentColor,
        isAvailable: p.isAvailable,
        schedule: p.schedule ?? '',
        coverageZoneIds: {...p.coverageZones.map((z) => z.id)},
        coverageSectorIds: {...p.coverageSectors.map((s) => s.id)},
        modes: [...p.modes],
        paymentMethods: [...p.paymentMethods],
      );

  bool get atClient => modes.contains(ServiceMode.atClient);

  Map<String, dynamic> toJson({bool create = false}) => {
        'name': name.trim(),
        'tagline': tagline.trim(),
        'description': description.trim(),
        if (category.trim().isNotEmpty) 'category': category.trim(),
        'accentColor': accentColor,
        'isAvailable': isAvailable,
        'schedule': schedule.trim(),
        'coverageZoneIds': atClient ? coverageZoneIds.toList() : const <int>[],
        'coverageSectorIds': atClient ? coverageSectorIds.toList() : const <int>[],
        'modes': modes.map((m) => m.wire).toList(),
        'paymentMethods': paymentMethods.map((m) => m.wire).toList(),
        if (create && templateId != null) 'templateId': templateId,
        if (setLogoImage) 'logoImageBase64': logoImageBase64,
        if (setCoverImage) 'coverImageBase64': coverImageBase64,
      };
}

// ---------------------------------------------------------------- plantillas

class ServiceTemplate {
  const ServiceTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.summary,
    required this.accentColor,
    required this.modes,
    required this.paymentMethods,
    required this.offerings,
  });

  final String id;
  final String name;
  final String category;
  final String summary;
  final String accentColor;
  final List<ServiceMode> modes;
  final List<PaymentMethod> paymentMethods;
  final List<OfferingDraft> offerings;

  factory ServiceTemplate.fromJson(Map<String, dynamic> j) => ServiceTemplate(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        summary: (j['summary'] ?? '').toString(),
        accentColor: (j['accentColor'] ?? '#1E88E5').toString(),
        modes: (j['modes'] as List? ?? const []).map(ServiceMode.parse).toList(),
        paymentMethods: (j['paymentMethods'] as List? ?? const []).map(PaymentMethod.parse).toList(),
        offerings: (j['offerings'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(OfferingDraft.fromTemplateJson)
            .toList(),
      );
}

class TemplateCatalog {
  const TemplateCatalog({required this.templates, required this.categories, required this.units});
  final List<ServiceTemplate> templates;
  final List<String> categories;
  final List<String> units;

  factory TemplateCatalog.fromJson(Map<String, dynamic> j) => TemplateCatalog(
        templates: (j['templates'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ServiceTemplate.fromJson)
            .toList(),
        categories: (j['categories'] as List? ?? const []).map((e) => e.toString()).toList(),
        units: (j['units'] as List? ?? const []).map((e) => e.toString()).toList(),
      );
}

// ---------------------------------------------------------------- feed

/// Página dueña de un servicio del feed (equivale a `store` en el feed de
/// productos): nombre, color, zona y las imágenes de identidad.
class ServiceFeedPageRef {
  const ServiceFeedPageRef({
    required this.id,
    required this.name,
    required this.category,
    required this.accentColor,
    this.zone,
    this.logoUrl,
    this.coverUrl,
  });

  final int id;
  final String name;
  final String category;
  final String accentColor;
  final String? zone;
  final String? logoUrl;
  final String? coverUrl;

  factory ServiceFeedPageRef.fromJson(Map<String, dynamic> j) => ServiceFeedPageRef(
        id: _toInt(j['id']) ?? 0,
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        accentColor: (j['accentColor'] ?? '#1E88E5').toString(),
        zone: j['zone'] as String?,
        logoUrl: j['logoUrl'] as String?,
        coverUrl: j['coverUrl'] as String?,
      );
}

/// Página del feed de servicios (misma forma que el feed de productos).
class ServiceFeedPage {
  const ServiceFeedPage({required this.items, required this.total});
  final List<ServiceFeedItem> items;
  final int total;

  factory ServiceFeedPage.fromJson(Map<String, dynamic> j) => ServiceFeedPage(
        items: (j['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ServiceFeedItem.fromJson)
            .toList(),
        total: _toInt(j['total']) ?? 0,
      );
}

class ServiceFeedItem {
  const ServiceFeedItem({
    required this.offeringId,
    required this.pageId,
    required this.pageName,
    required this.category,
    required this.accentColor,
    required this.name,
    this.description,
    required this.flow,
    required this.pricing,
    this.price,
    required this.unit,
    this.durationMinutes,
    this.isFeatured = false,
    required this.page,
  });

  final bool isFeatured;
  final ServiceFeedPageRef page;

  final int offeringId;
  final int pageId;
  final String pageName;
  final String category;
  final String accentColor;
  final String name;
  final String? description;
  final ServiceFlow flow;
  final PricingModel pricing;
  final double? price;
  final String unit;
  final int? durationMinutes;

  factory ServiceFeedItem.fromJson(Map<String, dynamic> j) => ServiceFeedItem(
        offeringId: _toInt(j['offeringId']) ?? 0,
        pageId: _toInt(j['pageId']) ?? 0,
        pageName: (j['pageName'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        accentColor: (j['accentColor'] ?? '#1E88E5').toString(),
        name: (j['name'] ?? '').toString(),
        description: j['description'] as String?,
        flow: ServiceFlow.parse(j['flow']),
        pricing: PricingModel.parse(j['pricing']),
        price: _toDouble(j['price']),
        unit: (j['unit'] ?? 'servicio').toString(),
        durationMinutes: _toInt(j['durationMinutes']),
        isFeatured: j['isFeatured'] == true,
        page: j['page'] is Map<String, dynamic>
            ? ServiceFeedPageRef.fromJson(j['page'] as Map<String, dynamic>)
            : ServiceFeedPageRef(
                id: _toInt(j['pageId']) ?? 0,
                name: (j['pageName'] ?? '').toString(),
                category: (j['category'] ?? '').toString(),
                accentColor: (j['accentColor'] ?? '#1E88E5').toString(),
              ),
      );

  String priceLabel(String Function(double) format) => ServiceOffering(
        id: offeringId,
        pageId: pageId,
        name: name,
        flow: flow,
        pricing: pricing,
        price: price,
        unit: unit,
        isFeatured: false,
        isPublished: true,
        fields: const [],
      ).priceLabel(format);
}

// ---------------------------------------------------------------- solicitudes

class FileInfo {
  const FileInfo({required this.id, required this.fileName, required this.mimeType, required this.sizeBytes});
  final int id;
  final String fileName;
  final String mimeType;
  final int sizeBytes;

  bool get isImage => mimeType.startsWith('image/');

  factory FileInfo.fromJson(Map<String, dynamic> j) => FileInfo(
        id: _toInt(j['id']) ?? 0,
        fileName: (j['fileName'] ?? '').toString(),
        mimeType: (j['mimeType'] ?? '').toString(),
        sizeBytes: _toInt(j['sizeBytes']) ?? 0,
      );
}

class RequestAnswer {
  const RequestAnswer({this.fieldId, required this.label, required this.type, this.value, required this.files});
  final int? fieldId;
  final String label;
  final FieldType type;
  final String? value;
  final List<FileInfo> files;

  factory RequestAnswer.fromJson(Map<String, dynamic> j) => RequestAnswer(
        fieldId: _toInt(j['fieldId']),
        label: (j['label'] ?? '').toString(),
        type: FieldType.parse(j['type']),
        value: j['value'] as String?,
        files: (j['files'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FileInfo.fromJson)
            .toList(),
      );
}

class RequestEvent {
  const RequestEvent({required this.status, required this.at, this.note});
  final RequestStatus status;
  final DateTime? at;
  final String? note;

  factory RequestEvent.fromJson(Map<String, dynamic> j) => RequestEvent(
        status: RequestStatus.parse(j['status']),
        at: DateTime.tryParse((j['at'] ?? '').toString())?.toLocal(),
        note: j['note'] as String?,
      );
}

class ServiceRequestItem {
  const ServiceRequestItem({
    required this.id,
    required this.pageId,
    required this.pageName,
    required this.offeringId,
    required this.offeringName,
    required this.unit,
    required this.flow,
    required this.status,
    this.mode,
    this.scheduledAt,
    this.estimate,
    this.quote,
    this.total,
    this.clientName,
    required this.fileCount,
    this.createdAt,
  });

  final int id;
  final int pageId;
  final String pageName;
  final int offeringId;
  final String offeringName;
  final String unit;
  final ServiceFlow flow;
  final RequestStatus status;
  final ServiceMode? mode;
  final DateTime? scheduledAt;
  final double? estimate;
  final double? quote;
  final double? total;
  final String? clientName;
  final int fileCount;
  final DateTime? createdAt;

  factory ServiceRequestItem.fromJson(Map<String, dynamic> j) => ServiceRequestItem(
        id: _toInt(j['id']) ?? 0,
        pageId: _toInt(j['pageId']) ?? 0,
        pageName: (j['pageName'] ?? '').toString(),
        offeringId: _toInt(j['offeringId']) ?? 0,
        offeringName: (j['offeringName'] ?? '').toString(),
        unit: (j['unit'] ?? 'servicio').toString(),
        flow: ServiceFlow.parse(j['flow']),
        status: RequestStatus.parse(j['status']),
        mode: j['mode'] == null ? null : ServiceMode.parse(j['mode']),
        scheduledAt: DateTime.tryParse((j['scheduledAt'] ?? '').toString())?.toLocal(),
        estimate: _toDouble(j['estimate']),
        quote: _toDouble(j['quote']),
        total: _toDouble(j['total']),
        clientName: j['clientName'] as String?,
        fileCount: _toInt(j['fileCount']) ?? 0,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString())?.toLocal(),
      );
}

class ServiceRequestDetail extends ServiceRequestItem {
  const ServiceRequestDetail({
    required super.id,
    required super.pageId,
    required super.pageName,
    required super.offeringId,
    required super.offeringName,
    required super.unit,
    required super.flow,
    required super.status,
    super.mode,
    super.scheduledAt,
    super.estimate,
    super.quote,
    super.total,
    super.clientName,
    required super.fileCount,
    super.createdAt,
    this.note,
    required this.answers,
    required this.history,
    required this.isProvider,
    required this.allowedActions,
  });

  final String? note;
  final List<RequestAnswer> answers;
  final List<RequestEvent> history;

  /// true si quien consulta es el proveedor (si no, es el cliente).
  final bool isProvider;
  final List<RequestAction> allowedActions;

  factory ServiceRequestDetail.fromJson(Map<String, dynamic> j) {
    final base = ServiceRequestItem.fromJson(j);
    return ServiceRequestDetail(
      id: base.id,
      pageId: base.pageId,
      pageName: base.pageName,
      offeringId: base.offeringId,
      offeringName: base.offeringName,
      unit: base.unit,
      flow: base.flow,
      status: base.status,
      mode: base.mode,
      scheduledAt: base.scheduledAt,
      estimate: base.estimate,
      quote: base.quote,
      total: base.total,
      clientName: base.clientName,
      fileCount: base.fileCount,
      createdAt: base.createdAt,
      note: j['note'] as String?,
      answers: (j['answers'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RequestAnswer.fromJson)
          .toList(),
      history: (j['history'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RequestEvent.fromJson)
          .toList(),
      isProvider: j['role'] == 'provider',
      allowedActions: (j['allowedActions'] as List? ?? const [])
          .map(RequestAction.tryParse)
          .whereType<RequestAction>()
          .toList(),
    );
  }
}

class RequestCounts {
  const RequestCounts({this.newCount = 0, this.active = 0, this.closed = 0});
  final int newCount;
  final int active;
  final int closed;

  factory RequestCounts.fromJson(Map<String, dynamic>? j) => j == null
      ? const RequestCounts()
      : RequestCounts(
          newCount: _toInt(j['new']) ?? 0,
          active: _toInt(j['active']) ?? 0,
          closed: _toInt(j['closed']) ?? 0,
        );

  int of(RequestGroup g) => switch (g) {
        RequestGroup.newer => newCount,
        RequestGroup.active => active,
        RequestGroup.closed => closed,
      };
}

class RequestListPage {
  const RequestListPage({required this.items, required this.counts});
  final List<ServiceRequestItem> items;
  final RequestCounts counts;

  factory RequestListPage.fromJson(Map<String, dynamic> j) => RequestListPage(
        items: (j['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ServiceRequestItem.fromJson)
            .toList(),
        counts: RequestCounts.fromJson(j['counts'] as Map<String, dynamic>?),
      );
}

// ---------------------------------------------------------------- envío

/// Archivo elegido por el cliente para un campo `file`/`photo`.
class PickedAttachment {
  const PickedAttachment({required this.fileName, required this.bytes});
  final String fileName;
  final List<int> bytes;
}

/// Respuesta del cliente a un campo del formulario.
class AnswerInput {
  AnswerInput({required this.fieldId, this.value, this.values, this.files = const []});
  final int fieldId;
  final String? value;
  final List<String>? values;
  final List<PickedAttachment> files;

  Map<String, dynamic> toJson() => {
        'fieldId': fieldId,
        if (value != null) 'value': value,
        if (values != null) 'values': values,
      };
}

class RequestDraft {
  RequestDraft({
    required this.offeringId,
    this.mode,
    this.scheduledAt,
    this.note,
    this.clientName,
    this.answers = const [],
  });

  final int offeringId;
  final ServiceMode? mode;
  final DateTime? scheduledAt;
  final String? note;
  final String? clientName;
  final List<AnswerInput> answers;

  Map<String, dynamic> toJson() => {
        'offeringId': offeringId,
        if (mode != null) 'mode': mode!.wire,
        if (scheduledAt != null) 'scheduledAt': scheduledAt!.toUtc().toIso8601String(),
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
        if (clientName != null && clientName!.trim().isNotEmpty) 'clientName': clientName!.trim(),
        'answers': answers.map((a) => a.toJson()).toList(),
      };
}

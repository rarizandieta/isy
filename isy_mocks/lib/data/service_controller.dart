import 'package:flutter/material.dart';

import '../models/mini_store.dart';
import '../models/service_page.dart';
import '../models/store_product.dart';
import 'service_templates.dart';

/// Maneja las páginas de servicios, su catálogo y las solicitudes (en memoria).
class ServiceController extends ChangeNotifier {
  final List<ServicePage> _pages = [];
  final List<ServiceOffering> _offerings = [];
  final List<ServiceRequest> _requests = [];
  int _seq = 0;

  ServiceController() {
    _pages.addAll(_seedPages());
    _offerings.addAll(_seedOfferings());
    _requests.addAll(_seedRequests());
  }

  // --- Lecturas: páginas ---
  ServicePage? pageForProfile(String profileId) {
    for (final p in _pages) {
      if (p.providerProfileId == profileId) return p;
    }
    return null;
  }

  ServicePage? pageById(String id) {
    for (final p in _pages) {
      if (p.id == id) return p;
    }
    return null;
  }

  // --- Lecturas: servicios ---
  List<ServiceOffering> offeringsOf(String pageId,
      {bool includeDrafts = false}) {
    final list = _offerings
        .where((o) => o.pageId == pageId && (includeDrafts || o.isPublished))
        .toList();
    list.sort((a, b) {
      if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  ServiceOffering? offeringById(String id) {
    for (final o in _offerings) {
      if (o.id == id) return o;
    }
    return null;
  }

  // --- Lecturas: solicitudes ---
  List<ServiceRequest> requestsForPage(String pageId) {
    final list = _requests.where((r) => r.pageId == pageId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<ServiceRequest> myRequests() {
    final list = _requests.where((r) => r.clientIsMe).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  ServiceRequest? requestById(String id) {
    for (final r in _requests) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Solicitudes nuevas sin atender de una página.
  int newCountFor(String pageId) => _requests
      .where((r) => r.pageId == pageId && r.status == RequestStatus.pending)
      .length;

  /// Mis solicitudes que aún no se cierran.
  int get myActiveCount =>
      _requests.where((r) => r.clientIsMe && !r.status.isClosed).length;

  // --- Páginas ---
  String newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  ServicePage createPage(ServicePage page, {List<ServiceOffering> offerings = const []}) {
    _pages.add(page);
    _offerings.addAll(offerings);
    notifyListeners();
    return page;
  }

  void updatePage(ServicePage page) {
    final i = _pages.indexWhere((p) => p.id == page.id);
    if (i < 0) return;
    _pages[i] = page;
    notifyListeners();
  }

  // --- Servicios ---
  void addOffering(ServiceOffering o) {
    _offerings.add(o);
    notifyListeners();
  }

  void updateOffering(ServiceOffering o) {
    final i = _offerings.indexWhere((x) => x.id == o.id);
    if (i < 0) return;
    _offerings[i] = o;
    notifyListeners();
  }

  void deleteOffering(String id) {
    _offerings.removeWhere((o) => o.id == id);
    notifyListeners();
  }

  // --- Solicitudes ---
  ServiceRequest submitRequest({
    required ServicePage page,
    required ServiceOffering offering,
    required String clientName,
    required List<RequestAnswer> answers,
    ServiceMode? mode,
    DateTime? scheduledAt,
    String note = '',
    double? estimate,
  }) {
    final now = DateTime.now();
    final request = ServiceRequest(
      id: newId('req'),
      pageId: page.id,
      offeringId: offering.id,
      pageName: page.name,
      offeringName: offering.name,
      unit: offering.unit,
      flow: offering.flow,
      clientName: clientName,
      clientIsMe: true,
      answers: answers,
      mode: mode,
      scheduledAt: scheduledAt,
      note: note,
      estimate: estimate,
      status: RequestStatus.pending,
      history: [StatusEvent(status: RequestStatus.pending, at: now)],
      createdAt: now,
    );
    _requests.add(request);
    notifyListeners();
    return request;
  }

  /// Cambia el estado y registra el evento en la línea de tiempo.
  void setStatus(String id, RequestStatus status,
      {String? note, double? quote}) {
    final i = _requests.indexWhere((r) => r.id == id);
    if (i < 0) return;
    final r = _requests[i];
    _requests[i] = r.copyWith(
      status: status,
      quote: quote,
      history: [
        ...r.history,
        StatusEvent(status: status, at: DateTime.now(), note: note),
      ],
    );
    notifyListeners();
  }

  /// Solo mock: avanza la solicitud como lo haría el proveedor.
  void simulateProviderStep(String id) {
    final r = requestById(id);
    if (r == null) return;
    switch (r.status) {
      case RequestStatus.pending:
        if (r.flow == ServiceFlow.quote) {
          setStatus(id, RequestStatus.quoted,
              quote: r.estimate ?? 30, note: 'Cotización enviada');
        } else {
          setStatus(id, RequestStatus.accepted, note: 'Solicitud aceptada');
        }
      case RequestStatus.accepted:
        setStatus(id, RequestStatus.inProgress);
      case RequestStatus.inProgress:
        setStatus(id, RequestStatus.ready);
      case RequestStatus.ready:
        setStatus(id, RequestStatus.completed);
      case RequestStatus.quoted:
      case RequestStatus.completed:
      case RequestStatus.rejected:
      case RequestStatus.cancelled:
        break;
    }
  }

  // --- Semillas ---
  static List<ServiceOffering> _publish(List<ServiceOffering> list) => [
        for (final o in list) o.copyWith(status: ProductStatus.published),
      ];

  static List<ServicePage> _seedPages() => const [
        ServicePage(
          id: 'sp_plomeria',
          providerProfileId: 'p_plomeria',
          name: 'Plomería Express',
          tagline: 'Sin fugas, sin vueltas',
          description: 'Reparaciones a domicilio las 24 horas. Trabajo garantizado.',
          category: 'Plomería y reparaciones',
          coverSeed: 12,
          accentColor: 0xFF1565C0,
          schedule: 'Todos los días · 24/7',
          zone: 'Ciudad y alrededores',
          modes: {ServiceMode.atClient},
          payments: {PaymentMethod.cash, PaymentMethod.transfer},
        ),
        ServicePage(
          id: 'sp_copias',
          providerProfileId: 'p_copias',
          name: 'Copias y Más',
          tagline: 'Tu documento, listo hoy',
          description:
              'Fotocopias, impresiones y anillados. Envía tus archivos desde la app y pasa a recogerlos.',
          category: 'Copias e impresiones',
          coverSeed: 31,
          accentColor: 0xFF00897B,
          schedule: 'Lun–Sáb · 8:00–19:00',
          zone: 'Centro · frente al parque',
          modes: {ServiceMode.inPerson},
          payments: {PaymentMethod.cash, PaymentMethod.card},
        ),
        ServicePage(
          id: 'sp_glam',
          providerProfileId: 'ext_glam',
          name: 'Glam Studio',
          tagline: 'Tu mejor versión',
          description: 'Cortes, color y manicure con cita previa.',
          category: 'Belleza y cuidado personal',
          coverSeed: 45,
          accentColor: 0xFFAD1457,
          schedule: 'Mar–Sáb · 10:00–19:00',
          zone: 'Zona 10',
          modes: {ServiceMode.inPerson, ServiceMode.atClient},
          payments: {PaymentMethod.cash, PaymentMethod.card, PaymentMethod.transfer},
        ),
        ServicePage(
          id: 'sp_fit',
          providerProfileId: 'ext_fitlife',
          name: 'FitLife',
          tagline: 'Entrena a tu ritmo',
          description: 'Rutinas personalizadas y clases en línea.',
          category: 'Salud y bienestar',
          coverSeed: 58,
          accentColor: 0xFFEF6C00,
          schedule: 'Lun–Vie · 6:00–20:00',
          zone: 'En línea',
          modes: {ServiceMode.online},
          payments: {PaymentMethod.transfer, PaymentMethod.card},
        ),
        ServicePage(
          id: 'sp_carwash',
          providerProfileId: 'ext_carwash',
          name: 'AutoSpa Brillo',
          tagline: 'Tu auto como nuevo',
          description: 'Lavado, encerado y detallado. Vamos a tu domicilio.',
          category: 'Lavado de autos',
          coverSeed: 72,
          accentColor: 0xFF0277BD,
          isAvailable: false,
          schedule: 'Lun–Dom · 8:00–18:00',
          zone: 'Zonas 9, 10 y 14',
          modes: {ServiceMode.inPerson, ServiceMode.atClient},
          payments: {PaymentMethod.cash, PaymentMethod.transfer},
        ),
      ];

  static List<ServiceOffering> _seedOfferings() {
    final plumbing = _publish(templateById('plumbing').build('sp_plomeria'));
    final printing = _publish(templateById('printing').build('sp_copias'));
    final beauty = _publish(templateById('beauty').build('sp_glam'));
    final carwash = _publish(templateById('carwash').build('sp_carwash'));

    return [
      ...plumbing,
      ...printing,
      ServiceOffering(
        id: 'so_anillado',
        pageId: 'sp_copias',
        name: 'Anillado de documentos',
        description: 'Anillado plástico o metálico, con portada transparente.',
        flow: ServiceFlow.order,
        pricing: PricingModel.fixed,
        price: 1.50,
        unit: 'documento',
        imageSeed: 68,
        status: ProductStatus.published,
        fields: const [
          RequestField(
            id: 'f_n',
            label: 'Cantidad de documentos',
            type: FieldType.number,
            required: true,
            isQuantity: true,
          ),
          RequestField(
            id: 'f_tipo',
            label: 'Tipo de anillado',
            type: FieldType.choice,
            options: [FieldOption('Plástico'), FieldOption('Metálico', 0.50)],
          ),
        ],
      ),
      ServiceOffering(
        id: 'so_tarjetas',
        pageId: 'sp_copias',
        name: 'Diseño de tarjetas de presentación',
        description: 'Borrador: aún definiendo precios.',
        flow: ServiceFlow.quote,
        pricing: PricingModel.quote,
        imageSeed: 69,
        status: ProductStatus.draft,
        fields: const [
          RequestField(
            id: 'f_logo',
            label: 'Logo o referencias',
            type: FieldType.file,
          ),
        ],
      ),
      ...beauty,
      ServiceOffering(
        id: 'so_rutina',
        pageId: 'sp_fit',
        name: 'Rutina personalizada (1 mes)',
        description: 'Plan de entrenamiento + nutrición adaptado a tu objetivo.',
        flow: ServiceFlow.order,
        pricing: PricingModel.fixed,
        price: 25,
        unit: 'servicio',
        imageSeed: 70,
        isFeatured: true,
        status: ProductStatus.published,
        fields: const [
          RequestField(
            id: 'f_obj',
            label: 'Objetivo',
            type: FieldType.choice,
            required: true,
            options: [
              FieldOption('Bajar de peso'),
              FieldOption('Ganar músculo'),
              FieldOption('Resistencia'),
            ],
          ),
          RequestField(
            id: 'f_dias',
            label: 'Días por semana',
            type: FieldType.number,
            required: true,
          ),
          RequestField(
            id: 'f_lesion',
            label: '¿Tienes alguna lesión?',
            type: FieldType.toggle,
          ),
        ],
      ),
      ServiceOffering(
        id: 'so_yoga',
        pageId: 'sp_fit',
        name: 'Clase de yoga en línea',
        description: 'Sesión en vivo de 60 min para todos los niveles.',
        flow: ServiceFlow.booking,
        pricing: PricingModel.perUnit,
        price: 10,
        unit: 'sesión',
        durationMinutes: 60,
        imageSeed: 71,
        status: ProductStatus.published,
      ),
      ...carwash,
    ];
  }

  List<ServiceRequest> _seedRequests() {
    ServiceOffering off(String pageId, String name) =>
        _offerings.firstWhere((o) => o.pageId == pageId && o.name == name);
    final now = DateTime.now();
    DateTime ago({int days = 0, int hours = 0, int minutes = 0}) =>
        now.subtract(Duration(days: days, hours: hours, minutes: minutes));

    final repair = off('sp_plomeria', 'Reparación a cotizar');
    final visit = off('sp_plomeria', 'Visita de diagnóstico');
    final printJob = off('sp_copias', 'Impresión de documentos');
    final cut = off('sp_glam', 'Corte de cabello');
    final wash = off('sp_carwash', 'Lavado completo');

    return [
      // --- Recibidas por Plomería Express (proveedor: Juan) ---
      ServiceRequest(
        id: 'req_1',
        pageId: 'sp_plomeria',
        offeringId: repair.id,
        pageName: 'Plomería Express',
        offeringName: repair.name,
        unit: repair.unit,
        flow: repair.flow,
        clientName: 'Ana López',
        clientIsMe: false,
        mode: ServiceMode.atClient,
        answers: const [
          RequestAnswer(
              label: 'Describe el problema',
              type: FieldType.longText,
              value: 'Gotea el sifón del lavamanos y ya mojó el mueble.'),
          RequestAnswer(
              label: 'Fotos del problema',
              type: FieldType.photo,
              files: ['sifon_1.jpg', 'sifon_2.jpg']),
          RequestAnswer(
              label: 'Dirección',
              type: FieldType.address,
              value: '5a Avenida 12-34, Zona 1'),
          RequestAnswer(
              label: 'Urgencia', type: FieldType.choice, value: 'Hoy'),
        ],
        status: RequestStatus.pending,
        history: [StatusEvent(status: RequestStatus.pending, at: ago(minutes: 18))],
        createdAt: ago(minutes: 18),
      ),
      ServiceRequest(
        id: 'req_2',
        pageId: 'sp_plomeria',
        offeringId: visit.id,
        pageName: 'Plomería Express',
        offeringName: visit.name,
        unit: visit.unit,
        flow: visit.flow,
        clientName: 'Carlos M.',
        clientIsMe: false,
        mode: ServiceMode.atClient,
        scheduledAt: now.add(const Duration(days: 1, hours: 2)),
        answers: const [
          RequestAnswer(
              label: 'Describe el problema',
              type: FieldType.longText,
              value: 'Poca presión de agua en toda la casa.'),
          RequestAnswer(
              label: 'Dirección',
              type: FieldType.address,
              value: 'Colonia Las Flores, casa 8'),
        ],
        estimate: 15,
        status: RequestStatus.accepted,
        history: [
          StatusEvent(status: RequestStatus.pending, at: ago(hours: 5)),
          StatusEvent(status: RequestStatus.accepted, at: ago(hours: 4)),
        ],
        createdAt: ago(hours: 5),
      ),
      // --- Recibidas por Copias y Más (proveedor: Juan) ---
      ServiceRequest(
        id: 'req_3',
        pageId: 'sp_copias',
        offeringId: printJob.id,
        pageName: 'Copias y Más',
        offeringName: printJob.name,
        unit: printJob.unit,
        flow: printJob.flow,
        clientName: 'Marta R.',
        clientIsMe: false,
        mode: ServiceMode.inPerson,
        answers: const [
          RequestAnswer(
              label: 'Archivos a imprimir',
              type: FieldType.file,
              files: ['tesis_capitulo3.pdf · 2.4 MB', 'anexos.docx · 480 KB']),
          RequestAnswer(label: 'Copias', type: FieldType.number, value: '2'),
          RequestAnswer(
              label: 'Tipo de impresión',
              type: FieldType.choice,
              value: 'Blanco y negro'),
          RequestAnswer(
              label: 'Tamaño de papel', type: FieldType.choice, value: 'Carta'),
          RequestAnswer(
              label: 'Doble cara', type: FieldType.toggle, value: 'Sí'),
          RequestAnswer(
              label: 'Entrega',
              type: FieldType.choice,
              value: 'Recoger en el local'),
        ],
        note: 'Las necesito antes de las 5 pm, por favor.',
        estimate: 8.40,
        status: RequestStatus.pending,
        history: [StatusEvent(status: RequestStatus.pending, at: ago(minutes: 6))],
        createdAt: ago(minutes: 6),
      ),
      ServiceRequest(
        id: 'req_4',
        pageId: 'sp_copias',
        offeringId: printJob.id,
        pageName: 'Copias y Más',
        offeringName: printJob.name,
        unit: printJob.unit,
        flow: printJob.flow,
        clientName: 'Diego S.',
        clientIsMe: false,
        mode: ServiceMode.inPerson,
        answers: const [
          RequestAnswer(
              label: 'Archivos a imprimir',
              type: FieldType.file,
              files: ['afiches_fiesta.pdf · 6.1 MB']),
          RequestAnswer(label: 'Copias', type: FieldType.number, value: '30'),
          RequestAnswer(
              label: 'Tipo de impresión',
              type: FieldType.choice,
              value: 'Color'),
          RequestAnswer(
              label: 'Tamaño de papel', type: FieldType.choice, value: 'Carta'),
        ],
        estimate: 6.00,
        status: RequestStatus.inProgress,
        history: [
          StatusEvent(status: RequestStatus.pending, at: ago(hours: 3)),
          StatusEvent(status: RequestStatus.accepted, at: ago(hours: 3)),
          StatusEvent(status: RequestStatus.inProgress, at: ago(hours: 2)),
        ],
        createdAt: ago(hours: 3),
      ),
      // --- Mis solicitudes como cliente ---
      ServiceRequest(
        id: 'req_5',
        pageId: 'sp_glam',
        offeringId: cut.id,
        pageName: 'Glam Studio',
        offeringName: cut.name,
        unit: cut.unit,
        flow: cut.flow,
        clientName: 'Juan Pérez',
        clientIsMe: true,
        mode: ServiceMode.inPerson,
        scheduledAt: now.add(const Duration(days: 1, hours: 3)),
        answers: const [
          RequestAnswer(
              label: 'Estilo deseado',
              type: FieldType.longText,
              value: 'Corto a los lados, más largo arriba.'),
        ],
        estimate: 8,
        status: RequestStatus.accepted,
        history: [
          StatusEvent(status: RequestStatus.pending, at: ago(hours: 20)),
          StatusEvent(status: RequestStatus.accepted, at: ago(hours: 18)),
        ],
        createdAt: ago(hours: 20),
      ),
      ServiceRequest(
        id: 'req_6',
        pageId: 'sp_carwash',
        offeringId: wash.id,
        pageName: 'AutoSpa Brillo',
        offeringName: wash.name,
        unit: wash.unit,
        flow: wash.flow,
        clientName: 'Juan Pérez',
        clientIsMe: true,
        mode: ServiceMode.atClient,
        scheduledAt: ago(days: 6),
        answers: const [
          RequestAnswer(
              label: 'Tipo de vehículo', type: FieldType.choice, value: 'SUV'),
          RequestAnswer(
              label: 'Extras',
              type: FieldType.multiChoice,
              value: 'Encerado'),
        ],
        estimate: 18,
        status: RequestStatus.completed,
        history: [
          StatusEvent(status: RequestStatus.pending, at: ago(days: 7)),
          StatusEvent(status: RequestStatus.accepted, at: ago(days: 7)),
          StatusEvent(status: RequestStatus.inProgress, at: ago(days: 6)),
          StatusEvent(status: RequestStatus.ready, at: ago(days: 6)),
          StatusEvent(status: RequestStatus.completed, at: ago(days: 6)),
        ],
        createdAt: ago(days: 7),
      ),
    ];
  }
}

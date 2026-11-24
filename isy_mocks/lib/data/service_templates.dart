import 'package:flutter/material.dart';

import '../models/service_page.dart';
import '../models/store_product.dart';

/// Plantilla de arranque: categoría + modalidades + color + servicios de
/// ejemplo (en borrador) con su formulario. Todo es editable después.
class ServiceTemplate {
  final String id;
  final String name;
  final IconData icon;
  final String category;
  final String summary;
  final int accentColor;
  final Set<ServiceMode> modes;
  final List<ServiceOffering> Function(String pageId) build;

  const ServiceTemplate({
    required this.id,
    required this.name,
    required this.icon,
    required this.category,
    required this.summary,
    required this.accentColor,
    required this.modes,
    required this.build,
  });

  int get sampleCount => build('_').length;
}

String _id(String prefix, String key) =>
    '${prefix}_$key${DateTime.now().microsecondsSinceEpoch}';

const _delivery = RequestField(
  id: 'f_delivery',
  label: 'Entrega',
  type: FieldType.choice,
  required: true,
  options: [FieldOption('Recoger en el local'), FieldOption('Domicilio', 1.00)],
);

final List<ServiceTemplate> kServiceTemplates = [
  ServiceTemplate(
    id: 'beauty',
    name: 'Belleza',
    icon: Icons.content_cut,
    category: 'Belleza y cuidado personal',
    summary: 'Cortes, manicure, maquillaje… con cita.',
    accentColor: 0xFFAD1457,
    modes: {ServiceMode.inPerson, ServiceMode.atClient},
    build: (pageId) => [
      ServiceOffering(
        id: _id('so', 'corte'),
        pageId: pageId,
        name: 'Corte de cabello',
        description: 'Corte y peinado. Incluye lavado.',
        flow: ServiceFlow.booking,
        pricing: PricingModel.fixed,
        price: 8,
        unit: 'servicio',
        durationMinutes: 45,
        imageSeed: 61,
        fields: const [
          RequestField(
            id: 'f_estilo',
            label: 'Estilo deseado',
            type: FieldType.longText,
            hint: 'Cuéntanos cómo lo quieres',
          ),
          RequestField(
            id: 'f_ref',
            label: 'Foto de referencia',
            type: FieldType.photo,
          ),
        ],
      ),
      ServiceOffering(
        id: _id('so', 'mani'),
        pageId: pageId,
        name: 'Manicure',
        description: 'Limpieza, forma y esmaltado.',
        flow: ServiceFlow.booking,
        pricing: PricingModel.from,
        price: 10,
        unit: 'servicio',
        durationMinutes: 60,
        imageSeed: 62,
        fields: const [
          RequestField(
            id: 'f_tipo',
            label: 'Tipo de esmalte',
            type: FieldType.choice,
            options: [
              FieldOption('Tradicional'),
              FieldOption('Semipermanente', 5),
              FieldOption('Acrílico', 12),
            ],
          ),
        ],
      ),
    ],
  ),
  ServiceTemplate(
    id: 'plumbing',
    name: 'Plomería',
    icon: Icons.plumbing,
    category: 'Plomería y reparaciones',
    summary: 'Visitas y reparaciones a domicilio con cotización.',
    accentColor: 0xFF1565C0,
    modes: {ServiceMode.atClient},
    build: (pageId) => [
      ServiceOffering(
        id: _id('so', 'visita'),
        pageId: pageId,
        name: 'Visita de diagnóstico',
        description: 'Revisamos el problema y te damos un diagnóstico.',
        flow: ServiceFlow.booking,
        pricing: PricingModel.fixed,
        price: 15,
        unit: 'visita',
        durationMinutes: 60,
        imageSeed: 63,
        fields: const [
          RequestField(
            id: 'f_prob',
            label: 'Describe el problema',
            type: FieldType.longText,
            required: true,
          ),
          RequestField(
            id: 'f_dir',
            label: 'Dirección',
            type: FieldType.address,
            required: true,
          ),
        ],
      ),
      ServiceOffering(
        id: _id('so', 'rep'),
        pageId: pageId,
        name: 'Reparación a cotizar',
        description: 'Fugas, drenajes, instalaciones. Te enviamos el precio.',
        flow: ServiceFlow.quote,
        pricing: PricingModel.quote,
        imageSeed: 64,
        fields: const [
          RequestField(
            id: 'f_prob',
            label: 'Describe el problema',
            type: FieldType.longText,
            required: true,
          ),
          RequestField(
            id: 'f_fotos',
            label: 'Fotos del problema',
            type: FieldType.photo,
          ),
          RequestField(
            id: 'f_dir',
            label: 'Dirección',
            type: FieldType.address,
            required: true,
          ),
          RequestField(
            id: 'f_urg',
            label: 'Urgencia',
            type: FieldType.choice,
            required: true,
            options: [
              FieldOption('Hoy'),
              FieldOption('Esta semana'),
              FieldOption('Sin prisa'),
            ],
          ),
        ],
      ),
    ],
  ),
  ServiceTemplate(
    id: 'printing',
    name: 'Impresiones',
    icon: Icons.print_outlined,
    category: 'Copias e impresiones',
    summary: 'Recibe archivos desde la app y cobra por página.',
    accentColor: 0xFF00897B,
    modes: {ServiceMode.inPerson},
    build: (pageId) => [
      ServiceOffering(
        id: _id('so', 'imp'),
        pageId: pageId,
        name: 'Impresión de documentos',
        description: 'Sube tus archivos y pasa a recogerlos ya impresos.',
        flow: ServiceFlow.order,
        pricing: PricingModel.perUnit,
        price: 0.05,
        unit: 'página',
        imageSeed: 65,
        fields: const [
          RequestField(
            id: 'f_files',
            label: 'Archivos a imprimir',
            type: FieldType.file,
            required: true,
            hint: 'PDF, Word, PowerPoint o imágenes',
          ),
          RequestField(
            id: 'f_copias',
            label: 'Copias',
            type: FieldType.number,
            required: true,
            isQuantity: true,
            hint: 'Número de copias de cada archivo',
          ),
          RequestField(
            id: 'f_color',
            label: 'Tipo de impresión',
            type: FieldType.choice,
            required: true,
            options: [FieldOption('Blanco y negro'), FieldOption('Color', 0.15)],
          ),
          RequestField(
            id: 'f_size',
            label: 'Tamaño de papel',
            type: FieldType.choice,
            options: [
              FieldOption('Carta'),
              FieldOption('Oficio', 0.02),
              FieldOption('A4'),
            ],
          ),
          RequestField(
            id: 'f_duplex',
            label: 'Doble cara',
            type: FieldType.toggle,
          ),
          _delivery,
        ],
      ),
    ],
  ),
  ServiceTemplate(
    id: 'gardening',
    name: 'Jardinería',
    icon: Icons.yard_outlined,
    category: 'Jardinería',
    summary: 'Mantenimiento y diseño de jardines con cotización.',
    accentColor: 0xFF2E7D32,
    modes: {ServiceMode.atClient},
    build: (pageId) => [
      ServiceOffering(
        id: _id('so', 'jard'),
        pageId: pageId,
        name: 'Mantenimiento de jardín',
        description: 'Corte de césped, poda y limpieza. Cotizamos según tamaño.',
        flow: ServiceFlow.quote,
        pricing: PricingModel.quote,
        imageSeed: 66,
        fields: const [
          RequestField(
            id: 'f_m2',
            label: 'Tamaño aproximado (m²)',
            type: FieldType.number,
            required: true,
          ),
          RequestField(
            id: 'f_trab',
            label: 'Trabajos que necesitas',
            type: FieldType.multiChoice,
            options: [
              FieldOption('Corte de césped'),
              FieldOption('Poda'),
              FieldOption('Fertilizado'),
              FieldOption('Limpieza de maleza'),
            ],
          ),
          RequestField(
            id: 'f_fotos',
            label: 'Fotos del jardín',
            type: FieldType.photo,
          ),
          RequestField(
            id: 'f_dir',
            label: 'Dirección',
            type: FieldType.address,
            required: true,
          ),
        ],
      ),
    ],
  ),
  ServiceTemplate(
    id: 'carwash',
    name: 'Carwash',
    icon: Icons.local_car_wash_outlined,
    category: 'Lavado de autos',
    summary: 'Lavados con cita y extras opcionales.',
    accentColor: 0xFF0277BD,
    modes: {ServiceMode.inPerson, ServiceMode.atClient},
    build: (pageId) => [
      ServiceOffering(
        id: _id('so', 'lavado'),
        pageId: pageId,
        name: 'Lavado completo',
        description: 'Exterior, interior y llantas.',
        flow: ServiceFlow.booking,
        pricing: PricingModel.from,
        price: 8,
        unit: 'lavado',
        durationMinutes: 60,
        imageSeed: 67,
        fields: const [
          RequestField(
            id: 'f_veh',
            label: 'Tipo de vehículo',
            type: FieldType.choice,
            required: true,
            options: [
              FieldOption('Moto'),
              FieldOption('Sedán', 2),
              FieldOption('SUV', 4),
              FieldOption('Pickup', 5),
            ],
          ),
          RequestField(
            id: 'f_extras',
            label: 'Extras',
            type: FieldType.multiChoice,
            options: [
              FieldOption('Encerado', 6),
              FieldOption('Aspirado profundo', 5),
              FieldOption('Lavado de motor', 8),
            ],
          ),
          RequestField(
            id: 'f_placa',
            label: 'Placa',
            type: FieldType.text,
          ),
        ],
      ),
    ],
  ),
  ServiceTemplate(
    id: 'blank',
    name: 'En blanco',
    icon: Icons.add_circle_outline,
    category: 'Otro',
    summary: 'Arma todo desde cero para cualquier otro giro.',
    accentColor: 0xFF1565C0,
    modes: {ServiceMode.inPerson},
    build: (pageId) => const [],
  ),
];

ServiceTemplate templateById(String id) =>
    kServiceTemplates.firstWhere((t) => t.id == id,
        orElse: () => kServiceTemplates.last);

/// Convierte los servicios de ejemplo en borradores con ids únicos.
List<ServiceOffering> draftsFromTemplate(ServiceTemplate t, String pageId) {
  var i = 0;
  return [
    for (final o in t.build(pageId))
      ServiceOffering(
        id: 'so_${DateTime.now().microsecondsSinceEpoch}_${i++}',
        pageId: pageId,
        name: o.name,
        description: o.description,
        flow: o.flow,
        pricing: o.pricing,
        price: o.price,
        unit: o.unit,
        durationMinutes: o.durationMinutes,
        fields: o.fields,
        status: ProductStatus.draft,
        imageSeed: o.imageSeed,
      ),
  ];
}

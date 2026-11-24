import type { FieldType, PaymentMethod, PricingModel, ServiceFlow, ServiceMode } from '../database/schema.js';
import type { FieldDefInput } from '../domain/form.js';

/**
 * Plantillas de arranque (portadas de los mocks, isy_mocks/lib/data/service_templates.dart).
 * Una plantilla = categoría + modalidades + color sugerido + servicios de ejemplo
 * (que se crean como BORRADOR) con su formulario. Todo es editable después.
 *
 * Viven en código (no en la base): no necesitan migración y el catálogo viaja con la versión
 * del servicio.
 */
export interface TemplateOffering {
  name: string;
  description: string;
  flow: ServiceFlow;
  pricing: PricingModel;
  price?: number;
  unit: string;
  durationMinutes?: number;
  fields: FieldDefInput[];
}

export interface ServiceTemplate {
  id: string;
  name: string;
  category: string;
  summary: string;
  accentColor: string;
  modes: ServiceMode[];
  paymentMethods: PaymentMethod[];
  offerings: TemplateOffering[];
}

const f = (
  label: string,
  type: FieldType,
  extra: Partial<Omit<FieldDefInput, 'label' | 'type'>> = {},
): FieldDefInput => ({ label, type, ...extra });

const opt = (label: string, extra = 0) => ({ label, extra });

export const SERVICE_TEMPLATES: ServiceTemplate[] = [
  {
    id: 'beauty',
    name: 'Belleza',
    category: 'Belleza y cuidado personal',
    summary: 'Cortes, manicure, maquillaje… con cita.',
    accentColor: '#AD1457',
    modes: ['in_person', 'at_client'],
    paymentMethods: ['cash', 'card'],
    offerings: [
      {
        name: 'Corte de cabello',
        description: 'Corte y peinado. Incluye lavado.',
        flow: 'booking',
        pricing: 'fixed',
        price: 8,
        unit: 'servicio',
        durationMinutes: 45,
        fields: [
          f('Estilo deseado', 'long_text', { hint: 'Cuéntanos cómo lo quieres' }),
          f('Foto de referencia', 'photo'),
        ],
      },
      {
        name: 'Manicure',
        description: 'Limpieza, forma y esmaltado.',
        flow: 'booking',
        pricing: 'from',
        price: 10,
        unit: 'servicio',
        durationMinutes: 60,
        fields: [
          f('Tipo de esmalte', 'choice', {
            options: [opt('Tradicional'), opt('Semipermanente', 5), opt('Acrílico', 12)],
          }),
        ],
      },
    ],
  },
  {
    id: 'plumbing',
    name: 'Plomería',
    category: 'Plomería y reparaciones',
    summary: 'Visitas y reparaciones a domicilio con cotización.',
    accentColor: '#1565C0',
    modes: ['at_client'],
    paymentMethods: ['cash', 'transfer'],
    offerings: [
      {
        name: 'Visita de diagnóstico',
        description: 'Revisamos el problema y te damos un diagnóstico.',
        flow: 'booking',
        pricing: 'fixed',
        price: 15,
        unit: 'visita',
        durationMinutes: 60,
        fields: [
          f('Describe el problema', 'long_text', { isRequired: true }),
          f('Dirección', 'address', { isRequired: true }),
        ],
      },
      {
        name: 'Reparación a cotizar',
        description: 'Fugas, drenajes, instalaciones. Te enviamos el precio.',
        flow: 'quote',
        pricing: 'quote',
        unit: 'servicio',
        fields: [
          f('Describe el problema', 'long_text', { isRequired: true }),
          f('Fotos del problema', 'photo'),
          f('Dirección', 'address', { isRequired: true }),
          f('Urgencia', 'choice', {
            isRequired: true,
            options: [opt('Hoy'), opt('Esta semana'), opt('Sin prisa')],
          }),
        ],
      },
    ],
  },
  {
    id: 'printing',
    name: 'Impresiones',
    category: 'Copias e impresiones',
    summary: 'Recibe archivos desde la app y cobra por página.',
    accentColor: '#00897B',
    modes: ['in_person'],
    paymentMethods: ['cash', 'card'],
    offerings: [
      {
        name: 'Impresión de documentos',
        description: 'Sube tus archivos y pasa a recogerlos ya impresos.',
        flow: 'order',
        pricing: 'per_unit',
        price: 0.05,
        unit: 'página',
        fields: [
          f('Archivos a imprimir', 'file', { isRequired: true, hint: 'PDF, Word, PowerPoint o imágenes' }),
          f('Copias', 'number', { isRequired: true, isQuantity: true, hint: 'Número de copias de cada archivo' }),
          f('Tipo de impresión', 'choice', {
            isRequired: true,
            options: [opt('Blanco y negro'), opt('Color', 0.15)],
          }),
          f('Tamaño de papel', 'choice', { options: [opt('Carta'), opt('Oficio', 0.02), opt('A4')] }),
          f('Doble cara', 'toggle'),
          f('Entrega', 'choice', {
            isRequired: true,
            options: [opt('Recoger en el local'), opt('Domicilio', 1)],
          }),
        ],
      },
    ],
  },
  {
    id: 'gardening',
    name: 'Jardinería',
    category: 'Jardinería',
    summary: 'Mantenimiento y diseño de jardines con cotización.',
    accentColor: '#2E7D32',
    modes: ['at_client'],
    paymentMethods: ['cash', 'transfer'],
    offerings: [
      {
        name: 'Mantenimiento de jardín',
        description: 'Corte de césped, poda y limpieza. Cotizamos según tamaño.',
        flow: 'quote',
        pricing: 'quote',
        unit: 'servicio',
        fields: [
          f('Tamaño aproximado (m²)', 'number', { isRequired: true }),
          f('Trabajos que necesitas', 'multi_choice', {
            options: [opt('Corte de césped'), opt('Poda'), opt('Fertilizado'), opt('Limpieza de maleza')],
          }),
          f('Fotos del jardín', 'photo'),
          f('Dirección', 'address', { isRequired: true }),
        ],
      },
    ],
  },
  {
    id: 'carwash',
    name: 'Carwash',
    category: 'Lavado de autos',
    summary: 'Lavados con cita y extras opcionales.',
    accentColor: '#0277BD',
    modes: ['in_person', 'at_client'],
    paymentMethods: ['cash', 'transfer'],
    offerings: [
      {
        name: 'Lavado completo',
        description: 'Exterior, interior y llantas.',
        flow: 'booking',
        pricing: 'from',
        price: 8,
        unit: 'lavado',
        durationMinutes: 60,
        fields: [
          f('Tipo de vehículo', 'choice', {
            isRequired: true,
            options: [opt('Moto'), opt('Sedán', 2), opt('SUV', 4), opt('Pickup', 5)],
          }),
          f('Extras', 'multi_choice', {
            options: [opt('Encerado', 6), opt('Aspirado profundo', 5), opt('Lavado de motor', 8)],
          }),
          f('Placa', 'text'),
        ],
      },
    ],
  },
  {
    id: 'blank',
    name: 'En blanco',
    category: 'Otro',
    summary: 'Arma todo desde cero para cualquier otro giro.',
    accentColor: '#1565C0',
    modes: ['in_person'],
    paymentMethods: ['cash'],
    offerings: [],
  },
];

export function findTemplate(id: string): ServiceTemplate | undefined {
  return SERVICE_TEMPLATES.find((t) => t.id === id);
}

/** Categorías sugeridas (presets). La categoría es texto libre; "Otro" sirve para giros no previstos. */
export const SERVICE_CATEGORIES = [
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

/** Unidades de cobro sugeridas. También es texto libre (máx. 24 caracteres). */
export const SERVICE_UNITS = ['servicio', 'hora', 'visita', 'sesión', 'persona', 'página', 'm²', 'lavado', 'kilómetro'];

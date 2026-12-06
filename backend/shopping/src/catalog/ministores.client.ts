import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { FulfillmentType, PaymentMethod } from '../database/schema.js';
import { toCents } from '../domain/money.js';

/** Lo que shopping necesita saber de una tienda (fuente: ministores). */
export interface StoreInfo {
  id: number;
  sellerProfileId: number;
  name: string;
  logoUrl: string | null;
  accentColor: string | null;
  /** draft | active | inactive | suspended */
  status: string;
  isOpen: boolean;
  deliveryOptions: FulfillmentType[];
  paymentMethods: PaymentMethod[];
}

/** Lo que shopping necesita saber de un producto (fuente: ministores). */
export interface ProductInfo {
  id: number;
  storeId: number;
  name: string;
  unitName: string | null;
  imageUrl: string | null;
  /** Precio que se cobra: la oferta si es válida (menor al precio), si no el precio. */
  priceCents: number;
  /** draft | published | archived */
  status: string;
  /** available | sold_out | made_to_order */
  stock: string;
}

const TIMEOUT_MS = 5000;
const FULFILLMENT: readonly string[] = ['pickup', 'delivery', 'shipping'];
const PAYMENTS: readonly string[] = ['cash', 'transfer', 'card'];

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const str = (v: unknown): string | null => (typeof v === 'string' && v.length > 0 ? v : null);
const num = (v: unknown): number | null => {
  const n = typeof v === 'number' ? v : typeof v === 'string' ? Number(v) : NaN;
  return Number.isFinite(n) ? n : null;
};

/**
 * Cliente HTTP de ministores por la RED INTERNA (no pasa por el gateway). Solo usa
 * lecturas que ministores expone sin identidad (`GET /stores/:id` y
 * `GET /stores/:id/products/:productId`).
 *
 * Es la fuente de verdad de precios, stock y estado: shopping nunca confía en lo que
 * mande la app. Si ministores no responde se devuelve 503 (no se vende "a ciegas").
 */
@Injectable()
export class MinistoresClient {
  private readonly logger = new Logger('MinistoresClient');
  private readonly baseUrl: string;

  constructor(config: ConfigService) {
    this.baseUrl = config.getOrThrow<string>('MINISTORES_URL');
  }

  /** Tienda viva o null si no existe / fue borrada. */
  async getStore(storeId: number, correlationId?: string): Promise<StoreInfo | null> {
    const body = await this.get(`/stores/${storeId}`, correlationId);
    if (!isRecord(body)) return null;
    const id = num(body.id);
    const seller = num(body.sellerProfileId);
    if (id === null || seller === null) {
      this.logger.error(`Respuesta inesperada de ministores para la tienda ${storeId}`);
      throw this.unavailable();
    }
    const list = (v: unknown, allowed: readonly string[]) =>
      Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string' && allowed.includes(x)) : [];
    return {
      id,
      sellerProfileId: seller,
      name: str(body.name) ?? `Tienda ${id}`,
      logoUrl: str(body.logoUrl),
      accentColor: str(body.accentColor),
      status: str(body.status) ?? 'inactive',
      isOpen: body.isOpen === true,
      deliveryOptions: list(body.delivery_options, FULFILLMENT) as FulfillmentType[],
      paymentMethods: list(body.payment_methods, PAYMENTS) as PaymentMethod[],
    };
  }

  /** Producto vivo de esa tienda o null si no existe / fue borrado. */
  async getProduct(storeId: number, productId: number, correlationId?: string): Promise<ProductInfo | null> {
    const body = await this.get(`/stores/${storeId}/products/${productId}`, correlationId);
    if (!isRecord(body)) return null;
    const id = num(body.id);
    const owner = num(body.storeId);
    const price = toCents(num(body.price));
    if (id === null || owner === null || price === null) {
      this.logger.error(`Respuesta inesperada de ministores para el producto ${productId}`);
      throw this.unavailable();
    }
    const offer = toCents(num(body.offerPrice));
    const effective = offer !== null && offer > 0 && offer < price ? offer : price;
    const unit = isRecord(body.unit) ? str(body.unit.name) : null;
    return {
      id,
      storeId: owner,
      name: str(body.name) ?? `Producto ${id}`,
      unitName: unit,
      imageUrl: str(body.imageUrl),
      priceCents: effective,
      status: str(body.status) ?? 'draft',
      stock: str(body.stock) ?? 'available',
    };
  }

  /** GET con timeout. 404 -> null; otro error o sin conexión -> 503. */
  private async get(path: string, correlationId?: string): Promise<unknown> {
    let res: Response;
    try {
      res = await fetch(`${this.baseUrl}${path}`, {
        headers: { accept: 'application/json', ...(correlationId ? { 'x-correlation-id': correlationId } : {}) },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch (err) {
      this.logger.error(`ministores no responde (${path}): ${err instanceof Error ? err.message : String(err)}`);
      throw this.unavailable();
    }
    if (res.status === 404 || res.status === 400) return null;
    if (!res.ok) {
      this.logger.error(`ministores respondió ${res.status} en ${path}`);
      throw this.unavailable();
    }
    try {
      return await res.json();
    } catch {
      throw this.unavailable();
    }
  }

  private unavailable() {
    return new ServiceUnavailableException(
      'No se pudo verificar la tienda o sus productos en este momento. Inténtalo de nuevo.',
    );
  }
}

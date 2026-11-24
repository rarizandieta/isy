import { createHash } from 'node:crypto';
import { BadRequestException, UnsupportedMediaTypeException } from '@nestjs/common';

/**
 * Imágenes de identidad de una página (logo y portada). Llegan como data URI base64 dentro
 * del JSON de la página (mismo contrato que las Mini Tiendas: `logoImageBase64` /
 * `coverImageBase64`) y se guardan como BLOB.
 *
 * A diferencia de ministores, aquí el tipo se decide por la FIRMA del archivo (magic bytes),
 * no por el `data:image/...` que declare el cliente, y solo se aceptan formatos que la app
 * puede mostrar y que no ejecutan nada (nada de SVG/HTML).
 */

/** Tamaño máximo de una imagen ya decodificada (igual que Mini Tiendas). */
export const MAX_PAGE_IMAGE_BYTES = 3 * 1024 * 1024;

/** Largo máximo del texto base64 que acepta el DTO (3 MB en base64 ≈ 4 MB + prefijo data URI). */
export const MAX_PAGE_IMAGE_BASE64_CHARS = 4_400_000;

export type PageImageKind = 'logo' | 'cover';

export interface DecodedImage {
  mimeType: string;
  sizeBytes: number;
  sha256: string;
  data: Buffer;
}

const starts = (b: Buffer, sig: number[]) => sig.every((v, i) => b[i] === v);
const ascii = (b: Buffer, offset: number, text: string) =>
  b.subarray(offset, offset + text.length).toString('latin1') === text;

/** MIME real según la firma, o null si no es un formato de imagen permitido. */
export function sniffImageMime(b: Buffer): string | null {
  if (starts(b, [0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (starts(b, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) return 'image/png';
  if (b.length >= 12 && ascii(b, 0, 'RIFF') && ascii(b, 8, 'WEBP')) return 'image/webp';
  return null;
}

/**
 * Decodifica un data URI (`data:image/jpeg;base64,xxx`) o base64 puro. Devuelve null si viene
 * vacío (el llamador decide si eso significa "quitar la imagen"). 400/415 si no es válida.
 */
export function decodePageImage(input: string | null | undefined): DecodedImage | null {
  if (input === undefined || input === null) return null;
  const trimmed = input.trim();
  if (trimmed.length === 0) return null;

  let base64 = trimmed;
  const match = /^data:([^;,]+);base64,(.*)$/s.exec(trimmed);
  if (match) {
    if (!match[1].toLowerCase().startsWith('image/')) {
      throw new UnsupportedMediaTypeException('Solo se permiten imágenes.');
    }
    base64 = match[2];
  }
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(base64)) {
    throw new BadRequestException('La imagen no es un base64 válido.');
  }

  const data = Buffer.from(base64, 'base64');
  if (data.length === 0) throw new BadRequestException('La imagen está vacía.');
  if (data.length > MAX_PAGE_IMAGE_BYTES) {
    throw new BadRequestException('La imagen supera el máximo permitido (3 MB).');
  }
  const mimeType = sniffImageMime(data);
  if (!mimeType) {
    throw new UnsupportedMediaTypeException('Formato de imagen no permitido. Usa JPG, PNG o WebP.');
  }
  return { mimeType, sizeBytes: data.length, sha256: createHash('sha256').update(data).digest('hex'), data };
}

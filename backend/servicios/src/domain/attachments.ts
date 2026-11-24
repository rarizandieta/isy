import { createHash } from 'node:crypto';
import { BadRequestException, UnsupportedMediaTypeException } from '@nestjs/common';

/**
 * Validación de archivos adjuntos. Se guardan como BLOB en la base, así que cada
 * archivo se revisa ANTES de aceptarlo:
 *  - la extensión debe estar en la lista permitida (no se aceptan ejecutables, scripts, SVG/HTML…);
 *  - el contenido debe coincidir con esa extensión (firma "magic bytes"), no se confía en el
 *    Content-Type que manda el cliente;
 *  - el tipo MIME que se guarda lo decide el servidor, no el cliente.
 */

const starts = (b: Buffer, sig: number[], offset = 0) => sig.every((v, i) => b[offset + i] === v);
const ascii = (b: Buffer, offset: number, text: string) => b.subarray(offset, offset + text.length).toString('latin1') === text;

const isPdf = (b: Buffer) => starts(b, [0x25, 0x50, 0x44, 0x46, 0x2d]);
const isPng = (b: Buffer) => starts(b, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const isJpeg = (b: Buffer) => starts(b, [0xff, 0xd8, 0xff]);
const isGif = (b: Buffer) => starts(b, [0x47, 0x49, 0x46, 0x38]);
const isWebp = (b: Buffer) => ascii(b, 0, 'RIFF') && ascii(b, 8, 'WEBP');
const isHeic = (b: Buffer) => ascii(b, 4, 'ftyp');
const isZip = (b: Buffer) => starts(b, [0x50, 0x4b, 0x03, 0x04]);
const isOle = (b: Buffer) => starts(b, [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]);
/** Texto plano: sin bytes NUL en el inicio (descarta binarios disfrazados de .txt). */
const isText = (b: Buffer) => !b.subarray(0, 8000).includes(0);

interface AllowedType {
  mime: string;
  kind: 'image' | 'document';
  /** ¿Se puede mostrar inline en el navegador/app? (nunca SVG/HTML). */
  inline: boolean;
  matches: (b: Buffer) => boolean;
}

const DOCX = 'application/vnd.openxmlformats-officedocument';
const ALLOWED: Record<string, AllowedType> = {
  pdf: { mime: 'application/pdf', kind: 'document', inline: false, matches: isPdf },
  png: { mime: 'image/png', kind: 'image', inline: true, matches: isPng },
  jpg: { mime: 'image/jpeg', kind: 'image', inline: true, matches: isJpeg },
  jpeg: { mime: 'image/jpeg', kind: 'image', inline: true, matches: isJpeg },
  gif: { mime: 'image/gif', kind: 'image', inline: true, matches: isGif },
  webp: { mime: 'image/webp', kind: 'image', inline: true, matches: isWebp },
  heic: { mime: 'image/heic', kind: 'image', inline: false, matches: isHeic },
  heif: { mime: 'image/heif', kind: 'image', inline: false, matches: isHeic },
  txt: { mime: 'text/plain', kind: 'document', inline: false, matches: isText },
  csv: { mime: 'text/csv', kind: 'document', inline: false, matches: isText },
  doc: { mime: 'application/msword', kind: 'document', inline: false, matches: isOle },
  docx: { mime: `${DOCX}.wordprocessingml.document`, kind: 'document', inline: false, matches: isZip },
  xls: { mime: 'application/vnd.ms-excel', kind: 'document', inline: false, matches: isOle },
  xlsx: { mime: `${DOCX}.spreadsheetml.sheet`, kind: 'document', inline: false, matches: isZip },
  ppt: { mime: 'application/vnd.ms-powerpoint', kind: 'document', inline: false, matches: isOle },
  pptx: { mime: `${DOCX}.presentationml.presentation`, kind: 'document', inline: false, matches: isZip },
  odt: { mime: 'application/vnd.oasis.opendocument.text', kind: 'document', inline: false, matches: isZip },
  ods: { mime: 'application/vnd.oasis.opendocument.spreadsheet', kind: 'document', inline: false, matches: isZip },
};

export const ALLOWED_EXTENSIONS = Object.keys(ALLOWED);

export interface ValidatedFile {
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  sha256: string;
  data: Buffer;
}

/**
 * Nombre seguro para guardar y mostrar: sin rutas, sin caracteres de control ni
 * separadores. multer entrega el nombre decodificado como latin1; si los bytes forman
 * UTF-8 válido se re-decodifica ("cafÃ©.pdf" → "café.pdf").
 */
export function sanitizeFileName(original: string): string {
  const utf8 = Buffer.from(original, 'latin1').toString('utf8');
  const decoded = utf8.includes('\uFFFD') ? original : utf8;
  const base = decoded.split(/[\\/]/).pop() ?? '';
  const clean = base
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u001f\u007f<>:"|?*]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/^\.+/, '');
  if (!clean) return 'archivo';
  if (clean.length <= 200) return clean;
  const dot = clean.lastIndexOf('.');
  const ext = dot > 0 ? clean.slice(dot) : '';
  return clean.slice(0, 200 - ext.length) + ext;
}

/** Extensión en minúsculas (sin punto) o ''. */
function extensionOf(name: string): string {
  const dot = name.lastIndexOf('.');
  return dot > 0 && dot < name.length - 1 ? name.slice(dot + 1).toLowerCase() : '';
}

/** ¿Este tipo de campo (`file` / `photo`) acepta este archivo? Lanza 400/415 si no. */
export function validateUpload(
  file: Pick<Express.Multer.File, 'originalname' | 'buffer' | 'size'>,
  opts: { imagesOnly: boolean; fieldLabel: string },
): ValidatedFile {
  const fileName = sanitizeFileName(file.originalname);
  if (!file.buffer || file.buffer.length === 0) {
    throw new BadRequestException(`El archivo "${fileName}" está vacío.`);
  }
  const ext = extensionOf(fileName);
  const type = ALLOWED[ext];
  if (!type) {
    throw new UnsupportedMediaTypeException(
      `"${fileName}": tipo de archivo no permitido. Formatos aceptados: ${ALLOWED_EXTENSIONS.join(', ')}.`,
    );
  }
  if (opts.imagesOnly && type.kind !== 'image') {
    throw new UnsupportedMediaTypeException(`"${fileName}": el campo "${opts.fieldLabel}" solo acepta imágenes.`);
  }
  if (!type.matches(file.buffer)) {
    throw new UnsupportedMediaTypeException(
      `"${fileName}": el contenido no corresponde a un archivo .${ext} válido.`,
    );
  }
  return {
    fileName,
    mimeType: type.mime,
    sizeBytes: file.buffer.length,
    sha256: createHash('sha256').update(file.buffer).digest('hex'),
    data: file.buffer,
  };
}

/** ¿Se puede mostrar inline este MIME? Solo imágenes de formatos seguros. */
export function isInlineSafe(mimeType: string): boolean {
  return Object.values(ALLOWED).some((t) => t.mime === mimeType && t.inline);
}

/** Cabecera Content-Disposition con nombre ASCII de respaldo + filename* UTF-8 (RFC 5987). */
export function contentDisposition(fileName: string, inline: boolean): string {
  const ascii = fileName.replace(/[^\x20-\x7e]/g, '_').replace(/["\\]/g, '_');
  const encoded = encodeURIComponent(fileName).replace(/['()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`);
  return `${inline ? 'inline' : 'attachment'}; filename="${ascii}"; filename*=UTF-8''${encoded}`;
}

import { BadRequestException } from '@nestjs/common';
import type { FieldOptionJson, FieldType } from '../database/schema.js';
import { type ValidatedFile, validateUpload } from './attachments.js';

/* -------------------------------------------------------------------------- */
/* Definición del formulario (lo que configura el proveedor)                   */
/* -------------------------------------------------------------------------- */

export interface FieldDefInput {
  id?: number;
  label: string;
  type: FieldType;
  isRequired?: boolean;
  hint?: string | null;
  options?: { label: string; extra?: number }[];
  isQuantity?: boolean;
}

export const MAX_FIELDS_PER_OFFERING = 30;
export const MAX_OPTIONS_PER_FIELD = 30;

const OPTION_TYPES: FieldType[] = ['choice', 'multi_choice'];

/** Reglas semánticas del formulario (las de forma las valida el DTO). */
export function validateFieldDefs(fields: FieldDefInput[]): void {
  if (fields.length > MAX_FIELDS_PER_OFFERING) {
    throw new BadRequestException(`Un servicio admite hasta ${MAX_FIELDS_PER_OFFERING} campos.`);
  }
  let quantities = 0;
  const labels = new Set<string>();
  for (const f of fields) {
    const key = f.label.trim().toLowerCase();
    if (labels.has(key)) throw new BadRequestException(`El campo "${f.label}" está repetido.`);
    labels.add(key);

    if (OPTION_TYPES.includes(f.type)) {
      const opts = f.options ?? [];
      if (opts.length < 2) throw new BadRequestException(`El campo "${f.label}" necesita al menos 2 opciones.`);
      if (opts.length > MAX_OPTIONS_PER_FIELD) {
        throw new BadRequestException(`El campo "${f.label}" admite hasta ${MAX_OPTIONS_PER_FIELD} opciones.`);
      }
      const seen = new Set<string>();
      for (const o of opts) {
        const k = o.label.trim().toLowerCase();
        if (seen.has(k)) throw new BadRequestException(`El campo "${f.label}" repite la opción "${o.label}".`);
        seen.add(k);
      }
    } else if (f.options && f.options.length > 0) {
      throw new BadRequestException(`El campo "${f.label}" (${f.type}) no admite opciones.`);
    }

    if (f.isQuantity) {
      if (f.type !== 'number') throw new BadRequestException(`Solo un campo numérico puede ser la cantidad ("${f.label}").`);
      quantities++;
    }
  }
  if (quantities > 1) throw new BadRequestException('Solo un campo por servicio puede ser la cantidad.');
}

/** Opciones normalizadas para guardar (extra ≥ 0, 2 decimales). */
export function normalizeOptions(f: FieldDefInput): FieldOptionJson[] {
  if (!OPTION_TYPES.includes(f.type)) return [];
  return (f.options ?? []).map((o) => ({
    label: o.label.trim(),
    extra: Math.round(((o.extra ?? 0) + Number.EPSILON) * 100) / 100,
  }));
}

/* -------------------------------------------------------------------------- */
/* Respuestas del cliente                                                      */
/* -------------------------------------------------------------------------- */

export interface FieldDef {
  id: number;
  label: string;
  type: FieldType;
  isRequired: boolean;
  options: FieldOptionJson[];
  isQuantity: boolean;
  position: number;
}

export interface AnswerInput {
  fieldId: number;
  value?: string;
  values?: string[];
}

export interface NormalizedAnswer {
  fieldId: number;
  label: string;
  type: FieldType;
  /** Respuesta serializada; nula en campos de archivos. */
  value: string | null;
  position: number;
  files: ValidatedFile[];
}

export interface FormResult {
  answers: NormalizedAnswer[];
  /** Valor del campo de cantidad (1 si no hay). */
  quantity: number;
  /** Suma de los extras de las opciones elegidas (por unidad). */
  extrasPerUnit: number;
  fileCount: number;
  totalBytes: number;
}

const TEXT_MAX: Partial<Record<FieldType, number>> = { text: 200, address: 300, long_text: 2000 };
const MAX_QUANTITY = 100_000;

/** Fecha YYYY-MM-DD real (rechaza 2026-02-30). */
function isValidDate(s: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

const isBlank = (s: string | undefined) => s === undefined || s.trim().length === 0;

/**
 * Valida las respuestas contra la definición ACTUAL del formulario y calcula cantidad,
 * extras y archivos. Las reglas las define el proveedor (obligatorios, opciones, tipos);
 * el cliente no puede saltárselas.
 *
 * `filesByField`: archivos subidos agrupados por id de campo (el nombre de la parte
 * multipart es el id del campo).
 */
export function normalizeAnswers(
  fields: FieldDef[],
  answers: AnswerInput[],
  filesByField: Map<number, Express.Multer.File[]>,
): FormResult {
  const byId = new Map(fields.map((f) => [f.id, f]));

  const given = new Map<number, AnswerInput>();
  for (const a of answers) {
    if (!byId.has(a.fieldId)) throw new BadRequestException(`El campo ${a.fieldId} no existe en este servicio.`);
    if (given.has(a.fieldId)) throw new BadRequestException(`El campo ${a.fieldId} se respondió más de una vez.`);
    given.set(a.fieldId, a);
  }
  for (const fieldId of filesByField.keys()) {
    const f = byId.get(fieldId);
    if (!f || (f.type !== 'file' && f.type !== 'photo')) {
      throw new BadRequestException(`El campo ${fieldId} no admite archivos.`);
    }
  }

  const out: NormalizedAnswer[] = [];
  let quantity = 1;
  let extrasPerUnit = 0;
  let fileCount = 0;
  let totalBytes = 0;

  const ordered = [...fields].sort((a, b) => a.position - b.position || a.id - b.id);
  for (const f of ordered) {
    const a = given.get(f.id);
    const required = f.isRequired;
    const missing = () => new BadRequestException(`Completa el campo obligatorio "${f.label}".`);
    const push = (value: string | null, files: ValidatedFile[] = []) =>
      out.push({ fieldId: f.id, label: f.label, type: f.type, value, position: f.position, files });

    switch (f.type) {
      case 'text':
      case 'long_text':
      case 'address': {
        const v = a?.value?.trim();
        if (isBlank(v)) {
          if (required) throw missing();
          break;
        }
        const max = TEXT_MAX[f.type] ?? 200;
        if ((v as string).length > max) throw new BadRequestException(`"${f.label}" admite hasta ${max} caracteres.`);
        push(v as string);
        break;
      }
      case 'number': {
        const raw = a?.value?.trim();
        if (isBlank(raw)) {
          if (required) throw missing();
          break;
        }
        const n = Number(raw);
        if (!Number.isFinite(n) || Math.abs(n) > 1e9) throw new BadRequestException(`"${f.label}" debe ser un número válido.`);
        if (f.isQuantity) {
          if (!Number.isInteger(n) || n < 1 || n > MAX_QUANTITY) {
            throw new BadRequestException(`"${f.label}" debe ser un entero entre 1 y ${MAX_QUANTITY}.`);
          }
          quantity = n;
        }
        push(String(n));
        break;
      }
      case 'choice': {
        const v = a?.value?.trim();
        if (isBlank(v)) {
          if (required) throw missing();
          break;
        }
        const opt = f.options.find((o) => o.label === v);
        if (!opt) throw new BadRequestException(`"${v}" no es una opción válida de "${f.label}".`);
        extrasPerUnit += opt.extra;
        push(opt.label);
        break;
      }
      case 'multi_choice': {
        const vs = [...new Set((a?.values ?? []).map((x) => x.trim()).filter(Boolean))];
        if (vs.length === 0) {
          if (required) throw missing();
          break;
        }
        for (const v of vs) {
          const opt = f.options.find((o) => o.label === v);
          if (!opt) throw new BadRequestException(`"${v}" no es una opción válida de "${f.label}".`);
          extrasPerUnit += opt.extra;
        }
        push(vs.join(', '));
        break;
      }
      case 'toggle': {
        const v = a?.value?.trim().toLowerCase();
        if (v !== undefined && v !== '' && v !== 'true' && v !== 'false') {
          throw new BadRequestException(`"${f.label}" debe ser true o false.`);
        }
        push(v === 'true' ? 'true' : 'false');
        break;
      }
      case 'date': {
        const v = a?.value?.trim();
        if (isBlank(v)) {
          if (required) throw missing();
          break;
        }
        if (!isValidDate(v as string)) throw new BadRequestException(`"${f.label}" debe ser una fecha YYYY-MM-DD válida.`);
        push(v as string);
        break;
      }
      case 'time': {
        const v = a?.value?.trim();
        if (isBlank(v)) {
          if (required) throw missing();
          break;
        }
        if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(v as string)) throw new BadRequestException(`"${f.label}" debe ser una hora HH:mm.`);
        push(v as string);
        break;
      }
      case 'file':
      case 'photo': {
        const uploaded = filesByField.get(f.id) ?? [];
        if (uploaded.length === 0) {
          if (required) throw new BadRequestException(`Adjunta al menos un archivo en "${f.label}".`);
          break;
        }
        const files = uploaded.map((u) => validateUpload(u, { imagesOnly: f.type === 'photo', fieldLabel: f.label }));
        fileCount += files.length;
        totalBytes += files.reduce((s, x) => s + x.sizeBytes, 0);
        push(null, files);
        break;
      }
    }
  }

  return { answers: out, quantity, extrasPerUnit, fileCount, totalBytes };
}

const MAX_WORDS = 8;
const MAX_LENGTH = 100;

/** Minúsculas y sin acentos: "Café" -> "cafe". Debe equivaler a [normalizedSql]. */
const normalize = (text: string): string =>
  text
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();

/** Palabras de la búsqueda, normalizadas y sin repetir. */
export function searchWords(query: string | undefined): string[] {
  const words = normalize((query ?? '').slice(0, MAX_LENGTH).replaceAll('\0', ' '))
    .split(/\s+/)
    .filter((word) => word.length > 0);
  return [...new Set(words)].slice(0, MAX_WORDS);
}

/** Expresión SQL equivalente a [normalize]. `expression` nunca lleva texto del usuario. */
export const normalizedSql = (expression: string): string =>
  `lower(regexp_replace(normalize(${expression}, NFD), '[\\u0300-\\u036f]', '', 'g'))`;

/** Patrón LIKE "contiene"; los comodines que escriba el usuario se buscan tal cual. */
export const containsPattern = (word: string): string =>
  `%${word.replace(/[\\%_]/g, '\\$&')}%`;

import { containsPattern, searchWords } from './feed-search.js';

describe('feed-search', () => {
  it('separa palabras, quita acentos y mayúsculas, y no repite', () => {
    expect(searchWords('  Café  ORGÁNICO café Ñame ')).toEqual(['cafe', 'organico', 'name']);
  });

  it('sin texto no hay palabras', () => {
    expect(searchWords(undefined)).toEqual([]);
    expect(searchWords('   ')).toEqual([]);
  });

  it('escapa los comodines de LIKE', () => {
    expect(containsPattern('50%_a\\b')).toBe('%50\\%\\_a\\\\b%');
  });
});

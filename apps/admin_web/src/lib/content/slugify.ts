/**
 * Vietnamese diacritic → base Latin, for suggesting ids from display titles
 * (`Hồng Bàng` → `hong-bang`). Same table as apps/admin's `slug.dart`, so ids
 * suggested by the new CMS match the old one's.
 */
const DIACRITICS: Record<string, string> = {};
const groups: Array<[string, string]> = [
  ['a', 'àáảãạăằắẳẵặâầấẩẫậ'],
  ['e', 'èéẻẽẹêềếểễệ'],
  ['i', 'ìíỉĩị'],
  ['o', 'òóỏõọôồốổỗộơờớởỡợ'],
  ['u', 'ùúủũụưừứửữự'],
  ['y', 'ỳýỷỹỵ'],
  ['d', 'đ'],
];
for (const [base, chars] of groups) for (const ch of chars) DIACRITICS[ch] = base;

export function stripDiacritics(input: string): string {
  let out = '';
  for (const ch of input.toLowerCase()) out += DIACRITICS[ch] ?? ch;
  return out;
}

/** `Hồng Bàng – Âu Lạc` → `hong-bang-au-lac`. Only a suggestion: the admin can edit it. */
export function slugify(input: string): string {
  return stripDiacritics(input)
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

/** Folds case and Vietnamese diacritics for search (keeps spaces). */
export function searchKey(input: string): string {
  return stripDiacritics(input).normalize('NFD').replace(/[̀-ͯ]/g, '');
}

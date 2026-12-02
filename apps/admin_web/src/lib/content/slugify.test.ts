import { describe, expect, it } from 'vitest';

import { searchKey, slugify, stripDiacritics } from './slugify';

describe('slugify', () => {
  it.each([
    ['Hồng Bàng', 'hong-bang'],
    ['Hồng Bàng – Âu Lạc', 'hong-bang-au-lac'],
    ['Đinh Tiên Hoàng', 'dinh-tien-hoang'],
    ['  Lý Thái Tổ!! ', 'ly-thai-to'],
    ['Trận Bạch Đằng (938)', 'tran-bach-dang-938'],
    ['Ỷ Lan, Ỳ Ý', 'y-lan-y-y'],
    ['---', ''],
  ])('%s → %s', (input, out) => {
    expect(slugify(input)).toBe(out);
  });

  it('maps every vowel family', () => {
    expect(stripDiacritics('àáảãạăằắẳẵặâầấẩẫậ')).toBe('a'.repeat(17));
    expect(stripDiacritics('èéẻẽẹêềếểễệ')).toBe('e'.repeat(11));
    expect(stripDiacritics('ìíỉĩị')).toBe('iiiii');
    expect(stripDiacritics('òóỏõọôồốổỗộơờớởỡợ')).toBe('o'.repeat(17));
    expect(stripDiacritics('ùúủũụưừứửữự')).toBe('u'.repeat(11));
    expect(stripDiacritics('ỳýỷỹỵđ')).toBe('yyyyyd');
  });

  it('searchKey folds case and decomposed marks', () => {
    expect(searchKey('HỒNG BÀNG')).toBe('hong bang');
    expect(searchKey('Hồng')).toBe('hong');
  });
});

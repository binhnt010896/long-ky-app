import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Canonical spelling of a raw name: Unicode NFC (OSM has some names in
/// decomposed form) and the Vietnamese Đ/đ (U+0110/U+0111) in place of the
/// look-alike Icelandic Ð/ð (U+00D0/U+00F0) that some OSM editors type —
/// e.g. OSM's HCMC `Ðồng Khởi`. Without this, such streets silently fail to
/// match, and their segments drop out of a street's geometry.
String canonicalSpelling(String raw) =>
    unorm.nfc(raw).replaceAll('\u00D0', '\u0110').replaceAll('\u00F0', '\u0111');

/// Prefixes OSM street names carry that carry no identity ("Đường Lê Lợi",
/// "Phố Huế"). Compared after case folding, longest first.
const _prefixes = <String>[
  'đại lộ',
  'đường',
  'phố',
  'quốc lộ',
  'hẻm',
];

/// Honorifics that appear in our people names but never on a street sign
/// ("Đại tướng Võ Nguyên Giáp" → the street is "Võ Nguyên Giáp").
const _titles = <String>[
  'đại tướng',
  'thượng tướng',
  'trung tướng',
  'chủ tịch',
  'thái sư',
  'quốc công',
  'hưng đạo đại vương',
  'thái úy',
  'đại vương',
  'thánh',
  'vua',
  'hoàng đế',
  'đức thánh',
];

/// Folds a street (or person/era/event) name to the key used for matching:
/// lower-cased, whitespace collapsed, punctuation-light, and — for street
/// names — without a leading "Đường / Phố / Đại lộ".
///
/// Diacritics are deliberately kept: Vietnamese names differ by them
/// ("Lý Thường Kiệt" vs "Lý Thường Kiết"), and OSM names are NFC.
String normalizeName(String raw, {bool stripStreetPrefix = false}) {
  var s = canonicalSpelling(raw)
      .toLowerCase()
      .replaceAll(RegExp(r'[–—\-–—]'), ' ')
      .replaceAll(RegExp(r'[.,;:()"“”]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  s = _spellDates(s);
  if (stripStreetPrefix) {
    for (final p in _prefixes) {
      if (s.startsWith('$p ')) {
        s = s.substring(p.length + 1).trim();
        break;
      }
    }
  }
  return s;
}

const _units = <String>[
  '', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín', 'mười',
];

/// Vietnamese words for 1–31 ("21" → "hai mươi mốt", "15" → "mười lăm").
String? _numberWords(int n) {
  if (n < 1 || n > 31) return null;
  if (n <= 10) return _units[n];
  final tens = n ~/ 10, unit = n % 10;
  final head = tens == 1 ? 'mười' : '${_units[tens]} mươi';
  if (unit == 0) return head;
  final tail = unit == 5
      ? 'lăm'
      : unit == 1 && tens > 1
          ? 'mốt'
          : _units[unit];
  return '$head $tail';
}

/// Spells out the numbers of a date name, which OSM writes either way
/// ("Đường 3 Tháng 2" / "Ba Tháng Hai", "Cách Mạng Tháng 8" / "… Tháng Tám").
/// Month 4 is "tư" ("Ba Mươi Tháng Tư"). Input is already lower-cased.
String _spellDates(String s) => s
    .replaceAllMapped(RegExp(r'(^| )(\d{1,2}) tháng(?= |$)'), (m) {
      final w = _numberWords(int.parse(m[2]!));
      return w == null ? m[0]! : '${m[1]}$w tháng';
    })
    .replaceAllMapped(RegExp(r'(^| )tháng (\d{1,2})(?= |$)'), (m) {
      final n = int.parse(m[2]!);
      final w = n == 4 ? 'tư' : n <= 12 ? _numberWords(n) : null;
      return w == null ? m[0]! : '${m[1]}tháng $w';
    });

/// The street-sign spellings a person's display name can take: split on "·"
/// ("Nguyễn Huệ · Quang Trung" → both), then drop a leading [_titles] entry.
List<String> personNameVariants(String displayName) {
  final out = <String>{};
  for (final part in displayName.split('·')) {
    var n = normalizeName(part);
    for (final t in _titles) {
      if (n.startsWith('$t ')) {
        n = n.substring(t.length + 1).trim();
        break;
      }
    }
    if (n.isNotEmpty) out.add(n);
  }
  return out.toList();
}

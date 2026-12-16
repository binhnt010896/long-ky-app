/// How units look and where they stand. Everything visual that the rules
/// engine doesn't know about lives here.
library;

import 'dart:math';
import 'dart:ui';

import 'package:battle_engine/battle_engine.dart';
import 'package:flame/components.dart';

/// Logical resolution. Sprites are drawn at 1× in this space; on a 1080p
/// screen it scales by exactly 2.
const worldWidth = 960.0;
const worldHeight = 540.0;

/// Centre of a troop's feet for a slot. The player stands on the left,
/// facing right.
Vector2 homeFor(Side side, Slot slot) {
  final (x, y) = switch ((slot.row, slot.index)) {
    (FormationRow.front, 0) => (322.0, 300.0),
    (FormationRow.front, _) => (338.0, 376.0),
    (FormationRow.back, 0) => (166.0, 278.0),
    (FormationRow.back, 1) => (146.0, 346.0),
    (FormationRow.back, _) => (172.0, 414.0),
  };
  return Vector2(side == Side.player ? x : worldWidth - x, y);
}

/// A sprite set: an idle frame and four attack frames, with the feet at
/// [feetX] of the frame width (set by the sprite cutter).
class SpriteSet {
  const SpriteSet(this.folder, this.feetX, this.frameSize);
  final String folder;
  final double feetX;
  final Vector2 frameSize;

  String frame(int i) => 'sprites/$folder/frame-$i.png';
}

/// Heroes are drawn bigger than their soldiers.
final heroFoot = SpriteSet('hero-foot', 0.35, Vector2(144, 72));
final heroMounted = SpriteSet('hero-mounted', 0.45, Vector2(176, 96));
final soldierFoot = SpriteSet('soldier-foot', 0.35, Vector2(96, 48));
final soldierMounted = SpriteSet('soldier-mounted', 0.45, Vector2(128, 64));

/// Generic soldiers with their own sheets: the Trần army and the Nguyên
/// army on foot. Other troops still use the recoloured hero sprites above.
final tranSoldierFoot = SpriteSet('soldier-tran-foot', 0.38, Vector2(96, 48));
final nguyenSoldierFoot = SpriteSet(
  'soldier-nguyen-foot',
  0.38,
  Vector2(96, 48),
);
final nguyenSoldierMounted = SpriteSet(
  'soldier-nguyen-mounted',
  0.45,
  Vector2(128, 64),
);

/// The first enemy general with his own sheet.
final oMaNhiFoot = SpriteSet('hero-o-ma-nhi', 0.35, Vector2(144, 72));

final allSpriteSets = [
  heroFoot,
  heroMounted,
  soldierFoot,
  soldierMounted,
  tranSoldierFoot,
  nguyenSoldierFoot,
  nguyenSoldierMounted,
  oMaNhiFoot,
];

/// Sprite for a unit's soldiers.
SpriteSet soldierSetFor(Unit u) {
  if (isMounted(u)) {
    return u.side == Side.player ? soldierMounted : nguyenSoldierMounted;
  }
  if (u.side == Side.player) return tranSoldierFoot;
  // Enemy officers (Thuật sĩ) have no sheet of their own yet.
  return u.binhChung == BinhChung.thuatSi ? soldierFoot : nguyenSoldierFoot;
}

bool isMounted(Unit u) => u.binhChung == BinhChung.kyBinh;

/// One figure in a troop: where it stands relative to the troop's feet
/// centre (x towards the enemy), and whether it's the hero.
class FigureSpot {
  const FigureSpot(this.dx, this.dy, {this.hero = false});
  final double dx;
  final double dy;
  final bool hero;
}

/// The figures that make up a unit. Soldiers come first, in the order they
/// fall as the troop loses HP; the hero (if any) stands at the front.
List<FigureSpot> troopLayout(Unit u) {
  final mounted = isMounted(u);
  if (u.def.isHero) {
    return mounted
        ? const [
            FigureSpot(-40, -12),
            FigureSpot(-46, 12),
            FigureSpot(22, 4, hero: true),
          ]
        : const [
            FigureSpot(-34, -2),
            FigureSpot(-14, -14),
            FigureSpot(-16, 12),
            FigureSpot(18, 4, hero: true),
          ];
  }
  if (u.binhChung == BinhChung.thuatSi) {
    return const [FigureSpot(-18, -10), FigureSpot(-12, 12), FigureSpot(12, 0)];
  }
  return mounted
      ? const [FigureSpot(-34, -12), FigureSpot(-28, 12), FigureSpot(18, 0)]
      : const [
          FigureSpot(-30, 0),
          FigureSpot(-8, -12),
          FigureSpot(-4, 12),
          FigureSpot(18, 0),
        ];
}

/// Trần Hưng Đạo (on foot), Trần Quốc Toản (mounted) and Ô Mã Nhi (on foot)
/// have their own sprites. Everyone else borrows one of the two, recoloured, until their
/// sheets are generated.
bool hasOwnSprite(Unit u) =>
    (u.def.id == 'tran-hung-dao' && !isMounted(u)) ||
    (u.def.id == 'tran-quoc-toan' && isMounted(u)) ||
    (u.def.id == 'o-ma-nhi' && !isMounted(u));

/// The sprite set for a unit's hero figure.
SpriteSet heroSetFor(Unit u) {
  if (u.def.id == 'o-ma-nhi' && !isMounted(u)) return oMaNhiFoot;
  return isMounted(u) ? heroMounted : heroFoot;
}

/// Colour filter for a hero figure; null keeps the sprite as drawn.
ColorFilter? heroFilter(Unit u) {
  if (hasOwnSprite(u)) return null;
  final tint = switch (u.def.id) {
    'tran-quoc-toan' => const Color(0xFFFFE0C8),
    'tran-khanh-du' => const Color(0xFFC8DCFF),
    'tran-nhan-tong' => const Color(0xFFFFF0A8),
    'tran-quang-khai' => const Color(0xFFCFFFD2),
    'tran-nhat-duat' => const Color(0xFFE6CCFF),
    'o-ma-nhi' => const Color(0xFFFF9C8C),
    _ => const Color(0xFFFFFFFF),
  };
  return troopFilter(tint, 0.15);
}

/// Colour filter for rank-and-file soldiers: duller than heroes, tinted by
/// army, so the hero stands out in the squad.
ColorFilter? soldierFilter(Unit u) {
  final set = soldierSetFor(u);
  if (set == tranSoldierFoot ||
      set == nguyenSoldierFoot ||
      set == nguyenSoldierMounted) {
    return null; // drawn as soldiers
  }
  if (u.side == Side.player) {
    return troopFilter(const Color(0xFFFFD9BE), 0.55);
  }
  final tint = u.binhChung == BinhChung.thuatSi
      ? const Color(0xFFC79BFF)
      : const Color(0xFFA6BAF0);
  return troopFilter(tint, 0.6);
}

/// Desaturates by [desat] (0..1), then multiplies by [tint].
ColorFilter troopFilter(Color tint, double desat) {
  const lr = 0.299, lg = 0.587, lb = 0.114;
  final d = min(max(desat, 0.0), 1.0);
  List<double> row(double gain, int ch) => [
    (ch == 0 ? 1 - d : 0) + d * lr,
    (ch == 1 ? 1 - d : 0) + d * lg,
    (ch == 2 ? 1 - d : 0) + d * lb,
    0,
    0,
  ].map((v) => v * gain).toList();
  return ColorFilter.matrix([
    ...row(tint.r, 0),
    ...row(tint.g, 1),
    ...row(tint.b, 2),
    0,
    0,
    0,
    1,
    0,
  ]);
}

/// Short label for the turn bar and name tags.
String shortName(Unit u) {
  final words = u.name.split(' ');
  if (!u.def.isHero) return words.take(2).join(' ');
  return words.length <= 2 ? u.name : words.skip(words.length - 2).join(' ');
}

const playerColor = Color(0xFF4FC3B5);
const enemyColor = Color(0xFFE5625A);

Color sideColor(Side s) => s == Side.player ? playerColor : enemyColor;

Color binhChungColor(BinhChung b) => switch (b) {
  BinhChung.boBinh => const Color(0xFFC9935B),
  BinhChung.thuongBinh => const Color(0xFF7CC36A),
  BinhChung.kyBinh => const Color(0xFFE06A5A),
  BinhChung.thuatSi => const Color(0xFFA884F0),
};

String binhChungLetter(BinhChung b) => switch (b) {
  BinhChung.boBinh => 'B',
  BinhChung.thuongBinh => 'T',
  BinhChung.kyBinh => 'K',
  BinhChung.thuatSi => 'S',
};

/// What a status does, in a few words, for the unit card.
String statusNote(Status s) => switch (s.kind) {
  StatusKind.stun => 'Mất lượt kế',
  StatusKind.bleed => 'Mất ${s.amount} máu mỗi lượt',
  StatusKind.moraleDown => '−20% sát thương',
  StatusKind.energyLock => 'Không tích được nộ',
  StatusKind.shield => 'Chặn ${s.amount} sát thương',
  StatusKind.taunt => 'Kẻ địch phải đánh vào',
  StatusKind.moraleUp => '+20% sát thương',
  StatusKind.empowered => 'Đòn kế gây gấp đôi',
};

(String, Color) statusBadge(StatusKind k) => switch (k) {
  StatusKind.stun => ('C', const Color(0xFFFFD54F)),
  StatusKind.bleed => ('M', const Color(0xFFE53935)),
  StatusKind.moraleDown => ('↓', const Color(0xFF9E9E9E)),
  StatusKind.energyLock => ('K', const Color(0xFF8E6CEF)),
  StatusKind.shield => ('S', const Color(0xFF4DD0E1)),
  StatusKind.taunt => ('!', const Color(0xFFFF9800)),
  StatusKind.moraleUp => ('↑', const Color(0xFF66BB6A)),
  StatusKind.empowered => ('2', const Color(0xFFFFC107)),
};

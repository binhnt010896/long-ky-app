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
  SpriteSet(this.folder, this.feetX, this.frameSize, {double? tall})
    : tall = tall ?? frameSize.y;
  final String folder;
  final double feetX;
  final Vector2 frameSize;

  /// How tall the figure stands; frames can have room above it.
  final double tall;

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

/// Room on the right for the thrust.
final nguyenSoldierSpear = SpriteSet(
  'soldier-nguyen-spear',
  0.38,
  Vector2(112, 48),
);

/// Taller than the others, for the raised staff.
final nguyenSoldierMage = SpriteSet(
  'soldier-nguyen-mage',
  0.38,
  Vector2(112, 64),
);

/// Room on the right for the drawn bow.
final nguyenSoldierArcher = SpriteSet(
  'soldier-nguyen-archer',
  0.38,
  Vector2(112, 64),
);

/// Room on the right for the lowered banner.
final nguyenSoldierOfficer = SpriteSet(
  'soldier-nguyen-officer',
  0.38,
  Vector2(112, 64),
);

/// Room on the right for the boarding hook.
final nguyenSoldierMarine = SpriteSet(
  'soldier-nguyen-marine',
  0.38,
  Vector2(112, 64),
);

/// Heroes on foot with their own sheets, by hero id. Some frames are taller than
/// the hero, for a raised weapon.
final heroFootSets = {
  'tran-hung-dao': heroFoot,
  'o-ma-nhi': SpriteSet('hero-o-ma-nhi', 0.35, Vector2(144, 72)),
  'tran-khanh-du': SpriteSet(
    'hero-tran-khanh-du',
    0.35,
    Vector2(144, 96),
    tall: 72,
  ),
  'tran-nhan-tong': SpriteSet('hero-tran-nhan-tong', 0.35, Vector2(144, 72)),
  'tran-quang-khai': SpriteSet('hero-tran-quang-khai', 0.35, Vector2(144, 72)),
  'tran-nhat-duat': SpriteSet('hero-tran-nhat-duat', 0.35, Vector2(144, 72)),
  'tran-quoc-toan': SpriteSet('hero-tran-quoc-toan', 0.35, Vector2(144, 72)),
  'da-tuong': SpriteSet('hero-da-tuong', 0.35, Vector2(144, 96), tall: 72),
  'tran-binh-trong': SpriteSet(
    'hero-tran-binh-trong',
    0.35,
    Vector2(144, 96),
    tall: 72,
  ),
  'pham-ngu-lao': SpriteSet(
    'hero-pham-ngu-lao',
    0.35,
    Vector2(144, 96),
    tall: 72,
  ),
};

/// Heroes in the saddle with their own sheets, by hero id.
final heroMountedSets = {
  'tran-quoc-toan': heroMounted,
  'tran-nhat-duat': SpriteSet(
    'hero-tran-nhat-duat-mounted',
    0.45,
    Vector2(176, 96),
  ),
  'toa-do': SpriteSet('hero-toa-do-mounted', 0.45, Vector2(176, 128), tall: 96),
  'thoat-hoan': SpriteSet(
    'hero-thoat-hoan-mounted',
    0.45,
    Vector2(176, 128),
    tall: 96,
  ),
  // On his elephant.
  'da-tuong': SpriteSet(
    'hero-da-tuong-mounted',
    0.42,
    Vector2(208, 128),
    tall: 112,
  ),
};

final allSpriteSets = [
  ...heroFootSets.values,
  ...heroMountedSets.values,
  soldierFoot,
  soldierMounted,
  tranSoldierFoot,
  nguyenSoldierFoot,
  nguyenSoldierSpear,
  nguyenSoldierMage,
  nguyenSoldierArcher,
  nguyenSoldierOfficer,
  nguyenSoldierMarine,
  nguyenSoldierMounted,
];

/// Sprite for a unit's soldiers.
SpriteSet soldierSetFor(Unit u) {
  if (isArcher(u)) return nguyenSoldierArcher;
  if (u.def.id == 'thien-ho-nguyen') return nguyenSoldierOfficer;
  if (u.def.id == 'thuy-binh-nguyen') return nguyenSoldierMarine;
  if (isMounted(u)) {
    return u.side == Side.player ? soldierMounted : nguyenSoldierMounted;
  }
  if (u.side == Side.player) return tranSoldierFoot;
  return switch (u.binhChung) {
    BinhChung.thuatSi => nguyenSoldierMage,
    BinhChung.thuongBinh => nguyenSoldierSpear,
    _ => nguyenSoldierFoot,
  };
}

/// Foot soldiers who shoot from where they stand instead of closing in.
bool isArcher(Unit u) => u.def.id == 'cung-thu-nguyen';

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

/// The sheet drawn for this hero in this form, if there is one yet.
SpriteSet? _ownSet(Unit u) =>
    (isMounted(u) ? heroMountedSets : heroFootSets)[u.def.id];

/// The sprite set for a unit's hero figure; heroes without a sheet of their
/// own borrow one.
SpriteSet heroSetFor(Unit u) =>
    _ownSet(u) ?? (isMounted(u) ? heroMounted : heroFoot);

/// Colour filter for a hero figure; null keeps the sprite as drawn.
ColorFilter? heroFilter(Unit u) =>
    _ownSet(u) == null ? troopFilter(const Color(0xFFFFFFFF), 0.15) : null;

/// Colour filter for rank-and-file soldiers: duller than heroes, tinted by
/// army, so the hero stands out in the squad.
ColorFilter? soldierFilter(Unit u) {
  final set = soldierSetFor(u);
  if (set == tranSoldierFoot ||
      set == nguyenSoldierFoot ||
      set == nguyenSoldierSpear ||
      set == nguyenSoldierMage ||
      set == nguyenSoldierArcher ||
      set == nguyenSoldierOfficer ||
      set == nguyenSoldierMarine ||
      set == nguyenSoldierMounted) {
    return null; // drawn as soldiers
  }
  if (u.side == Side.player) {
    return troopFilter(const Color(0xFFFFD9BE), 0.55);
  }
  return troopFilter(const Color(0xFFA6BAF0), 0.6);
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
  StatusKind.focused => 'Đòn kế chắc chắn chí mạng',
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
  StatusKind.focused => ('◎', const Color(0xFFFFC107)),
};

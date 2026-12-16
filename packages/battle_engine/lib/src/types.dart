/// Core enums and value types shared by the whole engine.
library;

/// What a hero's skills do. See the design doc, "Heroes, classes and growth".
enum HeroClass {
  tuongQuan('Tướng quân'),
  muuSi('Mưu sĩ'),
  hoTro('Hỗ trợ');

  const HeroClass(this.label);
  final String label;
}

/// How a unit fights and whom it beats.
///
/// Kỵ binh beats Bộ binh, Bộ binh beats Thương binh, Thương binh beats Kỵ binh.
/// Thuật sĩ deals and takes +20% against the other three.
enum BinhChung {
  boBinh('Bộ binh'),
  thuongBinh('Thương binh'),
  kyBinh('Kỵ binh'),
  thuatSi('Thuật sĩ');

  const BinhChung(this.label);
  final String label;

  /// The binh chủng this one beats in the triangle; null for Thuật sĩ.
  BinhChung? get beats => switch (this) {
    BinhChung.kyBinh => BinhChung.boBinh,
    BinhChung.boBinh => BinhChung.thuongBinh,
    BinhChung.thuongBinh => BinhChung.kyBinh,
    BinhChung.thuatSi => null,
  };

  /// Whether a basic attack can reach the back row while the front row stands.
  bool get reachesBackRow =>
      this == BinhChung.kyBinh || this == BinhChung.thuatSi;
}

/// How rare and strong a hero is, from D (common) to SS (rarest).
/// Sơn Tinh and other gods sit at SS.
enum Tier {
  d('D'),
  c('C'),
  b('B'),
  a('A'),
  s('S'),
  ss('SS');

  const Tier(this.label);
  final String label;

  static Tier parse(String label) =>
      values.firstWhere((t) => t.label == label.toUpperCase());
}

enum DamageType {
  physical('Vật lý'),
  spiritual('Tinh thần');

  const DamageType(this.label);
  final String label;
}

enum Side {
  player,
  enemy;

  Side get opponent => this == Side.player ? Side.enemy : Side.player;
}

/// Front row holds 2 slots, back row 3.
enum FormationRow { front, back }

/// A unit's place in its side's formation.
class Slot {
  const Slot(this.row, this.index);
  final FormationRow row;

  /// 0..1 for the front row, 0..2 for the back row.
  final int index;

  static const frontCount = 2;
  static const backCount = 3;

  @override
  bool operator ==(Object other) =>
      other is Slot && other.row == row && other.index == index;

  @override
  int get hashCode => Object.hash(row, index);

  @override
  String toString() => '${row.name}$index';
}

class Stats {
  const Stats({
    required this.hp,
    required this.attack,
    required this.spirit,
    required this.armour,
    required this.resist,
    required this.speed,
    this.crit = 0.1,
  });

  final int hp;
  final int attack;
  final int spirit;
  final int armour;
  final int resist;
  final int speed;

  /// Chance from 0 to 1.
  final double crit;

  Stats scaled(double f) => Stats(
    hp: (hp * f).round(),
    attack: (attack * f).round(),
    spirit: (spirit * f).round(),
    armour: (armour * f).round(),
    resist: (resist * f).round(),
    speed: speed,
    crit: crit,
  );

  Stats copyWith({int? attack, int? spirit, int? speed}) => Stats(
    hp: hp,
    attack: attack ?? this.attack,
    spirit: spirit ?? this.spirit,
    armour: armour,
    resist: resist,
    speed: speed ?? this.speed,
    crit: crit,
  );
}

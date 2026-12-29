/// Statuses: a small set players can learn in one battle.
library;

enum StatusKind {
  stun('Choáng', isBuff: false),
  bleed('Chảy máu', isBuff: false),
  moraleDown('Giảm sĩ khí', isBuff: false),
  energyLock('Khoá nộ', isBuff: false),
  shield('Khiên', isBuff: true),
  taunt('Khiêu khích', isBuff: true),
  moraleUp('Tăng sĩ khí', isBuff: true),

  /// Next damaging action deals double (Bóp nát quả cam).
  empowered('Cường hoá', isBuff: true),

  /// Next damaging action is a sure crit (Đan sọt Phù Ủng).
  focused('Tập trung', isBuff: true);

  const StatusKind(this.label, {required this.isBuff});
  final String label;
  final bool isBuff;
}

class Status {
  Status(this.kind, {required this.turns, this.amount = 0});
  final StatusKind kind;

  /// Turns left; counts down at the end of the owner's turn.
  int turns;

  /// Bleed damage per turn, or shield HP left.
  int amount;
}

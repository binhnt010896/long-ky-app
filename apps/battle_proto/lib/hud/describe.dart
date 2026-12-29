import 'package:battle_engine/battle_engine.dart';

/// One-line Vietnamese summary of what a skill does, for the action buttons.
String describeSkill(SkillDef s) {
  final who = switch (s.target) {
    TargetRule.enemySingle => '1 địch',
    TargetRule.enemyAll => 'toàn bộ địch',
    TargetRule.enemyFrontRow => 'hàng trước địch',
    TargetRule.enemyBackRow => 'hàng sau địch',
    TargetRule.allySingle => '1 đồng đội',
    TargetRule.allyLowest => 'đồng đội yếu nhất',
    TargetRule.allyAll => 'toàn đội',
    TargetRule.self => 'bản thân',
  };
  final parts = <String>[];
  for (final e in s.effects) {
    switch (e) {
      case DamageEffect():
        final kind = e.type == DamageType.physical ? 'vật lý' : 'tinh thần';
        var line = 'ST $kind ${(e.power * 100).round()}%';
        if (e.bonusPerDebuff > 0) {
          line += ' (+${(e.bonusPerDebuff * 100).round()}%/hiệu ứng xấu)';
        }
        parts.add(line);
      case HealEffect():
        parts.add('Hồi máu');
      case ShieldEffect():
        parts.add('Khiên');
      case StatusEffect():
        parts.add('${e.kind.label} ${e.turns} lượt');
      case EnergyEffect():
        parts.add(switch (e.mode) {
          EnergyMode.burn => 'Đốt ${e.amount} nộ',
          EnergyMode.drain => 'Hút ${e.amount} nộ',
          EnergyMode.give => '+${e.amount} nộ',
        });
      case EnergyLockEffect():
        parts.add('Khoá nộ ${e.turns} lượt');
      case TimelineEffect():
        final everyone =
            e.scope == EffectScope.allies && s.target != TargetRule.allyAll;
        parts.add(
          !e.toFront
              ? e.push > 0
                    ? 'Đẩy lùi lượt'
                    : 'Cả đội tới lượt sớm hơn'
              : everyone
              ? 'Cả đội hành động ngay'
              : 'Hành động ngay',
        );
      case DispelEffect():
        parts.add('Xoá buff');
      case CleanseEffect():
        parts.add('Giải hiệu ứng xấu');
      case HpCostEffect():
        parts.add('Mất ${(e.share * 100).round()}% máu');
    }
  }
  return '$who · ${parts.join(' · ')}';
}

/// One line describing what a piece adds, e.g. "+170 máu · +34 kháng".
String describeGear(GearStats g) {
  String n(double v) => v.round() > 0 ? '+${v.round()}' : '${v.round()}';
  String pct(double v) => '+${(v * 100).toStringAsFixed(1)}%';
  return [
    if (g.hp.round() != 0) '${n(g.hp)} máu',
    if (g.attack.round() != 0) '${n(g.attack)} công',
    if (g.spirit.round() != 0) '${n(g.spirit)} tinh thần',
    if (g.armour.round() != 0) '${n(g.armour)} giáp',
    if (g.resist.round() != 0) '${n(g.resist)} kháng',
    if (g.speed.round() != 0) '${n(g.speed)} tốc',
    if (g.crit > 0) '${pct(g.crit)} chí mạng',
    if (g.energyGain > 0) '${pct(g.energyGain)} nộ',
  ].join(' · ');
}

/// Short label for a worn piece, for the unit card.
String gearTag(Gear g) => switch (g.def.slot) {
  GearSlot.mount => '${g.def.name.split(' ').first} ${g.level}',
  GearSlot.book => 'Sách ${g.level}',
  GearSlot.weapon => '${g.def.name.split(' ').first} ${g.level}',
  _ => '${g.def.slot.label} ${g.level}',
};

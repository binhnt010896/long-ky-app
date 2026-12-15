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
        parts.add(e.toFront ? 'Hành động ngay' : 'Đẩy lùi lượt');
      case DispelEffect():
        parts.add('Xoá buff');
      case CleanseEffect():
        parts.add('Giải hiệu ứng xấu');
      case HpCostEffect():
        parts.add('Mất ${(e.share * 100).round()}% máu');
    }
  }
  if (s.slot == SkillSlot.guard) return 'Giảm ½ sát thương · +35 nộ';
  return '$who · ${parts.join(' · ')}';
}

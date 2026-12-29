/// Skills, their targeting and their effects.
library;

import 'status.dart';
import 'types.dart';

enum SkillSlot { basic, skill, ultimate }

/// Which units a skill picks as its main targets.
enum TargetRule {
  /// One enemy the player picks. Basic attacks respect reach.
  enemySingle,
  enemyAll,
  enemyFrontRow,
  enemyBackRow,

  /// One ally the player picks (including the user).
  allySingle,

  /// The ally with the lowest HP share, picked automatically.
  allyLowest,
  allyAll,
  self;

  bool get needsChoice =>
      this == TargetRule.enemySingle || this == TargetRule.allySingle;

  bool get hitsEnemies =>
      this == TargetRule.enemySingle ||
      this == TargetRule.enemyAll ||
      this == TargetRule.enemyFrontRow ||
      this == TargetRule.enemyBackRow;
}

/// Who an effect lands on, relative to the skill's targets.
enum EffectScope { targets, self, allies }

/// Which stat a damage, heal or shield scales with.
enum ScalesWith { attack, spirit }

sealed class Effect {
  const Effect({this.scope = EffectScope.targets});
  final EffectScope scope;
}

class DamageEffect extends Effect {
  const DamageEffect(
    this.power, {
    required this.type,
    this.scalesWithOverride,
    this.bonusPerDebuff = 0,
    super.scope,
  });

  /// Multiplier on the scaling stat. 1.0 is a plain hit.
  final double power;
  final DamageType type;

  /// Set when the stat differs from the damage type's usual one.
  final ScalesWith? scalesWithOverride;

  /// Extra damage share per debuff on the target (Hàm Tử).
  final double bonusPerDebuff;

  ScalesWith get scalesWith =>
      scalesWithOverride ??
      (type == DamageType.physical ? ScalesWith.attack : ScalesWith.spirit);
}

class HealEffect extends Effect {
  const HealEffect(this.power, {super.scope});
  final double power;
}

class ShieldEffect extends Effect {
  const ShieldEffect(this.power, {this.turns = 2, super.scope});
  final double power;
  final int turns;
}

class StatusEffect extends Effect {
  const StatusEffect(this.kind, {this.turns = 1, this.power = 0, super.scope});
  final StatusKind kind;
  final int turns;

  /// For Bleed: damage per turn as a share of the user's scaling stat.
  final double power;
}

enum EnergyMode {
  /// Remove energy from the target.
  burn,

  /// Remove energy from the target and give it to the user.
  drain,

  /// Give energy to the target.
  give,
}

class EnergyEffect extends Effect {
  const EnergyEffect(this.mode, this.amount, {super.scope});
  final EnergyMode mode;
  final int amount;
}

/// Blocks energy gain for a number of turns.
class EnergyLockEffect extends Effect {
  const EnergyLockEffect(this.turns, {super.scope});
  final int turns;
}

/// Moves units on the timeline by [push], a share of a full turn: positive is
/// back, negative is forward. [toFront] moves them to act next.
class TimelineEffect extends Effect {
  const TimelineEffect({this.push = 0, this.toFront = false, super.scope});
  final double push;
  final bool toFront;
}

/// Removes every buff from the targets.
class DispelEffect extends Effect {
  const DispelEffect({super.scope});
}

/// Removes every debuff from the targets.
class CleanseEffect extends Effect {
  const CleanseEffect({super.scope});
}

/// The user pays a share of its max HP (Bóp nát quả cam).
class HpCostEffect extends Effect {
  const HpCostEffect(this.share) : super(scope: EffectScope.self);
  final double share;
}

class SkillDef {
  const SkillDef({
    required this.id,
    required this.name,
    required this.slot,
    required this.target,
    required this.effects,
    this.cooldown = 0,
    this.respectsReach = false,
    this.note = '',
  });

  final String id;
  final String name;
  final SkillSlot slot;
  final TargetRule target;
  final List<Effect> effects;

  /// Turns before the skill can be used again.
  final int cooldown;

  /// Basic attacks of Bộ binh and Thương binh can only reach the front row
  /// while it stands.
  final bool respectsReach;

  /// The history behind the skill, shown in the UI.
  final String note;

  /// Damage type of the first damage effect, if any.
  DamageType? get damageType {
    for (final e in effects) {
      if (e is DamageEffect) return e.type;
    }
    return null;
  }
}

/// What a skill level from 1 to 100 multiplies damage, bleeding, healing,
/// shields and energy by: +2% per level.
double skillLevelMultiplier(int level) => 1 + 0.02 * (level.clamp(1, 100) - 1);

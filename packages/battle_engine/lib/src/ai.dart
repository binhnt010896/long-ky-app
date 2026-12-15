/// A simple rule-based opponent, also used for the player's Auto button.
library;

import 'battle.dart';
import 'events.dart';
import 'skill.dart';
import 'status.dart';
import 'types.dart';
import 'unit.dart';

class AiChoice {
  const AiChoice(this.skill, {this.target, this.switchFirst = false});
  final SkillDef skill;
  final Unit? target;

  /// Switch binh chủng before acting.
  final bool switchFirst;

  @override
  String toString() =>
      '${switchFirst ? 'switch, ' : ''}${skill.name} -> ${target?.name ?? '-'}';
}

class BattleAi {
  const BattleAi();

  AiChoice choose(Battle b) {
    final u = b.current;
    final switchFirst = _shouldSwitch(b, u);
    // Judge targets with the binh chủng the unit will fight as.
    final fightAs = switchFirst ? u.otherBinhChung : u.binhChung;

    final skills = b.usableSkills(u);
    SkillDef? pick;
    if (u.ultimateReady) {
      pick = u.def.ultimate;
    } else {
      final skill = u.def.skill;
      if (skill != null && skills.contains(skill) && _worthUsing(b, u, skill)) {
        pick = skill;
      }
    }
    // A unit that is badly hurt and close to its ultimate guards to get there.
    if (pick == null &&
        u.hpShare < 0.3 &&
        u.def.ultimate != null &&
        u.energy >= Unit.maxEnergy - energyForGuard) {
      pick = guardSkill;
    }
    pick ??= u.def.basic;

    Unit? target;
    if (pick.target.needsChoice) {
      // Reach depends on binh chủng, so look at targets as the unit will be.
      final before = u.binhChung;
      u.binhChung = fightAs;
      final options = b.validTargets(u, pick);
      u.binhChung = before;
      target = pick.target.hitsEnemies
          ? _bestEnemy(options, fightAs)
          : _bestAlly(options, pick);
    }
    return AiChoice(pick, target: target, switchFirst: switchFirst);
  }

  /// Applies [choice] to [b] and returns the events.
  List<BattleEvent> play(Battle b, AiChoice choice) => [
    if (choice.switchFirst) ...b.switchBinhChung(),
    ...b.act(choice.skill, target: choice.target),
  ];

  bool _worthUsing(Battle b, Unit u, SkillDef s) {
    final heals = s.effects.any((e) => e is HealEffect);
    if (heals) return b.alliesOf(u).any((a) => a.hpShare < 0.75);
    final dispels = s.effects.any((e) => e is DispelEffect);
    if (dispels &&
        !b.enemiesOf(u).any((e) => e.statuses.any((s) => s.kind.isBuff))) {
      // Still worth it when the skill also deals damage.
      return s.effects.any((e) => e is DamageEffect);
    }
    final empowers = s.effects.any(
      (e) => e is StatusEffect && e.kind == StatusKind.empowered,
    );
    if (empowers) return !u.has(StatusKind.empowered) && u.hpShare > 0.35;
    return true;
  }

  /// Switch when the other binh chủng beats more of the enemies left.
  bool _shouldSwitch(Battle b, Unit u) {
    if (!u.canSwitch) return false;
    double score(BinhChung bc) => b
        .enemiesOf(u)
        .map(
          (e) =>
              binhChungModifier(bc, e.binhChung) /
              binhChungModifier(e.binhChung, bc),
        )
        .fold(0.0, (a, x) => a + x);
    return score(u.otherBinhChung) > score(u.binhChung) + 0.3;
  }

  Unit _bestEnemy(List<Unit> options, BinhChung fightAs) {
    double score(Unit e) =>
        binhChungModifier(fightAs, e.binhChung) * 2 +
        (1 - e.hpShare) +
        e.energy / Unit.maxEnergy * 0.5;
    return options.reduce((a, b) => score(b) > score(a) ? b : a);
  }

  Unit _bestAlly(List<Unit> options, SkillDef s) {
    final givesEnergy = s.effects.any(
      (e) => e is EnergyEffect && e.mode == EnergyMode.give,
    );
    if (givesEnergy) {
      // The ally closest to, but not at, a full bar.
      final notFull = options.where((a) => a.energy < Unit.maxEnergy).toList();
      final pool = notFull.isEmpty ? options : notFull;
      return pool.reduce((a, b) => b.energy > a.energy ? b : a);
    }
    return options.reduce((a, b) => b.hpShare < a.hpShare ? b : a);
  }
}

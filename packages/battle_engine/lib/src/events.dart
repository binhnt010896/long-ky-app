/// What happened during a battle, in order, for the UI to animate.
library;

import 'field.dart';
import 'skill.dart';
import 'status.dart';
import 'types.dart';
import 'unit.dart';

sealed class BattleEvent {
  const BattleEvent();
}

/// [unit] can now act; the battle waits for [Battle.act].
class TurnStarted extends BattleEvent {
  const TurnStarted(this.unit, {this.ultimate = false});
  final Unit unit;

  /// The unit is acting out of turn because its energy bar is full.
  final bool ultimate;
}

class TurnSkipped extends BattleEvent {
  const TurnSkipped(this.unit, this.reason);
  final Unit unit;
  final StatusKind reason;
}

class ActionUsed extends BattleEvent {
  const ActionUsed(this.actor, this.skill, this.targets);
  final Unit actor;
  final SkillDef skill;
  final List<Unit> targets;
}

/// Every effect of the last [ActionUsed] has been applied. Events after this
/// belong to the next unit's start of turn (bleed, stun).
class ActionResolved extends BattleEvent {
  const ActionResolved(this.actor);
  final Unit actor;
}

class Damaged extends BattleEvent {
  const Damaged({
    required this.source,
    required this.target,
    required this.amount,
    required this.absorbed,
    required this.crit,
    required this.modifier,
    required this.type,
  });

  /// Null for damage over time.
  final Unit? source;
  final Unit target;

  /// HP actually lost.
  final int amount;

  /// Taken by a shield.
  final int absorbed;
  final bool crit;

  /// Binh chủng modifier: 1.3 when the attacker beats the target, 0.8 when it
  /// loses, 1.2 when Thuật sĩ is involved.
  final double modifier;
  final DamageType? type;
}

class Healed extends BattleEvent {
  const Healed(this.target, this.amount);
  final Unit target;
  final int amount;
}

class ShieldGained extends BattleEvent {
  const ShieldGained(this.target, this.amount);
  final Unit target;
  final int amount;
}

class StatusApplied extends BattleEvent {
  const StatusApplied(this.target, this.kind, this.turns);
  final Unit target;
  final StatusKind kind;
  final int turns;
}

class StatusRemoved extends BattleEvent {
  const StatusRemoved(this.target, this.kind);
  final Unit target;
  final StatusKind kind;
}

class EnergyChanged extends BattleEvent {
  const EnergyChanged(this.unit, this.delta);
  final Unit unit;
  final int delta;
}

class TimelineMoved extends BattleEvent {
  const TimelineMoved(this.unit, {required this.toFront});
  final Unit unit;

  /// True when moved to act next, false when pushed back.
  final bool toFront;
}

class HpPaid extends BattleEvent {
  const HpPaid(this.unit, this.amount);
  final Unit unit;
  final int amount;
}

class BinhChungSwitched extends BattleEvent {
  const BinhChungSwitched(this.unit, this.from, this.to);
  final Unit unit;
  final BinhChung from;
  final BinhChung to;
}

class Defeated extends BattleEvent {
  const Defeated(this.unit);
  final Unit unit;
}

enum EndReason {
  /// One side has no units left.
  defeat,

  /// The round limit passed; the player loses.
  outOfRounds,
}

class BattleEnded extends BattleEvent {
  const BattleEnded(this.winner, {this.reason = EndReason.defeat});
  final Side winner;
  final EndReason reason;
}

/// A new round began; see [Battle.round].
class RoundStarted extends BattleEvent {
  const RoundStarted(this.round);
  final int round;
}

/// The tide moved with the new round (river battles only).
class TideChanged extends BattleEvent {
  const TideChanged(this.tide);
  final Tide tide;
}

/// The falling tide bares the stakes under the fleet. The [Damaged] events
/// that follow, with no source, are the stakes.
class StakesStruck extends BattleEvent {
  const StakesStruck(this.targets);
  final List<Unit> targets;
}

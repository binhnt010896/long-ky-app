/// The battle loop: turn order, actions, damage and statuses.
library;

import 'dart:math';

import 'events.dart';
import 'field.dart';
import 'skill.dart';
import 'status.dart';
import 'types.dart';
import 'unit.dart';

/// Energy gained per action, from the design doc's energy table.
const energyForBasic = 25;
const energyForSkill = 15;
const energyWhenHit = 10;

/// Damage multiplier from binh chủng: +30% when the attacker beats the
/// defender, −20% when it loses, +20% whenever Thuật sĩ fights another type.
double binhChungModifier(BinhChung attacker, BinhChung defender) {
  final aMage = attacker == BinhChung.thuatSi;
  final dMage = defender == BinhChung.thuatSi;
  if (aMage != dMage) return 1.2;
  if (attacker.beats == defender) return 1.3;
  if (defender.beats == attacker) return 0.8;
  return 1.0;
}

class Battle {
  Battle({
    required List<Unit> player,
    required List<Unit> enemy,
    int seed = 1,
    this.field = FieldKind.plain,
  }) : units = List.unmodifiable([...player, ...enemy]),
       _rng = Random(seed) {
    for (final u in units) {
      if (u.def.passive == Passive.startEnergy20) u.energy = 20;
      // A little jitter so equal speeds don't always tie the same way.
      u.av = _fullTurn(u) * (1 + _rng.nextDouble() * 0.04);
    }
    openingEvents = [];
    _advance(openingEvents);
  }

  final List<Unit> units;
  final FieldKind field;
  final Random _rng;

  /// Events up to the first turn, for example a stun from nothing (empty in
  /// practice, but the UI should play them).
  late final List<BattleEvent> openingEvents;

  Unit? _current;
  bool _ultimateTurn = false;
  Side? _winner;
  int actionCount = 0;
  EndReason? endReason;

  /// Battle time elapsed, in the same units as action value.
  double clock = 0;

  /// Rounds the player has to win in. After that the battle is lost.
  static const maxRounds = 20;

  /// Battle time in one round: one turn of a speed-100 unit. The first round
  /// is half as long again, so every unit's opening turn falls inside it.
  static const roundTime = 10.0;
  static const firstRoundTime = 15.0;

  /// The round [time] falls in, from 1.
  static int roundAt(double time) => time <= firstRoundTime
      ? 1
      : 2 + ((time - firstRoundTime - 1e-9) / roundTime).floor();

  /// The current round, from 1 to [maxRounds].
  int get round => roundAt(clock);

  /// The tide this round, or null away from a river.
  Tide? get tide => field == FieldKind.river ? Tide.at(round) : null;

  /// Battles stop at this many actions and count as a loss for the player,
  /// so a stalemate can't run forever.
  static const actionLimit = 300;

  /// Dã Tượng's lord, and the share of his damage Dã Tượng takes.
  static const hungDaoId = 'tran-hung-dao';
  static const guardShare = 0.2;

  Unit get current => _current!;

  /// Whether [current] is acting out of turn to fire its ultimate. A unit
  /// fires its ultimate as soon as its energy bar is full and it isn't
  /// stunned, without waiting for its place on the timeline, and keeps that
  /// place.
  bool get isUltimateTurn => _ultimateTurn;
  Side? get winner => _winner;
  bool get isOver => _winner != null;

  Iterable<Unit> aliveOn(Side side) =>
      units.where((u) => u.side == side && u.alive);
  Iterable<Unit> alliesOf(Unit u) => aliveOn(u.side);
  Iterable<Unit> enemiesOf(Unit u) => aliveOn(u.side.opponent);

  double speedOf(Unit u) {
    var s = u.stats.speed.toDouble();
    if (alliesOf(u).any((a) => a.def.passive == Passive.commander)) s *= 1.05;
    if (u.side == Tide.fleet && (tide?.low ?? false)) s *= Tide.lowTideSpeed;
    return s;
  }

  double _fullTurn(Unit u) => 1000 / speedOf(u);

  // ---------------------------------------------------------------- queries

  /// The next [n] units to act, current first. Ignores future stuns and
  /// pushes, like the turn bar in most games of this kind.
  List<Unit> previewOrder(int n) {
    if (isOver) return const [];
    final av = {for (final u in units.where((u) => u.alive)) u: u.av};
    av[current] = 0;
    final out = <Unit>[];
    while (out.length < n && av.isNotEmpty) {
      final next = _minAv(av.keys, (u) => av[u]!);
      out.add(next);
      av[next] = av[next]! + _fullTurn(next);
    }
    return out;
  }

  /// Skills [u] can use right now, in slot order. On an ultimate turn that
  /// is only the ultimate; otherwise ultimates are never chosen, they fire
  /// by themselves.
  List<SkillDef> usableSkills(Unit u) => _ultimateTurn && u == _current
      ? [u.def.ultimate!]
      : [
          u.def.basic,
          if (u.def.skill != null && u.skillCooldown == 0) u.def.skill!,
        ];

  bool canUse(Unit u, SkillDef s) =>
      usableSkills(u).any((x) => identical(x, s) || x.id == s.id);

  /// Units the player may pick for [s]. Empty when [s] needs no choice.
  List<Unit> validTargets(Unit u, SkillDef s) {
    switch (s.target) {
      case TargetRule.enemySingle:
        final enemies = enemiesOf(u).toList();
        final taunters = enemies.where((e) => e.has(StatusKind.taunt));
        if (taunters.isNotEmpty) return taunters.toList();
        if (s.respectsReach && !u.binhChung.reachesBackRow) {
          final front = enemies.where((e) => e.slot.row == FormationRow.front);
          if (front.isNotEmpty) return front.toList();
        }
        return enemies;
      case TargetRule.allySingle:
        return alliesOf(u).toList();
      default:
        return const [];
    }
  }

  // ---------------------------------------------------------------- actions

  /// Switch [current] to its other binh chủng. Free, once per turn.
  List<BattleEvent> switchBinhChung() {
    final u = current;
    if (!u.canSwitch) throw StateError('${u.name} cannot switch now');
    final from = u.binhChung;
    u.binhChung = u.otherBinhChung;
    u.switchedThisTurn = true;
    return [BinhChungSwitched(u, from, u.binhChung)];
  }

  /// [current] uses [skill], on [target] when the skill needs a choice.
  /// Returns everything that happened, up to and including the next
  /// [TurnStarted] or [BattleEnded].
  List<BattleEvent> act(SkillDef skill, {Unit? target}) {
    if (isOver) throw StateError('Battle is over');
    final actor = current;
    if (!canUse(actor, skill)) {
      throw ArgumentError('${actor.name} cannot use ${skill.name} now');
    }
    if (skill.target.needsChoice) {
      if (target == null || !validTargets(actor, skill).contains(target)) {
        throw ArgumentError('Invalid target $target for ${skill.name}');
      }
    }

    final events = <BattleEvent>[];
    final targets = _resolveTargets(actor, skill, target);
    events.add(ActionUsed(actor, skill, targets));
    actionCount++;

    // An ultimate fired out of turn keeps the unit's place on the timeline.
    if (!_ultimateTurn) actor.av = _fullTurn(actor);
    if (skill.slot == SkillSlot.ultimate) {
      _addEnergy(actor, -actor.energy, events, force: true);
    }

    final hasDamage = skill.effects.any((e) => e is DamageEffect);
    var empower = 1.0;
    if (hasDamage && actor.has(StatusKind.empowered)) {
      empower = 2.0;
      _removeStatus(actor, StatusKind.empowered, events);
    }

    final sureCrit = hasDamage && actor.has(StatusKind.focused);
    if (sureCrit) _removeStatus(actor, StatusKind.focused, events);

    var killed = false;
    for (final effect in skill.effects) {
      final scope = switch (effect.scope) {
        EffectScope.targets => targets,
        EffectScope.self => [actor],
        EffectScope.allies => alliesOf(actor).toList(),
      };
      for (final t in scope) {
        if (!t.alive) continue;
        killed |= _apply(actor, t, effect, empower, sureCrit, events);
      }
    }

    switch (skill.slot) {
      case SkillSlot.basic:
        _addEnergy(actor, energyForBasic, events);
      case SkillSlot.skill:
        _addEnergy(actor, energyForSkill, events);
        actor.skillCooldown = skill.cooldown;
      case SkillSlot.ultimate:
        break;
    }

    if (killed && actor.alive && actor.def.passive == Passive.shieldOnKill) {
      _addShield(actor, (actor.maxHp * 0.15).round(), 2, events);
    }

    events.add(ActionResolved(actor));
    _advance(events);
    return events;
  }

  // -------------------------------------------------------------- internals

  List<Unit> _resolveTargets(Unit actor, SkillDef s, Unit? chosen) {
    final enemies = enemiesOf(actor).toList();
    List<Unit> row(FormationRow r) {
      final inRow = enemies.where((e) => e.slot.row == r).toList();
      if (inRow.isNotEmpty) return inRow;
      return enemies; // the other row is all that is left
    }

    return switch (s.target) {
      TargetRule.enemySingle || TargetRule.allySingle => [chosen!],
      TargetRule.enemyAll => enemies,
      TargetRule.enemyFrontRow => row(FormationRow.front),
      TargetRule.enemyBackRow => row(FormationRow.back),
      TargetRule.allyAll => alliesOf(actor).toList(),
      TargetRule.allyLowest => [_minAv(alliesOf(actor), (u) => u.hpShare)],
      TargetRule.self => [actor],
    };
  }

  /// Returns true when the effect defeated [t].
  bool _apply(
    Unit actor,
    Unit t,
    Effect e,
    double empower,
    bool sureCrit,
    List<BattleEvent> ev,
  ) {
    final lvl = skillLevelMultiplier(actor.skillLevel);
    switch (e) {
      case DamageEffect():
        return _damage(actor, t, e, empower, sureCrit, ev);
      case HealEffect():
        final amount = (actor.stats.spirit * e.power * lvl).round();
        final healed = min(amount, t.maxHp - t.hp);
        t.hp += healed;
        ev.add(Healed(t, healed));
      case ShieldEffect():
        _addShield(
          t,
          (actor.stats.spirit * e.power * lvl).round(),
          e.turns,
          ev,
        );
      case StatusEffect():
        final amount = e.kind == StatusKind.bleed
            ? (actor.stats.attack * e.power * lvl).round()
            : 0;
        _addStatus(t, e.kind, e.turns, ev, amount: amount);
      case EnergyEffect():
        final amount = (e.amount * lvl).round();
        switch (e.mode) {
          case EnergyMode.burn:
            _addEnergy(t, -min(amount, t.energy), ev, force: true);
          case EnergyMode.drain:
            final taken = min(amount, t.energy);
            _addEnergy(t, -taken, ev, force: true);
            _addEnergy(actor, taken, ev);
          case EnergyMode.give:
            _addEnergy(t, amount, ev);
        }
      case EnergyLockEffect():
        _addStatus(t, StatusKind.energyLock, e.turns, ev);
      case TimelineEffect():
        if (e.toFront) {
          t.av = 0;
          ev.add(TimelineMoved(t, forward: true));
        } else if (e.push != 0) {
          t.av = max(0, t.av + e.push * _fullTurn(t));
          ev.add(TimelineMoved(t, forward: e.push < 0));
        }
      case DispelEffect():
        for (final s in t.statuses.where((s) => s.kind.isBuff).toList()) {
          _removeStatus(t, s.kind, ev);
        }
      case CleanseEffect():
        for (final s in t.statuses.where((s) => !s.kind.isBuff).toList()) {
          _removeStatus(t, s.kind, ev);
        }
      case HpCostEffect():
        final cost = min((t.maxHp * e.share).round(), t.hp - 1);
        t.hp -= cost;
        ev.add(HpPaid(t, cost));
    }
    return false;
  }

  bool _damage(
    Unit actor,
    Unit t,
    DamageEffect e,
    double empower,
    bool sureCrit,
    List<BattleEvent> ev,
  ) {
    final stat = e.scalesWith == ScalesWith.attack
        ? actor.stats.attack
        : actor.stats.spirit;
    var dmg = stat * e.power * skillLevelMultiplier(actor.skillLevel);
    dmg *= 1 + e.bonusPerDebuff * t.debuffCount;
    final defence = e.type == DamageType.physical
        ? t.stats.armour
        : t.stats.resist;
    dmg *= 100 / (100 + defence);
    final mod = binhChungModifier(actor.binhChung, t.binhChung);
    dmg *= mod;
    if (actor.has(StatusKind.moraleUp)) dmg *= 1.2;
    if (actor.has(StatusKind.moraleDown)) dmg *= 0.8;
    if (actor.side == Tide.fleet && (tide?.high ?? false)) {
      dmg *= Tide.highTideDamage;
    }
    final crit = _rng.nextDouble() < actor.stats.crit || sureCrit;
    if (crit) dmg *= 1.5;
    dmg *= empower;
    dmg *= 0.95 + _rng.nextDouble() * 0.1;
    final total = max(1, dmg.round());
    final guard = _guardOf(t);
    final guarded = guard == null ? 0 : (total * guardShare).round();
    var killed = _takeDamage(
      t,
      total - guarded,
      ev,
      source: actor,
      crit: crit,
      modifier: mod,
      type: e.type,
    );
    if (guarded > 0) {
      killed |= _takeDamage(guard!, guarded, ev, source: actor, type: e.type);
    }
    return killed;
  }

  /// The ally who takes part of the damage aimed at [t], if any.
  Unit? _guardOf(Unit t) {
    if (t.def.id != hungDaoId) return null;
    for (final a in alliesOf(t)) {
      if (a.def.passive == Passive.guardsHungDao) return a;
    }
    return null;
  }

  bool _takeDamage(
    Unit t,
    int raw,
    List<BattleEvent> ev, {
    Unit? source,
    bool crit = false,
    double modifier = 1,
    DamageType? type,
  }) {
    var rest = raw;
    var absorbed = 0;
    final shield = t.status(StatusKind.shield);
    if (shield != null) {
      absorbed = min(shield.amount, rest);
      shield.amount -= absorbed;
      rest -= absorbed;
      if (shield.amount <= 0) _removeStatus(t, StatusKind.shield, ev);
    }
    final lost = min(rest, t.hp);
    t.hp -= lost;
    ev.add(
      Damaged(
        source: source,
        target: t,
        amount: lost,
        absorbed: absorbed,
        crit: crit,
        modifier: modifier,
        type: type,
      ),
    );
    if (!t.alive) {
      _defeat(t, ev);
      return true;
    }
    if (source != null) _addEnergy(t, energyWhenHit, ev);
    return false;
  }

  void _defeat(Unit t, List<BattleEvent> ev) {
    t.statuses.clear();
    t.energy = 0;
    ev.add(Defeated(t));
    for (final ally in alliesOf(t)) {
      if (ally.def.passive == Passive.energyOnAllyFall) {
        _addEnergy(ally, 25, ev);
      }
    }
    if (t.def.passive == Passive.unbowed) {
      for (final ally in alliesOf(t).toList()) {
        _addStatus(ally, StatusKind.moraleUp, 2, ev);
      }
    }
    _checkWinner(ev);
  }

  void _checkWinner(List<BattleEvent> ev) {
    if (_winner != null) return;
    for (final side in Side.values) {
      if (aliveOn(side).isEmpty) {
        _winner = side.opponent;
        endReason = EndReason.defeat;
        ev.add(BattleEnded(_winner!));
        return;
      }
    }
  }

  void _addEnergy(
    Unit u,
    int delta,
    List<BattleEvent> ev, {
    bool force = false,
  }) {
    if (!u.alive || delta == 0) return;
    if (delta > 0 && !force && u.has(StatusKind.energyLock)) return;
    final gain = delta > 0 && !force ? (delta * u.energyGain).round() : delta;
    final before = u.energy;
    u.energy = (u.energy + gain).clamp(0, Unit.maxEnergy);
    if (u.energy != before) ev.add(EnergyChanged(u, u.energy - before));
  }

  void _addShield(Unit u, int amount, int turns, List<BattleEvent> ev) {
    _addStatus(u, StatusKind.shield, turns, ev, amount: amount);
    ev.add(ShieldGained(u, amount));
  }

  void _addStatus(
    Unit u,
    StatusKind kind,
    int turns,
    List<BattleEvent> ev, {
    int amount = 0,
  }) {
    if (kind == StatusKind.moraleDown && u.def.passive == Passive.unbowed ||
        kind == StatusKind.bleed && u.def.passive == Passive.unfeltSpear) {
      return;
    }
    final existing = u.status(kind);
    if (existing != null) {
      existing.turns = max(existing.turns, turns);
      existing.amount = max(existing.amount, amount);
    } else {
      u.statuses.add(Status(kind, turns: turns, amount: amount));
    }
    ev.add(StatusApplied(u, kind, turns));
    if (kind == StatusKind.moraleUp && u.def.passive == Passive.sharedMorale) {
      for (final ally in alliesOf(u).where((a) => a != u)) {
        if (!ally.has(StatusKind.moraleUp)) {
          _addStatus(ally, StatusKind.moraleUp, turns, ev);
        }
      }
    }
  }

  void _removeStatus(Unit u, StatusKind kind, List<BattleEvent> ev) {
    final before = u.statuses.length;
    u.statuses.removeWhere((s) => s.kind == kind);
    if (u.statuses.length != before) ev.add(StatusRemoved(u, kind));
  }

  /// Moves time forward to the next unit that can act, running start-of-turn
  /// effects (bleed, stun) on the way. A full energy bar jumps the queue.
  void _advance(List<BattleEvent> ev) {
    _ultimateTurn = false;
    while (true) {
      _checkWinner(ev);
      if (_winner == null && actionCount >= actionLimit) {
        _winner = Side.enemy;
        endReason = EndReason.outOfRounds;
        ev.add(const BattleEnded(Side.enemy, reason: EndReason.outOfRounds));
      }
      if (_winner != null) {
        _current = null;
        return;
      }
      final alive = units.where((u) => u.alive);
      final ready = alive.where(
        (u) => u.ultimateReady && !u.has(StatusKind.stun),
      );
      if (ready.isNotEmpty) {
        final u = _minAv(ready, (u) => u.av);
        _current = u;
        _ultimateTurn = true;
        u.switchedThisTurn = false;
        ev.add(TurnStarted(u, ultimate: true));
        return;
      }
      final next = _minAv(alive, (u) => u.av);
      final elapsed = next.av;
      if (roundAt(clock + elapsed) > maxRounds) {
        // Time's up before anyone else can act.
        _winner = Side.enemy;
        endReason = EndReason.outOfRounds;
        _current = null;
        ev.add(const BattleEnded(Side.enemy, reason: EndReason.outOfRounds));
        return;
      }
      final before = round;
      clock += elapsed;
      for (final u in alive) {
        u.av -= elapsed;
      }
      for (var r = before + 1; r <= round; r++) {
        _startRound(r, ev);
      }
      // The stakes may have ended the battle or felled whoever was next.
      if (!next.alive || _winner != null) continue;
      if (_startTurn(next, ev)) {
        _current = next;
        next.switchedThisTurn = false;
        ev.add(TurnStarted(next));
        return;
      }
      if (next.alive) next.av = _fullTurn(next);
    }
  }

  void _startRound(int r, List<BattleEvent> ev) {
    ev.add(RoundStarted(r));
    if (field != FieldKind.river) return;
    final tide = Tide.at(r);
    ev.add(TideChanged(tide));
    if (!tide.turning) return;
    final struck = aliveOn(Tide.fleet).toList();
    ev.add(StakesStruck(struck));
    for (final u in struck) {
      _takeDamage(
        u,
        (u.maxHp * Tide.stakesShare).round(),
        ev,
        type: DamageType.physical,
      );
    }
  }

  /// Returns whether [u] can act this turn.
  bool _startTurn(Unit u, List<BattleEvent> ev) {
    if (u.skillCooldown > 0) u.skillCooldown--;
    final bleed = u.status(StatusKind.bleed);
    if (bleed != null && _takeDamage(u, bleed.amount, ev)) return false;
    final stunned = u.has(StatusKind.stun);
    for (final s in u.statuses.toList()) {
      s.turns--;
      if (s.turns <= 0) _removeStatus(u, s.kind, ev);
    }
    if (stunned) {
      ev.add(TurnSkipped(u, StatusKind.stun));
      return false;
    }
    return true;
  }

  /// The unit with the smallest key; ties go to the earlier unit in [units].
  Unit _minAv(Iterable<Unit> pool, double Function(Unit) key) {
    Unit? best;
    for (final u in pool) {
      if (best == null || key(u) < key(best)) best = u;
    }
    return best!;
  }
}

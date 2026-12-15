import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:battle_engine/battle_engine.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';

import 'background.dart';
import 'look.dart';
import 'unit_view.dart';
import 'vfx.dart';
import 'vfx_data.dart';

enum Phase { animating, awaitingInput, choosingTarget, over }

/// UI state the Flutter HUD listens to.
class HudState extends ChangeNotifier {
  Phase phase = Phase.animating;
  SkillDef? selected;
  Unit? inspected;

  /// The unit whose action is being animated.
  Unit? acting;
  bool auto = false;
  bool fast = false;
  String? banner;
  String? bannerNote;
  Side? bannerSide;
  final List<String> log = [];

  void update() => notifyListeners();
}

class BattleGame extends FlameGame with HasTimeScale, TapCallbacks {
  /// [slow] below 1 plays everything in slow motion, for checking effects
  /// (`?slow=0.25` in the URL).
  /// [fullEnergy] starts every unit with its ultimate ready (`?ult=1`).
  BattleGame({this.slow = 1, this.fullEnergy = false})
    : super(
        camera: CameraComponent.withFixedResolution(
          width: worldWidth,
          height: worldHeight,
        ),
      );

  final double slow;
  final bool fullEnergy;
  final hud = HudState();
  final ai = const BattleAi();
  late Battle battle;
  final views = <Unit, UnitView>{};
  int _generation = 0;

  /// Hit-stop left, in real seconds. The battle doesn't advance meanwhile.
  double _freeze = 0;
  late final feel = HitFeel(
    silhouette: (on) {
      for (final v in views.values) {
        v.silhouette(on);
      }
    },
  );

  /// The action being animated, and what it has already shown.
  SkillDef? _skill;
  bool _landed = false;
  final _shown = <(Unit, VfxSheet)>{};

  @override
  Color backgroundColor() => const Color(0xFF15121C);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    timeScale = slow;
    await images.loadAll([
      for (final set in allSpriteSets)
        for (final i in [0, 4, 5, 6, 7]) set.frame(i),
      for (final v in allVfx) v.image,
    ]);
    world
      ..add(RiverBackground())
      ..add(feel);
    await restart();
  }

  // -------------------------------------------------------------- set-up

  Future<void> restart() async {
    _generation++;
    for (final v in views.values) {
      v.label.removeFromParent();
      v.removeFromParent();
    }
    views.clear();
    world.children
        .where((c) => c is FloatingText || c is VfxEffect)
        .forEach((c) => c.removeFromParent());
    battle = Battle(
      player: buildSide(defaultLineup, Side.player),
      enemy: buildSide(
        stageBachDang.enemies,
        Side.enemy,
        power: stageBachDang.enemyPower,
      ),
      seed: Random().nextInt(1 << 31),
    );
    for (final u in battle.units) {
      if (fullEnergy) u.energy = Unit.maxEnergy;
      final v = UnitView(u);
      views[u] = v;
      await world.add(v);
    }
    hud
      ..phase = Phase.animating
      ..selected = null
      ..inspected = null
      ..acting = null
      ..banner = null
      ..log.clear();
    _log(stageBachDang.intro);
    unawaited(_run(battle.openingEvents));
  }

  @override
  void update(double dt) {
    final real = dt * slow;
    feel.advance(real);
    camera.viewfinder.position = -feel.shakeOffset;
    if (_freeze > 0) {
      _freeze -= real;
      super.update(0);
      return;
    }
    super.update(dt);
  }

  /// Freezes on contact, shakes and flashes; see [HitPower].
  void _land(HitPower p, Vector2 at) {
    _freeze = max(_freeze, p.hitStop);
    feel.kick(p, at);
  }

  /// Plays [sheet] on [u]'s spot, once per action.
  void _fx(VfxSheet sheet, Unit u, {bool flip = false}) {
    if (!_shown.add((u, sheet))) return;
    final v = views[u]!;
    // Centre the effect's frame on the unit; flipped effects mirror about it.
    final shift = sheet.center ? (sheet.anchorX - sheet.width / 2) : 0.0;
    world.add(
      VfxEffect(
        sheet,
        images.fromCache(sheet.image),
        v.home + Vector2(flip ? -shift : shift, 0),
        flip: flip,
      ),
    );
  }

  void setFast(bool fast) {
    hud.fast = fast;
    timeScale = (fast ? 2 : 1) * slow;
    hud.update();
  }

  void setAuto(bool auto) {
    hud.auto = auto;
    hud.update();
    if (auto &&
        (hud.phase == Phase.awaitingInput ||
            hud.phase == Phase.choosingTarget)) {
      _clearTargets();
      unawaited(_run(const []));
    }
  }

  // --------------------------------------------------------------- input

  /// The player picked a skill button.
  void onSkill(SkillDef skill) {
    if (hud.phase != Phase.awaitingInput && hud.phase != Phase.choosingTarget) {
      return;
    }
    final u = battle.current;
    if (u.side != Side.player || !battle.canUse(u, skill)) return;
    if (skill.target.needsChoice) {
      if (hud.selected?.id == skill.id && hud.phase == Phase.choosingTarget) {
        _clearTargets();
        hud.phase = Phase.awaitingInput;
        hud.update();
        return;
      }
      _clearTargets();
      hud
        ..selected = skill
        ..phase = Phase.choosingTarget;
      for (final t in battle.validTargets(u, skill)) {
        views[t]!.targetable = true;
      }
      hud.update();
      return;
    }
    _clearTargets();
    unawaited(_run(battle.act(skill)));
  }

  void onUnitTapped(Unit target) {
    if (hud.phase == Phase.choosingTarget && views[target]!.targetable) {
      final skill = hud.selected!;
      _clearTargets();
      unawaited(_run(battle.act(skill, target: target)));
      return;
    }
    hud.inspected = target;
    hud.update();
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (event.handled) return;
    // Tapping empty ground stops inspecting.
    if (hud.inspected != null) {
      hud.inspected = null;
      hud.update();
    }
  }

  Future<void> onSwitch() async {
    if (hud.phase != Phase.awaitingInput && hud.phase != Phase.choosingTarget) {
      return;
    }
    final u = battle.current;
    if (u.side != Side.player || !u.canSwitch) return;
    _clearTargets();
    hud.phase = Phase.animating;
    hud.update();
    await _play(battle.switchBinhChung());
    hud.phase = Phase.awaitingInput;
    hud.update();
  }

  void _clearTargets() {
    for (final v in views.values) {
      v.targetable = false;
    }
    hud.selected = null;
  }

  // ---------------------------------------------------------- game loop

  /// Plays [events], then lets the AI act until it's the player's turn.
  Future<void> _run(List<BattleEvent> events) async {
    final gen = _generation;
    hud.phase = Phase.animating;
    hud.update();
    await _play(events);
    while (gen == _generation &&
        !battle.isOver &&
        (battle.current.side == Side.enemy || hud.auto)) {
      await wait(0.3);
      if (gen != _generation) return;
      final choice = ai.choose(battle);
      await _play(ai.play(battle, choice));
    }
    if (gen != _generation) return;
    hud
      ..phase = battle.isOver ? Phase.over : Phase.awaitingInput
      ..acting = null
      ..inspected = null;
    hud.update();
  }

  Future<void> _play(List<BattleEvent> events) async {
    var i = 0;
    while (i < events.length) {
      final e = events[i];
      if (e is ActionUsed) {
        var j = i + 1;
        while (j < events.length && events[j] is! ActionResolved) {
          j++;
        }
        await _animateAction(e, events.sublist(i + 1, j));
        i = j + 1;
        continue;
      }
      await _show(e);
      i++;
    }
    for (final v in views.values) {
      v.sync();
    }
    _markCurrent();
  }

  void _markCurrent() {
    for (final v in views.values) {
      v.isCurrent = !battle.isOver && v.unit == battle.current;
    }
    hud.update();
  }

  Future<void> _animateAction(ActionUsed a, List<BattleEvent> effects) async {
    final actor = views[a.actor]!;
    final skill = a.skill;
    hud.acting = a.actor;
    hud.update();
    final ult = skill.slot == SkillSlot.ultimate;
    _skill = skill;
    _landed = false;
    _shown.clear();

    if (skill.slot == SkillSlot.basic || skill.slot == SkillSlot.guard) {
      _log('${a.actor.name}: ${skill.name}');
    } else {
      _log('${a.actor.name} dùng ${skill.name}');
      hud
        ..banner = skill.name
        ..bannerNote = ult ? skill.note : null
        ..bannerSide = a.actor.side;
      hud.update();
      await wait(ult ? 0.9 : 0.45);
    }

    final hitsEnemies = skill.target.hitsEnemies;
    final melee = hitsEnemies && a.actor.binhChung != BinhChung.thuatSi;
    if (melee && a.targets.isNotEmpty) {
      // Speeds up into contact; the hit-stop then holds it there.
      await actor.moveTo(
        _strikePoint(a.actor, a.targets),
        0.16,
        curve: Curves.easeInCubic,
      );
    }
    if (skill.slot != SkillSlot.guard) {
      final attack = actor.playAttack();
      await wait(0.2);
      await _showAll(effects);
      await attack;
    } else {
      await _showAll(effects);
    }
    if (melee) await actor.moveTo(actor.home, 0.22);
    _skill = null;
    _shown.clear();

    if (hud.banner != null) {
      hud.banner = null;
      hud.update();
    }
    await wait(0.15);
  }

  /// Where a melee attacker stands to hit [targets].
  Vector2 _strikePoint(Unit actor, List<Unit> targets) {
    final homes = targets.map((t) => views[t]!.home).toList();
    final cx = homes.map((h) => h.x).reduce((a, b) => a + b) / homes.length;
    final cy = homes.map((h) => h.y).reduce((a, b) => a + b) / homes.length;
    final dir = actor.side == Side.player ? -1 : 1;
    final reach = actor.binhChung == BinhChung.kyBinh ? 120.0 : 96.0;
    return Vector2(cx + dir * reach, cy + 2);
  }

  Future<void> _showAll(List<BattleEvent> effects) async {
    for (final e in effects) {
      await _show(e, quick: true);
    }
  }

  Future<void> _show(BattleEvent e, {bool quick = false}) async {
    switch (e) {
      case Damaged():
        final v = views[e.target]!;
        v
          ..takeHit(e.amount)
          ..flash();
        final src = e.source;
        if (src != null) {
          final spirit =
              e.type == DamageType.spiritual ||
              src.binhChung == BinhChung.thuatSi;
          _fx(
            spirit ? vfxSpiritBurst : vfxSlash,
            e.target,
            flip: src.side == Side.enemy,
          );
          final slot = _skill?.slot;
          if (!_landed || e.crit) {
            _land(
              slot == SkillSlot.ultimate && !_landed
                  ? HitPower.ultimate
                  : e.crit
                  ? HitPower.crit
                  : slot == SkillSlot.skill
                  ? HitPower.skill
                  : HitPower.basic,
              v.home - Vector2(0, v.figureHeight / 2),
            );
            _landed = true;
          }
        }
        final at = v.home - Vector2(0, v.figureHeight * 0.75);
        if (e.amount > 0 || e.absorbed == 0) {
          _float(
            '${e.amount}',
            at,
            e.crit ? const Color(0xFFFFD54F) : const Color(0xFFFFFFFF),
            size: e.crit ? 13 : 10,
          );
        }
        if (e.absorbed > 0) {
          _float(
            '(${e.absorbed})',
            at + Vector2(0, -10),
            const Color(0xFF4DD0E1),
            size: 8,
          );
        }
        if (e.modifier > 1.25) {
          _float(
            'Khắc!',
            at + Vector2(0, -20),
            const Color(0xFFFF8A65),
            size: 8,
          );
        } else if (e.modifier < 1) {
          _float(
            'Bị khắc',
            at + Vector2(0, -20),
            const Color(0xFF90A4AE),
            size: 8,
          );
        }
        await wait(quick ? 0.05 : 0.35);
      case Healed():
        _fx(vfxHeal, e.target);
        final v = views[e.target]!..heal(e.amount);
        _float('+${e.amount}', _above(v), const Color(0xFF81C784));
        await wait(0.05);
      case ShieldGained():
        _fx(vfxShield, e.target);
        _float(
          'Khiên',
          _above(views[e.target]!),
          const Color(0xFF4DD0E1),
          size: 8,
        );
      case StatusApplied():
        if (e.kind == StatusKind.guard || e.kind == StatusKind.shield) {
          if (e.kind == StatusKind.guard) {
            _float(
              'Thủ',
              _above(views[e.target]!),
              const Color(0xFF64B5F6),
              size: 8,
            );
          }
          break;
        }
        switch (e.kind) {
          case StatusKind.stun || StatusKind.energyLock:
            _fx(vfxBind, e.target);
          case StatusKind.moraleUp || StatusKind.empowered:
            _fx(vfxMorale, e.target);
          default:
        }
        final (_, color) = statusBadge(e.kind);
        _float(
          e.kind.label,
          _above(views[e.target]!) + Vector2(0, -12),
          color,
          size: 8,
        );
        await wait(0.04);
      case EnergyChanged():
        final v = views[e.unit]!;
        v.shownEnergy = (v.shownEnergy + e.delta).clamp(0, Unit.maxEnergy);
        if (e.delta < 0 && e.unit.def.ultimate != null && e.delta.abs() >= 10) {
          _float(
            '${e.delta} nộ',
            _above(v) + Vector2(0, 8),
            const Color(0xFFF2C14E),
            size: 7,
          );
        }
      case TimelineMoved():
        if (!e.toFront) {
          _float(
            'Lùi lượt',
            _above(views[e.unit]!) + Vector2(0, -24),
            const Color(0xFFB0BEC5),
            size: 7,
          );
        }
      case HpPaid():
        final v = views[e.unit]!..takeHit(e.amount);
        _float('-${e.amount}', _above(v), const Color(0xFFE57373), size: 8);
        await wait(0.1);
      case TurnSkipped():
        _log('${e.unit.name} bị choáng, mất lượt');
        _float('Choáng', _above(views[e.unit]!), const Color(0xFFFFD54F));
        await wait(0.5);
      case BinhChungSwitched():
        _log('${e.unit.name} đổi sang ${e.to.label}');
        await views[e.unit]!.rebuildTroop();
        _float(
          e.to.label,
          _above(views[e.unit]!),
          binhChungColor(e.to),
          size: 9,
        );
        await wait(0.3);
      case Defeated():
        _log('${e.unit.name} ngã xuống');
        _fx(vfxDefeat, e.unit);
        views[e.unit]!
          ..shownHp = 0
          ..fadeOut();
        await wait(quick ? 0.1 : 0.3);
      case BattleEnded():
        _log(e.winner == Side.player ? 'Chiến thắng!' : 'Thất bại');
      case StatusRemoved() || TurnStarted() || ActionUsed() || ActionResolved():
        break;
    }
  }

  Vector2 _above(UnitView v) => v.home - Vector2(0, v.figureHeight + 4);

  void _float(String text, Vector2 at, Color color, {double size = 10}) {
    world.add(FloatingText(text, at.clone(), color, size: size));
  }

  void _log(String line) {
    hud.log.add(line);
    if (hud.log.length > 30) hud.log.removeAt(0);
  }

  /// Waits [seconds] of game time, so the ×2 toggle speeds it up.
  Future<void> wait(double seconds) {
    final done = Completer<void>();
    add(
      TimerComponent(
        period: seconds,
        removeOnFinish: true,
        onTick: done.complete,
      ),
    );
    return done.future;
  }
}

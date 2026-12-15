import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:battle_engine/battle_engine.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:flutter/painting.dart' show TextStyle, FontWeight, Shadow;

import 'battle_game.dart';
import 'look.dart';

enum UnitAnim { idle, attack }

/// One figure in a troop: a hero or a soldier.
class Figure extends SpriteAnimationGroupComponent<UnitAnim> {
  Figure({
    required SpriteSet set,
    required Images images,
    required Vector2 position,
    required this.isHero,
    ColorFilter? filter,
    bool flip = false,
  }) : restFilter = filter,
       super(
         animations: _animations(set, images),
         current: UnitAnim.idle,
         size: set.frameSize,
         anchor: Anchor(set.feetX, 1),
         position: position,
         priority: position.y.toInt(),
       ) {
    if (filter != null) paint.colorFilter = filter;
    if (flip) flipHorizontally();
  }

  final bool isHero;
  final ColorFilter? restFilter;
  bool fallen = false;
  final double _phase = Random().nextDouble() * pi * 2;
  double _t = 0;

  static Map<UnitAnim, SpriteAnimation> _animations(
    SpriteSet set,
    Images images,
  ) {
    Sprite frame(int i) => Sprite(images.fromCache(set.frame(i)));
    return {
      UnitAnim.idle: SpriteAnimation.spriteList([frame(0)], stepTime: 1),
      UnitAnim.attack: SpriteAnimation.spriteList(
        [frame(4), frame(5), frame(6), frame(7)],
        stepTime: 0.09,
        loop: false,
      ),
    };
  }

  Future<void> playAttack() {
    current = UnitAnim.attack;
    final ticker = animationTickers![UnitAnim.attack]!..reset();
    final done = Completer<void>();
    ticker.onComplete = () {
      current = UnitAnim.idle;
      if (!done.isCompleted) done.complete();
    };
    return done.future;
  }

  void fall({bool animate = true}) {
    if (fallen) return;
    fallen = true;
    if (animate) {
      add(OpacityEffect.to(0, EffectController(duration: 0.4)));
    } else {
      opacity = 0;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (!fallen && current == UnitAnim.idle) {
      // One-frame idle: a slow breath, about 1 px at the head.
      scale.y = 1 + 0.016 * sin(_t * 2.2 + _phase);
    }
  }
}

/// One unit on the field: a troop of figures, shadow, HP and energy bars,
/// badges.
///
/// Bars show [shownHp] and [shownEnergy], which follow the animation, not
/// the engine state, so a hit lands on screen when the blow does. Soldiers
/// fall as the troop loses HP; a hero stands until the unit is defeated.
class UnitView extends PositionComponent
    with TapCallbacks, HasGameReference<BattleGame> {
  UnitView(this.unit)
    : home = homeFor(unit.side, unit.slot),
      super(anchor: Anchor.bottomCenter);

  final Unit unit;
  final Vector2 home;
  late int shownHp = unit.hp;
  late int shownEnergy = unit.energy;

  bool targetable = false;
  bool isCurrent = false;
  bool _fading = false;
  double _t = 0;

  final List<Figure> _figures = [];
  BinhChung? _builtFor;
  late final label = UnitLabel(this);

  static final _barBg = Paint()..color = const Color(0xCC111118);
  static final _hpPaint = Paint()..color = const Color(0xFF6BD46B);
  static final _hpLowPaint = Paint()..color = const Color(0xFFE5625A);
  static final _energyPaint = Paint()..color = const Color(0xFFF2C14E);
  static final _energyFullPaint = Paint()..color = const Color(0xFFFFF59D);
  static final _shadow = Paint()..color = const Color(0x44000000);

  static final _tag = TextPaint(
    style: const TextStyle(
      fontSize: 9,
      color: Color(0xFFF5F0E6),
      fontWeight: FontWeight.w600,
      shadows: [Shadow(color: Color(0xFF000000), offset: Offset(0.8, 0.8))],
    ),
  );
  static final _badgeText = TextPaint(
    style: const TextStyle(
      fontSize: 7,
      color: Color(0xFF111111),
      fontWeight: FontWeight.w800,
    ),
  );

  /// Where the troop's feet centre sits inside this component.
  Vector2 get _feet => Vector2(size.x / 2, size.y - 14);

  /// Height of the tallest figure, for placing floating text.
  double get figureHeight => isMounted(unit) ? 96 : 72;

  @override
  Future<void> onLoad() async {
    position = home.clone();
    priority = home.y.toInt();
    await rebuildTroop();
    await parent!.add(label);
  }

  /// Rebuilds the figures for the unit's current binh chủng (mounting or
  /// dismounting when it switches to or from Kỵ binh).
  Future<void> rebuildTroop() async {
    if (_builtFor == unit.binhChung && _figures.isNotEmpty) return;
    _builtFor = unit.binhChung;
    for (final f in _figures) {
      f.removeFromParent();
    }
    _figures.clear();

    final mounted = isMounted(unit);
    size = mounted ? Vector2(140, 116) : Vector2(110, 100);
    final dir = unit.side == Side.player ? 1.0 : -1.0;
    for (final spot in troopLayout(unit)) {
      final set = spot.hero
          ? (mounted ? heroMounted : heroFoot)
          : soldierSetFor(unit);
      _figures.add(
        Figure(
          set: set,
          images: game.images,
          position: _feet + Vector2(spot.dx * dir, spot.dy),
          isHero: spot.hero,
          filter: spot.hero ? heroFilter(unit) : soldierFilter(unit),
          flip: unit.side == Side.enemy,
        ),
      );
    }
    await addAll(_figures);
    _updateSoldiers(animate: false);
  }

  /// Every figure attacks, soldiers a beat after the lead.
  Future<void> playAttack() {
    final standing = _figures.where((f) => !f.fallen).toList();
    if (standing.isEmpty) return Future.value();
    final lead = standing.firstWhere(
      (f) => f.isHero,
      orElse: () => standing.last,
    );
    var delay = 0.0;
    for (final f in standing.where((f) => f != lead)) {
      delay += 0.05;
      add(
        TimerComponent(
          period: delay,
          removeOnFinish: true,
          onTick: () {
            if (!f.fallen) f.playAttack();
          },
        ),
      );
    }
    return lead.playAttack();
  }

  Future<void> moveTo(
    Vector2 to,
    double seconds, {
    Curve curve = Curves.easeOut,
  }) {
    final done = Completer<void>();
    priority = to.y.toInt() + 1000; // in front while charging
    add(
      MoveToEffect(
        to,
        EffectController(duration: seconds, curve: curve),
        onComplete: () {
          priority = to == home ? home.y.toInt() : to.y.toInt() + 1000;
          done.complete();
        },
      ),
    );
    return done.future;
  }

  /// Draws every figure as a solid ink silhouette (the impact frame).
  void silhouette(bool on) {
    _ink = on;
    for (final f in _figures) {
      f.paint.colorFilter = on
          ? const ColorFilter.mode(Color(0xFF15121C), BlendMode.srcIn)
          : f.restFilter;
    }
  }

  bool _ink = false;

  void flash() {
    for (final f in _figures.where((f) => !f.fallen)) {
      f.paint.colorFilter = const ColorFilter.mode(
        Color(0xFFFFFFFF),
        BlendMode.srcATop,
      );
    }
    add(
      TimerComponent(
        period: 0.08,
        removeOnFinish: true,
        onTick: () {
          for (final f in _figures) {
            f.paint.colorFilter = f.restFilter;
          }
        },
      ),
    );
    add(
      MoveEffect.by(
        Vector2(unit.side == Side.player ? -3 : 3, 0),
        EffectController(duration: 0.05, reverseDuration: 0.05, repeatCount: 2),
      ),
    );
  }

  /// Soldiers fall as HP drops: a troop at half HP has about half its
  /// soldiers left. The hero stays until the unit is defeated; a troop
  /// without a hero keeps its last soldier until then.
  void _updateSoldiers({bool animate = true}) {
    final soldiers = _figures.where((f) => !f.isHero).toList();
    final share = (shownHp / unit.maxHp).clamp(0.0, 1.0);
    final hasHero = _figures.any((f) => f.isHero);
    final standing = (soldiers.length * share).ceil();
    final keep = shownHp <= 0 ? 0 : (hasHero ? standing : max(1, standing));
    for (var i = 0; i < soldiers.length - keep; i++) {
      soldiers[i].fall(animate: animate);
    }
  }

  void takeHit(int amount) {
    shownHp = max(0, shownHp - amount);
    _updateSoldiers();
  }

  void heal(int amount) {
    shownHp = min(unit.maxHp, shownHp + amount);
  }

  void fadeOut() {
    if (_fading) return;
    _fading = true;
    for (final f in _figures) {
      f.fall();
    }
  }

  /// Snap bars to the engine state.
  void sync() {
    shownHp = unit.hp;
    shownEnergy = unit.energy;
    if (!unit.alive) {
      fadeOut();
    } else {
      _updateSoldiers();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void onTapDown(TapDownEvent event) => game.onUnitTapped(unit);

  @override
  void render(Canvas canvas) {
    if (_fading || _ink) return;
    final feet = _feet.toOffset();
    final w = isMounted(unit) ? 120.0 : 88.0;

    canvas.drawOval(
      Rect.fromCenter(center: feet, width: w, height: 30),
      _shadow,
    );

    if (isCurrent || targetable) {
      final pulse = 0.5 + 0.5 * sin(_t * 8);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = isCurrent
            ? const Color(0xFFFFFFFF)
            : Color.lerp(
                const Color(0xFFFFC107),
                const Color(0xFFFFF59D),
                pulse,
              )!;
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: w + 10, height: 36),
        ring,
      );
    }
  }
}

/// HP and energy bars, name and badges for a [UnitView], drawn above every
/// troop so squads standing in front never hide them.
class UnitLabel extends PositionComponent {
  UnitLabel(this.view) : super(priority: 4000);

  final UnitView view;

  Unit get unit => view.unit;

  @override
  void update(double dt) {
    super.update(dt);
    position = view.position + Vector2(0, -14);
  }

  @override
  void render(Canvas canvas) {
    if (view._fading || view._ink) return;
    const feet = Offset.zero;
    // Bars under the troop: HP, then energy.
    const barW = 48.0;
    final left = feet.dx - barW / 2;
    final top = feet.dy + 20;
    canvas.drawRect(
      Rect.fromLTWH(left - 1, top - 1, barW + 2, 7),
      UnitView._barBg,
    );
    final hpShare = (view.shownHp / unit.maxHp).clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(left, top, barW * hpShare, 3.5),
      hpShare < 0.3 ? UnitView._hpLowPaint : UnitView._hpPaint,
    );
    final shield = unit.status(StatusKind.shield)?.amount ?? 0;
    if (shield > 0) {
      final s = (shield / unit.maxHp).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromLTWH(left, top, barW * s, 1.2),
        Paint()..color = const Color(0xFF4DD0E1),
      );
    }
    if (unit.def.ultimate != null) {
      final e = view.shownEnergy / Unit.maxEnergy;
      canvas.drawRect(
        Rect.fromLTWH(left, top + 3.5, barW * e, 1.8),
        e >= 1 ? UnitView._energyFullPaint : UnitView._energyPaint,
      );
    }

    // Binh chủng badge left of the bar.
    final badge = Rect.fromLTWH(left - 11, top - 2, 9, 9);
    canvas.drawRect(badge, Paint()..color = binhChungColor(unit.binhChung));
    UnitView._badgeText.render(
      canvas,
      binhChungLetter(unit.binhChung),
      Vector2(badge.center.dx, badge.center.dy),
      anchor: Anchor.center,
    );

    // Name tag.
    UnitView._tag.render(
      canvas,
      shortName(unit),
      Vector2(feet.dx, top + 7),
      anchor: Anchor.topCenter,
    );

    // Status pips right of the bar.
    var x = left + barW + 3;
    for (final s in unit.statuses.take(4)) {
      final (letter, color) = statusBadge(s.kind);
      final r = Rect.fromLTWH(x, top - 2, 9, 9);
      canvas.drawRect(r, Paint()..color = color);
      UnitView._badgeText.render(
        canvas,
        letter,
        Vector2(r.center.dx, r.center.dy),
        anchor: Anchor.center,
      );
      x += 10;
    }
  }
}

/// A number or word that floats up and disappears.
class FloatingText extends TextComponent {
  FloatingText(String text, Vector2 at, Color color, {double size = 10})
    : super(
        text: text,
        position: at,
        anchor: Anchor.bottomCenter,
        priority: 5000,
        textRenderer: TextPaint(
          style: TextStyle(
            fontSize: size * 1.3,
            fontWeight: FontWeight.w900,
            color: color,
            shadows: const [
              Shadow(color: Color(0xFF000000), offset: Offset(1, 1)),
            ],
          ),
        ),
      );

  @override
  Future<void> onLoad() async {
    add(MoveByEffect(Vector2(0, -22), EffectController(duration: 0.8)));
    add(RemoveEffect(delay: 0.9));
  }
}

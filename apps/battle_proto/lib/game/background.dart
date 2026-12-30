import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:battle_engine/battle_engine.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';

import 'look.dart';

/// The scene behind a battle: a mountain pass, wooded hills, a shore among
/// islets, or the river at dusk.
///
/// The river is drawn in tide steps: river-0 is low water with the stakes bare;
/// from river-4 up they are hidden under it. Without a tide it stays high and
/// empty. Built by build_pass.py, build_forest.py, build_coast.py and
/// build_river.py in docs/battle/sprite-test.
class Battlefield extends SpriteComponent with HasGameReference {
  Battlefield()
    : super(size: Vector2(worldWidth, worldHeight), priority: -1000) {
    paint.filterQuality = FilterQuality.none;
  }

  static const _steps = 6;
  static const _stepTime = 0.14;
  static const _pass = 'backgrounds/pass.png';
  static const _forest = 'backgrounds/forest.png';
  static const _coast = 'backgrounds/coast.png';
  static final images = [
    _pass,
    _forest,
    _coast,
    for (var i = 0; i <= _steps; i++) 'backgrounds/river-$i.png',
    RiverShip.afloat,
    RiverShip.wrecked,
  ];

  final _ships = [
    RiverShip(Vector2(520, 192)),
    RiverShip(Vector2(655, 214)),
    RiverShip(Vector2(800, 200)),
  ];
  late final List<Sprite> _water;
  late final Sprite _land, _woods, _shore;
  int _step = _steps, _goal = _steps;
  double _t = 0;

  @override
  Future<void> onLoad() async {
    _water = [
      for (var i = 0; i <= _steps; i++)
        Sprite(game.images.fromCache('backgrounds/river-$i.png')),
    ];
    _land = Sprite(game.images.fromCache(_pass));
    _woods = Sprite(game.images.fromCache(_forest));
    _shore = Sprite(game.images.fromCache(_coast));
    sprite = _land;
    await parent!.addAll(_ships);
  }

  /// The water hides the stakes until the tide turns, then bares them.
  static int _stepFor(Tide? t) => t == null
      ? _steps
      : t.falling
      ? t.level
      : _steps - Tide.maxLevel + t.level;

  /// Sets the scene for a battle's first round: water where [tide] has it, and
  /// the fleet afloat if it is a fleet that came.
  void reset(FieldKind field, Tide? tide) {
    _step = _goal = _stepFor(tide);
    sprite = switch (field) {
      FieldKind.plain => _land,
      FieldKind.forest => _woods,
      FieldKind.coast => _shore,
      FieldKind.bank || FieldKind.river => _water[_step],
    };
    for (final s in _ships) {
      s
        ..refloat()
        ..isVisible = field == FieldKind.river;
    }
  }

  /// Lets the water rise or fall to [tide].
  void flowTo(Tide tide) => _goal = _stepFor(tide);

  /// The stakes go through the hulls.
  void wreck() {
    for (final s in _ships) {
      s.wreck();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_step == _goal) return;
    _t += dt;
    if (_t < _stepTime) return;
    _t = 0;
    _step += (_goal - _step).sign;
    sprite = _water[_step];
  }
}

/// One of the invaders' ships out on the river, [at] its waterline.
class RiverShip extends SpriteComponent with HasGameReference, HasVisibility {
  RiverShip(this.at)
    : super(
        position: at.clone(),
        anchor: Anchor.bottomCenter,
        priority: -900 + at.y.toInt(),
      );

  static const afloat = 'backgrounds/ship-afloat.png';
  static const wrecked = 'backgrounds/ship-wrecked.png';

  final Vector2 at;
  late final _phase = at.x;
  bool _wrecked = false;
  double _t = 0;

  @override
  Future<void> onLoad() async {
    refloat();
  }

  void refloat() {
    _wrecked = false;
    position = at.clone();
    _show(afloat);
  }

  void wreck() {
    if (_wrecked) return;
    _wrecked = true;
    // The wreck's stakes stand in the water below the hull.
    position = at + Vector2(0, 10);
    _show(wrecked);
    add(
      MoveByEffect(
        Vector2(3, 0),
        EffectController(duration: 0.05, alternate: true, repeatCount: 4),
      ),
    );
  }

  void _show(String image) {
    sprite = Sprite(game.images.fromCache(image));
    size = sprite!.srcSize;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_wrecked) return;
    // Rides the swell by a whole pixel.
    _t += dt;
    y = at.y + sin(_t * 1.3 + _phase).roundToDouble();
  }
}

import 'dart:ui' as ui;

import 'package:battle_engine/battle_engine.dart';
import 'package:flame/cache.dart';
import 'package:flutter/rendering.dart';

import '../game/look.dart';

/// A squad standing still, as drawn on the map and in the stage sheet.
class Troop {
  const Troop(this.figures, {this.facingLeft = true});

  /// The squad [unit] leads in battle.
  factory Troop.of(Unit unit) => Troop([
    for (final spot in troopLayout(unit))
      (
        set: spot.hero ? heroSetFor(unit) : soldierSetFor(unit),
        at: Offset(spot.dx, spot.dy),
        filter: spot.hero ? heroFilter(unit) : soldierFilter(unit),
      ),
  ], facingLeft: unit.side == Side.enemy);

  /// [unit] alone, without the soldiers.
  factory Troop.leader(Unit unit) => Troop([
    (set: heroSetFor(unit), at: Offset.zero, filter: heroFilter(unit)),
  ], facingLeft: unit.side == Side.enemy);

  /// The squad that stands for [stage]: its general's, or its first one.
  factory Troop.ofStage(StageDef stage) {
    final enemies = buildSide(stage.enemies, Side.enemy);
    return Troop.of(
      enemies.firstWhere((u) => u.def.isHero, orElse: () => enemies.first),
    );
  }

  /// Our own soldiers, holding a stage that has been won.
  factory Troop.ours() => Troop(_squad(tranSoldierFoot), facingLeft: false);

  /// Invaders at a stage nobody has made yet: says nothing about who they are.
  factory Troop.unknown({required bool boss}) =>
      Troop(boss ? _riders : _squad(nguyenSoldierFoot));

  static List<TroopFigure> _squad(SpriteSet set) => [
    for (final at in const [
      Offset(-30, 0),
      Offset(-8, -12),
      Offset(-4, 12),
      Offset(18, 0),
    ])
      (set: set, at: at, filter: null),
  ];

  static final List<TroopFigure> _riders = [
    for (final at in const [Offset(-34, -12), Offset(-28, 12), Offset(18, 0)])
      (set: nguyenSoldierMounted, at: at, filter: null),
  ];

  final List<TroopFigure> figures;
  final bool facingLeft;
}

typedef TroopFigure = ({SpriteSet set, Offset at, ColorFilter? filter});

/// Draws a [Troop] with its feet at [feetY], centred.
class TroopPainter extends CustomPainter {
  TroopPainter(
    this.troop, {
    required this.images,
    required this.feetY,
    this.scale = 1,
    this.faded = false,
    this.opacity = 1,
    this.ring,
  });
  final Troop troop;

  /// Where the game keeps the sprites it has loaded.
  final Images images;
  final double feetY;
  final double scale;

  /// Drained of colour, for stages that can't be fought.
  final bool faded;
  final double opacity;

  /// Colour of the ring round the troop's feet, if any.
  final Color? ring;

  static final _grey = troopFilter(const Color(0xFF9A98A6), 1);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, feetY)
      ..scale(scale);
    final alone = troop.figures.length == 1;
    final ground = Rect.fromCenter(
      center: const Offset(0, -2),
      width: alone ? 48 : 96,
      height: alone ? 14 : 34,
    );
    canvas.drawOval(
      ground,
      Paint()..color = Color.fromRGBO(20, 18, 10, 0.32 * opacity),
    );
    if (ring case final color?) {
      canvas.drawOval(
        ground.inflate(4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color,
      );
    }
    if (troop.facingLeft) canvas.scale(-1, 1);
    // The nearer figures cover the ones behind.
    final figures = [...troop.figures]
      ..sort((a, b) => a.at.dy.compareTo(b.at.dy));
    for (final f in figures) {
      final ui.Image image = images.fromCache(f.set.frame(0));
      canvas.drawImage(
        image,
        f.at - Offset(f.set.frameSize.x * f.set.feetX, f.set.frameSize.y),
        Paint()
          ..filterQuality = FilterQuality.none
          ..color = Color.fromRGBO(255, 255, 255, opacity)
          ..colorFilter = faded ? _grey : f.filter,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TroopPainter old) =>
      old.troop != troop ||
      old.feetY != feetY ||
      old.scale != scale ||
      old.faded != faded ||
      old.opacity != opacity ||
      old.ring != ring;
}

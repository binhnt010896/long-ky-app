import 'dart:ui';

import 'package:flame/components.dart';

import 'look.dart';

/// Bạch Đằng river at dusk, drawn in flat pixel bands. A placeholder until
/// battlefield art is made.
class RiverBackground extends PositionComponent {
  RiverBackground()
    : super(size: Vector2(worldWidth, worldHeight), priority: -1000);

  static final _sky = [
    const Color(0xFF2B2440),
    const Color(0xFF3E2F52),
    const Color(0xFF5B3D5C),
    const Color(0xFF86505E),
    const Color(0xFFB4675E),
  ];

  /// The art is drawn on a 640×360 grid and scaled to the world.
  static const _artScale = worldWidth / 640;

  @override
  void render(Canvas canvas) {
    canvas.scale(_artScale);
    final p = Paint();
    // Sky in hard bands.
    for (var i = 0; i < _sky.length; i++) {
      p.color = _sky[i];
      canvas.drawRect(Rect.fromLTWH(0, i * 22.0, 640, 22), p);
    }
    // Far karst hills.
    p.color = const Color(0xFF3A3150);
    canvas.drawPath(
      _ridge(
        '0 92 40 70 70 84 110 52 150 80 200 66 250 88 300 60 340 78 400 48 450 82 520 62 570 86 640 70',
        120,
      ),
      p,
    );
    p.color = const Color(0xFF2C2A3F);
    canvas.drawPath(
      _ridge(
        '0 110 60 96 120 112 190 92 260 114 330 100 420 116 500 98 580 112 640 102',
        130,
      ),
      p,
    );
    // River with a falling tide line.
    p.color = const Color(0xFF34506B);
    canvas.drawRect(const Rect.fromLTWH(0, 126, 640, 34), p);
    p.color = const Color(0xFF4C6F8C);
    for (var x = 0.0; x < 640; x += 36) {
      canvas.drawRect(Rect.fromLTWH(x + (x % 72 == 0 ? 6 : 20), 134, 10, 2), p);
      canvas.drawRect(Rect.fromLTWH(x + 14, 148, 8, 2), p);
    }
    // Stakes showing at low tide.
    p.color = const Color(0xFF2A1E1A);
    for (final x in const <double>[182, 214, 246, 278, 362, 394, 426, 458]) {
      canvas.drawRect(Rect.fromLTWH(x, 140, 3, 18), p);
      canvas.drawRect(Rect.fromLTWH(x + 1, 136, 1, 4), p);
    }
    // Mud bank and field.
    p.color = const Color(0xFF5A4A3A);
    canvas.drawRect(const Rect.fromLTWH(0, 160, 640, 8), p);
    p.color = const Color(0xFF4E5A3A);
    canvas.drawRect(const Rect.fromLTWH(0, 168, 640, 360 - 168), p);
    p.color = const Color(0xFF56643F);
    for (var y = 178.0; y < 360; y += 14) {
      for (var x = (y ~/ 14).isEven ? 0.0 : 18.0; x < 640; x += 36) {
        canvas.drawRect(Rect.fromLTWH(x, y, 6, 2), p);
      }
    }
  }

  /// [points] is "x y x y ..." along the ridge line.
  Path _ridge(String points, double base) {
    final pts = points.split(' ').map(double.parse).toList();
    final path = Path()..moveTo(0, base);
    for (var i = 0; i < pts.length; i += 2) {
      path.lineTo(pts[i], pts[i + 1]);
    }
    path
      ..lineTo(640, base)
      ..close();
    return path;
  }
}

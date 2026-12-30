import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'look.dart';
import 'vfx_data.dart';

/// Plays one pre-rendered effect once, standing on [at], then removes itself.
class VfxEffect extends SpriteAnimationComponent {
  VfxEffect(VfxSheet sheet, Image image, Vector2 at, {bool flip = false})
    : super(
        animation: SpriteAnimation.fromFrameData(
          image,
          SpriteAnimationData.sequenced(
            amount: sheet.frames,
            stepTime: 1 / sheet.fps,
            textureSize: Vector2(sheet.width, sheet.height),
            loop: false,
          ),
        ),
        removeOnFinish: true,
        position: at,
        anchor: Anchor(
          sheet.anchorX / sheet.width,
          sheet.anchorY / sheet.height,
        ),
        // Just in front of the unit standing on the same spot.
        priority: at.y.toInt() + 1,
      ) {
    if (flip) flipHorizontally();
  }
}

/// One arrow in flight, on a low arc from bow to target.
class Arrow extends PositionComponent {
  Arrow(this.from, this.to, {this.arc = 24})
    : super(position: from.clone(), priority: 1500);

  /// Seconds from bow to target.
  static const flight = 0.2;

  final Vector2 from, to;

  /// How far above the straight line the arrow rises.
  final double arc;
  double _t = 0;

  static final _shaft = Paint()..color = const Color(0xFFB08A5A);
  static final _head = Paint()..color = const Color(0xFFE6E9ED);
  static final _fletching = Paint()..color = const Color(0xFFD8CDB4);

  @override
  void update(double dt) {
    _t += dt / flight;
    if (_t >= 1) return removeFromParent();
    position = from + (to - from) * _t - Vector2(0, arc * sin(_t * pi));
    final way = to - from;
    angle = atan2(way.y - arc * pi * cos(_t * pi), way.x);
  }

  @override
  void render(Canvas canvas) {
    // In 2 px steps, like the art.
    canvas
      ..drawRect(const Rect.fromLTWH(-20, -1, 18, 2), _shaft)
      ..drawRect(const Rect.fromLTWH(-22, -2, 6, 4), _fletching)
      ..drawRect(const Rect.fromLTWH(-4, -2, 4, 4), _head);
  }
}

/// How hard a hit lands. The numbers follow Pixel VFX Codex's timing layer:
/// freeze on contact, shake in whole pixels, flash, then let go.
class HitPower {
  const HitPower(this.hitStop, this.shake, this.flash, {this.impact = false});

  /// Seconds the action freezes on contact.
  final double hitStop;

  /// Peak screen shake in world pixels.
  final double shake;

  /// Peak white over the whole field, 0–1.
  final double flash;

  /// A two-beat manga impact frame (ultimates).
  final bool impact;

  static const basic = HitPower(0.06, 1, 0.05);
  static const skill = HitPower(0.09, 2, 0.1);
  static const crit = HitPower(0.12, 3, 0.16);
  static const ultimate = HitPower(0.22, 4, 0.3, impact: true);
}

/// Screen shake, field flash and the impact frame. Runs on real time, so it
/// keeps moving while the battle is frozen in a hit-stop.
class HitFeel extends Component {
  HitFeel({required this.silhouette}) : super(priority: -500);

  /// Turns every unit into a black silhouette (true) or back (false).
  final void Function(bool on) silhouette;

  static const impactBeat = 0.08;
  static const _shakeTime = 0.32;
  static const _ink = Color(0xFF15121C);
  static const _paper = Color(0xFFF4EFE6);

  final _rng = Random();
  final _flash = _FlashLayer();
  double _shakeAmp = 0, _shakeAge = _shakeTime, _shakeStep = 0;
  Vector2 shakeOffset = Vector2.zero();
  double _flashPeak = 0, _flashAge = 1;
  double _impactAge = 1;
  Offset _impactAt = Offset.zero;
  List<(double, double)> _rays = const [];

  bool get impacting => _impactAge < impactBeat * 2;

  @override
  Future<void> onLoad() async {
    await parent!.add(_flash);
  }

  void kick(HitPower p, Vector2 at) {
    _shakeAmp = max(_shakeAmp * (1 - _shakeAge / _shakeTime), p.shake);
    _shakeAge = 0;
    _flashPeak = max(_flashPeak, p.flash);
    _flashAge = 0;
    if (p.impact) {
      _impactAge = 0;
      _impactAt = at.toOffset();
      _rays = [
        for (var i = 0; i < 14; i++)
          (
            i / 14 * 2 * pi + (_rng.nextDouble() - 0.5) * 0.3,
            0.05 + _rng.nextDouble() * 0.09,
          ),
      ];
      silhouette(true);
    }
  }

  /// Called by the game with real (unscaled, unfrozen) time.
  void advance(double dt) {
    // Shake: a new whole-pixel offset every 1/30 s, decaying to nothing.
    _shakeAge += dt;
    _shakeStep -= dt;
    if (_shakeAge >= _shakeTime) {
      shakeOffset.setZero();
    } else if (_shakeStep <= 0) {
      _shakeStep = 1 / 30;
      final a = _shakeAmp * pow(1 - _shakeAge / _shakeTime, 2);
      shakeOffset.setValues(
        ((_rng.nextDouble() * 2 - 1) * a).roundToDouble(),
        ((_rng.nextDouble() * 2 - 1) * a).roundToDouble(),
      );
    }
    // Flash: holds briefly, then falls off fast.
    _flashAge += dt;
    _flash.alpha = _flashAge < 0.03
        ? _flashPeak
        : _flashPeak * exp(-(_flashAge - 0.03) / 0.07);
    if (_flash.alpha < 0.01) _flashPeak = 0;
    // Impact frame: two beats, then colour comes back.
    if (impacting) {
      _impactAge += dt;
      if (!impacting) silhouette(false);
    }
  }

  @override
  void render(Canvas canvas) {
    if (!impacting) return;
    final second = _impactAge >= impactBeat;
    const field = Rect.fromLTWH(-20, -20, worldWidth + 40, worldHeight + 40);
    canvas.drawRect(field, Paint()..color = second ? _paper : _ink);
    final ray = Paint()..color = second ? _ink : _paper;
    const reach = worldWidth * 1.2;
    for (final (angle, width) in _rays) {
      final w = second ? width * 0.45 : width;
      final path = Path()
        ..moveTo(_impactAt.dx, _impactAt.dy)
        ..lineTo(
          _impactAt.dx + cos(angle - w) * reach,
          _impactAt.dy + sin(angle - w) * reach,
        )
        ..lineTo(
          _impactAt.dx + cos(angle + w) * reach,
          _impactAt.dy + sin(angle + w) * reach,
        )
        ..close();
      canvas.drawPath(path, ray);
    }
    if (!second) {
      canvas.drawCircle(_impactAt, 46, Paint()..color = _paper);
    }
  }
}

/// White over the whole field, above the units and below the numbers.
class _FlashLayer extends Component {
  _FlashLayer() : super(priority: 4500);

  double alpha = 0;

  @override
  void render(Canvas canvas) {
    if (alpha < 0.01) return;
    canvas.drawRect(
      const Rect.fromLTWH(-20, -20, worldWidth + 40, worldHeight + 40),
      Paint()..color = Color.fromRGBO(255, 255, 255, alpha),
    );
  }
}

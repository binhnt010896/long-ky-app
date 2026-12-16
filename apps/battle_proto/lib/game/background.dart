import 'package:flame/components.dart';

import 'look.dart';

/// The Bạch Đằng river at dusk: generated pixel art
/// (assets/images/backgrounds/bach-dang.png, 960×540), placed so the shore
/// sits just above the back row.
class RiverBackground extends SpriteComponent with HasGameReference {
  RiverBackground()
    : super(size: Vector2(worldWidth, worldHeight), priority: -1000);

  static const image = 'backgrounds/bach-dang.png';

  @override
  Future<void> onLoad() async {
    sprite = Sprite(game.images.fromCache(image));
  }
}

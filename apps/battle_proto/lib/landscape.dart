import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Keeps the game sideways whatever the window: turned a quarter on a phone
/// held upright, centred in a window taller than it is wide, and scaled down
/// when smaller than [minSize]. Every screen can count on landscape and on at
/// least that much room.
class LandscapeFrame extends StatelessWidget {
  const LandscapeFrame({required this.child, super.key});
  final Widget child;

  static const minSize = Size(780, 360);

  /// The squarest the game gets: 4:3.
  static const _maxHeight = 3 / 4;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final phone =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final turned = phone && media.size.height > media.size.width;
    final window = turned ? media.size.flipped : media.size;
    final box = Size(
      window.width,
      min(window.height, window.width * _maxHeight),
    );
    final scale = min(
      1.0,
      min(box.width / minSize.width, box.height / minSize.height),
    );
    final room = box / scale;

    // Turning puts our left edge at the top of the screen.
    EdgeInsets inner(EdgeInsets p) =>
        (turned ? EdgeInsets.fromLTRB(p.top, p.right, p.bottom, p.left) : p) /
        scale;

    return ColoredBox(
      color: const Color(0xFF15121C),
      child: RotatedBox(
        quarterTurns: turned ? 1 : 0,
        child: Center(
          child: SizedBox.fromSize(
            size: box,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: room,
                child: MediaQuery(
                  data: media.copyWith(
                    size: room,
                    padding: inner(media.padding),
                    viewPadding: inner(media.viewPadding),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

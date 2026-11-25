import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../state/providers.dart';
import '../state/unlock_store.dart';
import '../theme/content_assets.dart';
import 'circle_icon_button.dart';
import 'pressable.dart';
import 'unlock/art_gate.dart';

/// Opens the picture at [path] over the whole screen, to pinch and zoom.
Future<void> showArtViewer(
  BuildContext context, {
  required String path,
  String? label,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
      reverseTransitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
      pageBuilder: (_, __, ___) => _ArtViewer(path: path, label: label),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// Makes the picture beneath it tappable, with a small expand mark in the
/// corner. Nothing while the art for [visitKey] is still locked or being
/// revealed.
class ArtViewButton extends ConsumerWidget {
  const ArtViewButton({
    required this.visitKey,
    required this.path,
    this.label,
    this.padding = const EdgeInsets.all(VSSpacing.sm),
    super.key,
  });

  final String visitKey;
  final String path;
  final String? label;

  /// Where the expand mark sits within the bottom-right corner.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(artHiddenProvider(visitKey)) ||
        ref.watch(revealingProvider(visitKey))) {
      return const SizedBox.shrink();
    }
    final en = ref.watch(langProvider) == Lang.en;
    return Pressable(
      key: const ValueKey<String>('art-view'),
      semanticLabel: en ? 'View the picture full screen' : 'Xem ảnh toàn màn hình',
      pressedOpacity: 0.8,
      onTap: () => showArtViewer(context, path: path, label: label),
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: padding,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: VSColors.lacquerVoid.withValues(alpha: 0.72),
              border: Border.all(
                color: VSColors.inkPrimary.withValues(alpha: 0.28),
              ),
            ),
            child: const Icon(
              Icons.open_in_full_rounded,
              size: 15,
              color: VSColors.inkPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArtViewer extends StatefulWidget {
  const _ArtViewer({required this.path, this.label});

  final String path;
  final String? label;

  @override
  State<_ArtViewer> createState() => _ArtViewerState();
}

class _ArtViewerState extends State<_ArtViewer> {
  static const double _doubleTapScale = 2.5;

  final TransformationController _zoom = TransformationController();
  Offset _doubleTapAt = Offset.zero;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Zooms in on the spot tapped, or back out when already zoomed.
  void _toggleZoom() {
    if (_zoom.value.getMaxScaleOnAxis() > 1) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final shift = _doubleTapAt * (_doubleTapScale - 1);
    _zoom.value = Matrix4.translationValues(-shift.dx, -shift.dy, 0)
      ..multiply(Matrix4.diagonal3Values(_doubleTapScale, _doubleTapScale, 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey<String>('art-viewer'),
      backgroundColor: VSColors.lacquerVoid,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          GestureDetector(
            onDoubleTapDown: (details) => _doubleTapAt = details.localPosition,
            onDoubleTap: _toggleZoom,
            child: InteractiveViewer(
              transformationController: _zoom,
              minScale: 1,
              maxScale: 4,
              child: SizedBox.expand(
                child: Image(
                  image: contentImageProvider(widget.path),
                  fit: BoxFit.contain,
                  semanticLabel: widget.label,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      size: 32,
                      color: VSColors.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(VSSpacing.sm),
                child: CircleIconButton.close(
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

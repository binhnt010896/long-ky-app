import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

/// How far a page scrolls before its top bar gets a background.
const double kChromeSolidAfter = 24;

/// A page whose top buttons stay put while its content scrolls. The bar is
/// clear over the artwork and turns solid once the page moves, so text never
/// runs underneath the buttons.
class ScrollChrome extends StatefulWidget {
  const ScrollChrome({
    required this.body,
    required this.bar,
    this.pageKey,
    this.safeTop = true,
    this.onScrolled,
    super.key,
  });

  /// The scrolling content.
  final Widget body;

  /// The fixed buttons.
  final Widget bar;

  /// Identifies the page on show in a pager. A new page starts at its top, so
  /// the bar goes clear again.
  final Object? pageKey;

  /// Whether the bar must clear the status bar itself. False when the screen
  /// already sits inside a `SafeArea`.
  final bool safeTop;

  /// Called whenever the reader scrolls the page.
  final VoidCallback? onScrolled;

  @override
  State<ScrollChrome> createState() => _ScrollChromeState();
}

class _ScrollChromeState extends State<ScrollChrome> {
  bool _solid = false;

  @override
  void didUpdateWidget(ScrollChrome old) {
    super.didUpdateWidget(old);
    if (old.pageKey != widget.pageKey) _solid = false;
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final solid = n.metrics.pixels > kChromeSolidAfter;
    if (solid != _solid) setState(() => _solid = solid);
    if (n is ScrollUpdateNotification && n.metrics.pixels > 0) {
      widget.onScrolled?.call();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.body,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Stack(
            children: <Widget>[
              // Behind the buttons and untouchable, so a tap between them still
              // reaches the picture underneath.
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedContainer(
                    key: const ValueKey<String>('scroll-chrome-background'),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      color: _solid
                          ? VSColors.lacquerVoid.withValues(alpha: 0.96)
                          : VSColors.lacquerVoid.withValues(alpha: 0),
                      border: Border(
                        bottom: BorderSide(
                          color: _solid
                              ? VSColors.inkHairline
                              : VSColors.inkHairline.withValues(alpha: 0),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: VSSpacing.xs),
                child: widget.safeTop
                    ? SafeArea(bottom: false, child: widget.bar)
                    : widget.bar,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../content.dart';
import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/gear_panel.dart';
import '../hud/settings_panel.dart';
import 'stage_sheet.dart';
import 'troop.dart';

const _panel = Color(0xE01B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Where a stage stands for the player.
enum StageState {
  /// Won: our own troops hold it.
  won,

  /// The one to fight next.
  next,

  /// Can be fought, but isn't the next one.
  open,

  /// Waits for an earlier stage.
  locked,

  /// Not made yet.
  missing,
}

/// The chapter map: a wide landscape to scroll through, with the chapter's
/// twenty stages as troops along its road, and how far the player has come.
class StageMap extends StatefulWidget {
  const StageMap(this.game, {super.key});
  final BattleGame game;

  @override
  State<StageMap> createState() => _StageMapState();
}

class _StageMapState extends State<StageMap>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  BattleGame get game => widget.game;
  CampaignProgress get progress => game.store.progress;

  /// Where the map is scrolled to; opens on the stage to fight next.
  ScrollController? _scroll;

  @override
  void dispose() {
    _pulse.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  StageState _stateOf(StageDef? s) {
    if (s == null) return StageState.missing;
    if (progress.won(s)) return StageState.won;
    if (!progress.isOpen(content, s)) return StageState.locked;
    return progress.next(content)?.id == s.id
        ? StageState.next
        : StageState.open;
  }

  Future<void> _open(int number, StageDef? stage) async {
    game.audio.play(Sfx.click);
    if (stage == null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            width: min(320, MediaQuery.sizeOf(context).width - 32),
            duration: const Duration(seconds: 2),
            content: Text(
              'Màn $number sắp ra mắt',
              textAlign: TextAlign.center,
            ),
          ),
        );
      return;
    }
    final fight = await showStageSheet(context, game, stage);
    if (fight && mounted) await game.play(stage);
  }

  @override
  Widget build(BuildContext context) {
    final stages = {
      for (final s in content.stages)
        if (s.chapter == currentChapter) s.number: s,
    };
    return LayoutBuilder(
      builder: (context, box) {
        final view = box.biggest;
        // As tall as the screen; on very wide ones, as wide.
        final scale = max(
          view.height / chapterMap.size.height,
          view.width / chapterMap.size.width,
        );
        final size = chapterMap.size * scale;
        final scroll = _scroll ??= ScrollController(
          initialScrollOffset: _offsetFor(view.width, scale),
        );
        return ColoredBox(
          color: const Color(0xFF15121C),
          child: Stack(
            children: [
              ScrollConfiguration(
                behavior: const _DragWithAnything(),
                child: SingleChildScrollView(
                  controller: scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: RawImage(
                            image: game.images.fromCache(chapterMap.image),
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.none,
                          ),
                        ),
                        // The nearer troops cover the ones behind.
                        for (final n in _byDepth) _node(scale, n, stages[n]),
                      ],
                    ),
                  ),
                ),
              ),
              for (final side in [-1, 1])
                Positioned(
                  left: side < 0 ? 6 : null,
                  right: side > 0 ? 6 : null,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _ScrollArrow(
                      scroll: scroll,
                      side: side,
                      step: view.width * 0.6,
                    ),
                  ),
                ),
              Positioned(top: 8, left: 8, right: 8, child: _Header(game: game)),
            ],
          ),
        );
      },
    );
  }

  /// Puts the next stage (or the last one, once all are won) mid-screen.
  double _offsetFor(double viewWidth, double scale) {
    final stage = progress.next(content) ?? content.stagesInOrder.last;
    final x = chapterMap.stages[stage.number - 1].dx * scale;
    final end = chapterMap.size.width * scale - viewWidth;
    return (x - viewWidth / 2).clamp(0.0, max(0.0, end));
  }

  static final List<int> _byDepth =
      [for (var n = 1; n <= stagesPerChapter; n++) n]..sort(
        (a, b) =>
            chapterMap.stages[a - 1].dy.compareTo(chapterMap.stages[b - 1].dy),
      );

  Widget _node(double scale, int number, StageDef? stage) {
    final at = chapterMap.stages[number - 1] * scale;
    // Room for a general, and for the front rank plus the number and stars,
    // above and below the middle of a troop.
    final above = 78 * scale, below = 14 * scale + 20, width = 112 * scale;
    return Positioned(
      left: at.dx - width / 2,
      top: at.dy - above,
      width: width,
      height: above + below,
      child: _StageNode(
        game: game,
        number: number,
        stage: stage,
        state: _stateOf(stage),
        stars: stage == null ? 0 : progress.stars(stage).length,
        scale: scale,
        aboveFeet: above,
        pulse: _pulse,
        onTap: () => _open(number, stage),
      ),
    );
  }
}

/// Lets a mouse drag the map like a finger does.
class _DragWithAnything extends MaterialScrollBehavior {
  const _DragWithAnything();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(BuildContext _, Widget child, ScrollableDetails _) =>
      child;
}

/// Moves the map along; gone when there is no more map that way.
class _ScrollArrow extends StatelessWidget {
  const _ScrollArrow({
    required this.scroll,
    required this.side,
    required this.step,
  });
  final ScrollController scroll;

  /// -1 for left, 1 for right.
  final int side;
  final double step;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, _) {
        if (!scroll.hasClients || !scroll.position.hasContentDimensions) {
          // Not laid out yet: look again once it is.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) (context as Element).markNeedsBuild();
          });
          return const SizedBox.shrink();
        }
        final p = scroll.position;
        final more = side < 0
            ? p.pixels > p.minScrollExtent + 1
            : p.pixels < p.maxScrollExtent - 1;
        if (!more) return const SizedBox.shrink();
        return IconButton(
          tooltip: side < 0 ? 'Sang trái' : 'Sang phải',
          style: IconButton.styleFrom(
            backgroundColor: _panel,
            foregroundColor: _gold,
            side: const BorderSide(color: Color(0x55F2C14E)),
          ),
          icon: Icon(side < 0 ? Icons.chevron_left : Icons.chevron_right),
          onPressed: () => unawaited(
            scroll.animateTo(
              (p.pixels + side * step).clamp(
                p.minScrollExtent,
                p.maxScrollExtent,
              ),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
            ),
          ),
        );
      },
    );
  }
}

class _StageNode extends StatelessWidget {
  const _StageNode({
    required this.game,
    required this.number,
    required this.stage,
    required this.state,
    required this.stars,
    required this.scale,
    required this.aboveFeet,
    required this.pulse,
    required this.onTap,
  });
  final BattleGame game;
  final int number;
  final StageDef? stage;
  final StageState state;
  final int stars;
  final double scale;
  final double aboveFeet;
  final Animation<double> pulse;
  final VoidCallback onTap;

  bool get _boss => number % 5 == 0;

  String get _spoken => switch (state) {
    StageState.won => 'Màn $number, đã thắng, $stars sao',
    StageState.next => 'Màn $number, đang chờ đánh',
    StageState.open => 'Màn $number, đánh được',
    StageState.locked => 'Màn $number, chưa mở',
    StageState.missing => 'Màn $number, sắp ra mắt',
  };

  @override
  Widget build(BuildContext context) {
    final troop = switch (state) {
      StageState.won => Troop.ours(),
      StageState.missing => Troop.unknown(boss: _boss),
      _ => Troop.ofStage(stage!),
    };
    final faded = state == StageState.locked || state == StageState.missing;
    return Semantics(
      button: true,
      label: _spoken,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: state == StageState.next
                      ? pulse
                      : kAlwaysDismissedAnimation,
                  builder: (_, _) => CustomPaint(
                    painter: TroopPainter(
                      troop,
                      images: game.images,
                      feetY: aboveFeet,
                      scale: scale * (_boss ? 1.12 : 1),
                      faded: faded,
                      opacity: state == StageState.missing ? 0.6 : 1,
                      ring: state == StageState.next
                          ? _gold.withValues(alpha: 0.45 + 0.55 * pulse.value)
                          : null,
                    ),
                  ),
                ),
              ),
              if (state == StageState.next)
                Positioned(
                  left: 0,
                  right: 0,
                  top: aboveFeet - (_boss ? 84 : 66) * scale - 16,
                  child: AnimatedBuilder(
                    animation: pulse,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(0, -5 * pulse.value),
                      child: child,
                    ),
                    child: const _NextMarker(),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: aboveFeet + 14 * scale,
                child: Center(child: _plate()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The stage's number, with its stars or a lock.
  Widget _plate() {
    final dim = state == StageState.missing || state == StageState.locked;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: state == StageState.next ? _gold : _panel,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: _boss
              ? (dim ? const Color(0x99F2C14E) : _gold)
              : const Color(0x33FFFFFF),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$number',
            style: TextStyle(
              color: state == StageState.next
                  ? const Color(0xFF15121C)
                  : dim
                  ? _muted
                  : _ink,
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (state == StageState.won) ...[
            const SizedBox(width: 3),
            for (var i = 0; i < StarGoal.values.length; i++)
              Icon(
                i < stars ? Icons.star : Icons.star_border,
                size: 12,
                color: i < stars ? _gold : _muted,
              ),
          ] else if (state == StageState.locked) ...[
            const SizedBox(width: 3),
            const Icon(Icons.lock, size: 11, color: _muted),
          ],
        ],
      ),
    );
  }
}

/// Points at the stage to fight next.
class _NextMarker extends StatelessWidget {
  const _NextMarker();

  @override
  Widget build(BuildContext context) => const Center(
    child: CustomPaint(size: Size(20, 14), painter: _ArrowPainter()),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Stepped, like the sprites: each row two pixels narrower on both sides.
    void arrow(double grow, Color color) {
      final p = Paint()
        ..color = color
        ..isAntiAlias = false;
      for (var y = 0; y < 5; y++) {
        final half = 10.0 - y * 2;
        canvas.drawRect(
          Rect.fromLTRB(
            10 - half - grow,
            y * 2 - grow,
            10 + half + grow,
            y * 2 + 2 + grow,
          ),
          p,
        );
      }
    }

    arrow(2, const Color(0xFF15121C));
    arrow(0, _gold);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}

/// The chapter's name, how much of it is done, and the gear and settings
/// buttons.
class _Header extends StatelessWidget {
  const _Header({required this.game});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    final progress = game.store.progress;
    final won = progress.stagesWon(content, currentChapter);
    final stars = progress.starsIn(content, currentChapter);
    BoxDecoration box() => BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: const Color(0x33FFFFFF)),
    );
    const count = TextStyle(
      color: _ink,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      fontFeatures: [ui.FontFeature.tabularFigures()],
    );
    final title = Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 7),
      decoration: box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            chapterMap.name,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 72,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: won / stagesPerChapter,
                    minHeight: 6,
                    color: _gold,
                    backgroundColor: const Color(0x33FFFFFF),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text('$won/$stagesPerChapter màn', style: count),
              const SizedBox(width: 10),
              const Icon(Icons.star, size: 14, color: _gold),
              const SizedBox(width: 2),
              Text('$stars/$starsPerChapter', style: count),
            ],
          ),
        ],
      ),
    );
    final buttons = Container(
      padding: const EdgeInsets.all(2),
      decoration: box(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Trang bị',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.shield_outlined, color: _muted, size: 20),
            onPressed: () async {
              game.audio.play(Sfx.click);
              final next = await showGearPanel(
                context,
                game.gear,
                game.armory,
                inBattle: false,
              );
              if (next != null) game.gear = next;
            },
          ),
          IconButton(
            tooltip: 'Cài đặt',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.settings, color: _muted, size: 20),
            onPressed: () {
              game.audio.play(Sfx.click);
              showSettingsPanel(context, game.audio);
            },
          ),
        ],
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(child: title),
        const SizedBox(width: 8),
        buttons,
      ],
    );
  }
}

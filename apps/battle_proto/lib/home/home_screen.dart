import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/parts.dart';
import '../hud/settings_panel.dart';
import '../map/troop.dart';
import 'formation.dart';
import 'history_office.dart';
import 'martial_hall.dart';
import 'recruiting.dart';
import 'smithy.dart';

const _panel = Color(0xE01B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// The citadel, built by docs/battle/sprite-test/build_home.py. Every place
/// below is measured in this picture's own pixels.
const homeImage = 'home/citadel.png';
const _pictureSize = Size(1376, 768);

/// Where the five heroes stand in the plaza, in line-up order.
const _heroSpots = [
  Offset(610, 372),
  Offset(768, 372),
  Offset(565, 456),
  Offset(689, 456),
  Offset(813, 456),
];

/// The citadel: every building is a place to make the army stronger, and the
/// gate leads to the chapter map.
class HomeScreen extends StatefulWidget {
  const HomeScreen(this.game, {super.key});
  final BattleGame game;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  BattleGame get game => widget.game;

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  void _enter(void Function() go) {
    game.audio.play(Sfx.click);
    go();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game.store,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final view = box.biggest;
        // Fills the screen: a narrow one scrolls sideways, a wide one loses
        // some treetops and river.
        final scale = max(
          view.height / _pictureSize.height,
          view.width / _pictureSize.width,
        );
        final size = _pictureSize * scale;
        final scroll = _scroll ??= ScrollController(
          initialScrollOffset: max(0, (size.width - view.width) / 2),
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
                  child: SizedBox(
                    width: size.width,
                    height: view.height,
                    child: OverflowBox(
                      alignment: const Alignment(0, 0.6),
                      minHeight: size.height,
                      maxHeight: size.height,
                      child: _picture(scale),
                    ),
                  ),
                ),
              ),
              Positioned(top: 8, left: 8, right: 8, child: _Header(game)),
            ],
          ),
        );
      },
    ),
  );

  Widget _picture(double scale) {
    final army = game.store.army;
    final units = {for (final u in army.muster()) u.def.id: u};

    Widget building(
      Rect at,
      String name, {
      required VoidCallback onTap,
      bool ready = false,
    }) => Positioned.fromRect(
      rect: Rect.fromLTRB(
        at.left * scale,
        at.top * scale,
        at.right * scale,
        at.bottom * scale,
      ),
      child: _Building(name: name, ready: ready, onTap: () => _enter(onTap)),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: RawImage(
            image: game.images.fromCache(homeImage),
            fit: BoxFit.fill,
            filterQuality: FilterQuality.none,
          ),
        ),
        building(
          const Rect.fromLTRB(110, 25, 480, 330),
          'Quốc Sử Viện',
          onTap: () => showHistoryOffice(context, game),
        ),
        building(
          const Rect.fromLTRB(500, 10, 880, 268),
          'Chiêu Hiền',
          ready: army.canRecruitAny,
          onTap: () => showRecruiting(context, game),
        ),
        building(
          const Rect.fromLTRB(890, 60, 1290, 345),
          'Giảng Võ Đường',
          ready: army.canTrain,
          onTap: () => showMartialHall(context, game),
        ),
        building(
          const Rect.fromLTRB(130, 332, 450, 552),
          'Lò Rèn',
          ready: army.canForge,
          onTap: () => showSmithy(context, game),
        ),
        for (final (i, h) in army.heroes.take(_heroSpots.length).indexed)
          Positioned(
            left: (_heroSpots[i].dx - 50) * scale,
            top: (_heroSpots[i].dy - 80) * scale,
            width: 100 * scale,
            height: 90 * scale,
            child: _Hero(
              game: game,
              unit: units[h.id]!,
              scale: scale,
              onTap: () =>
                  _enter(() => showMartialHall(context, game, hero: h.id)),
            ),
          ),
        building(
          const Rect.fromLTRB(552, 494, 826, 706),
          'Xuất chinh',
          onTap: game.toMap,
        ),
      ],
    );
  }
}

/// Lets a mouse drag the picture like a finger does.
class _DragWithAnything extends MaterialScrollBehavior {
  const _DragWithAnything();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(BuildContext _, Widget child, ScrollableDetails _) =>
      child;
}

/// A building to tap, with its name at its foot.
class _Building extends StatefulWidget {
  const _Building({
    required this.name,
    required this.ready,
    required this.onTap,
  });
  final String name;

  /// Something inside can be paid for now.
  final bool ready;
  final VoidCallback onTap;

  @override
  State<_Building> createState() => _BuildingState();
}

class _BuildingState extends State<_Building> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label:
        '${widget.name}'
        '${widget.ready ? ', có việc làm được ngay' : ''}',
    excludeSemantics: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: FittedBox(fit: BoxFit.scaleDown, child: _plate()),
        ),
      ),
    ),
  );

  Widget _plate() => Container(
    padding: const EdgeInsets.fromLTRB(10, 3, 10, 4),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(5),
      border: Border.all(
        color: widget.ready || _over ? _gold : const Color(0x44FFFFFF),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.name,
          style: const TextStyle(
            color: _ink,
            fontSize: 13,
            height: 1.25,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (widget.ready) ...[
          const SizedBox(width: 7),
          const Icon(Icons.arrow_circle_up, size: 18, color: _gold),
        ],
      ],
    ),
  );
}

/// One of the player's heroes, standing in the plaza.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.game,
    required this.unit,
    required this.scale,
    required this.onTap,
  });
  final BattleGame game;
  final Unit unit;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: unit.name,
    child: Tooltip(
      message: unit.name,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            painter: TroopPainter(
              Troop.leader(unit),
              images: game.images,
              feetY: 80 * scale,
              scale: scale,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The place's name, what there is to spend, and the settings.
class _Header extends StatelessWidget {
  const _Header(this.game);
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    BoxDecoration box() => BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: const Color(0x33FFFFFF)),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
          decoration: box(),
          child: const Text(
            'Kinh thành',
            style: TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.only(left: 6, right: 2),
          decoration: box(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PurseBar(game.store.army.purse),
              IconButton(
                tooltip: 'Đội hình',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.groups, color: _muted, size: 22),
                onPressed: () {
                  game.audio.play(Sfx.click);
                  showFormation(context, game);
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
        ),
      ],
    );
  }
}

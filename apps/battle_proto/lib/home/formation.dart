import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/parts.dart';
import 'building_panel.dart';
import 'hero_card.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Who fights, where they stand and the binh chủng they start as. Opens with
/// [hero] picked up, ready to be given a place.
Future<void> showFormation(
  BuildContext context,
  BattleGame game, {
  String? hero,
}) => showBuilding(
  context,
  game.store,
  name: 'Đội hình',
  purpose: 'Chọn một tướng rồi chọn chỗ đứng.',
  builder: (_) => _Formation(game, hero),
);

class _Formation extends StatefulWidget {
  const _Formation(this.game, this.first);
  final BattleGame game;
  final String? first;

  @override
  State<_Formation> createState() => _FormationState();
}

class _FormationState extends State<_Formation> {
  late String? _picked = widget.first;

  BattleGame get game => widget.game;
  PlayerArmy get army => game.store.army;

  void _tap(UnitDef hero, Slot? slot) {
    final picked = _picked;
    // The hero in hand takes the place that was tapped. Someone who sits out
    // has no place to give, so tapping them picks them up instead, unless the
    // one in hand fights: then the two change over.
    var done = false;
    if (picked != null && picked != hero.id) {
      if (slot != null) {
        done = game.store.change((a) => a.place(picked, slot));
      } else if (army.fights(picked)) {
        final at = army.lineup.firstWhere((s) => s.def.id == picked).slot;
        done = game.store.change((a) => a.place(hero.id, at));
      }
    }
    game.audio.play(done ? Sfx.shield : Sfx.click);
    setState(() => _picked = done || picked == hero.id ? null : hero.id);
  }

  @override
  Widget build(BuildContext context) {
    final bench = army.heroes.where((h) => !army.fights(h.id)).toList();
    Widget row(String name, FormationRow row) => Expanded(
      flex: 2,
      child: Column(
        children: [
          _Heading(name),
          for (final s in army.lineup.where((s) => s.slot.row == row))
            Expanded(child: _card(s.def, slot: s.slot)),
        ],
      ),
    );
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              row('Hàng sau', FormationRow.back),
              const SizedBox(width: 8),
              row('Hàng trước', FormationRow.front),
              const SizedBox(width: 20),
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    const _Heading('Dự bị'),
                    Expanded(
                      child: bench.isEmpty
                          ? const Center(
                              child: Text(
                                'Chưa có ai. Chiêu mộ thêm ở Chiêu Hiền.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: _muted, fontSize: 13),
                              ),
                            )
                          : GridView(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisExtent: 106,
                                  ),
                              children: [for (final h in bench) _card(h)],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 44, child: _start()),
      ],
    );
  }

  Widget _card(UnitDef hero, {Slot? slot}) => _HeroCard(
    game: game,
    unit: army.unitOf(hero),
    picked: hero.id == _picked,
    onTap: () => _tap(hero, slot),
  );

  /// The binh chủng the picked hero starts battles as.
  Widget _start() {
    final id = _picked;
    if (id == null || !army.fights(id)) return const SizedBox();
    final hero = army.lineup.firstWhere((s) => s.def.id == id).def;
    if (hero.binhChung.length < 2) return const SizedBox();
    final now = army.binhChungOf(id);
    return Row(
      children: [
        Text(
          '${hero.name} vào trận là',
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
        const SizedBox(width: 10),
        for (final b in hero.binhChung)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(b.label),
              selected: b == now,
              onSelected: (_) {
                game.store.change((a) => a.startAs(id, b));
                game.audio.play(Sfx.click);
              },
            ),
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: const TextStyle(color: _muted, fontSize: 12)),
  );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.game,
    required this.unit,
    required this.picked,
    required this.onTap,
  });
  final BattleGame game;
  final Unit unit;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: Semantics(
      button: true,
      selected: picked,
      child: Material(
        color: picked ? const Color(0xFF3A3150) : const Color(0x14FFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: picked ? _gold : const Color(0x22FFFFFF)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
            child: LayoutBuilder(
              builder: (context, box) {
                // A short place has the name beside the hero, not below.
                final beside = box.maxHeight < 85;
                final figure = Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) =>
                        HeroFigure(game, unit, size: box.biggest),
                  ),
                );
                final name = Row(
                  mainAxisAlignment: beside
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    BinhChungTag(unit.binhChung),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        unit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                );
                return beside
                    ? Row(
                        children: [
                          figure,
                          SizedBox(width: 122, child: name),
                        ],
                      )
                    : Column(children: [figure, name]);
              },
            ),
          ),
        ),
      ),
    ),
  );
}

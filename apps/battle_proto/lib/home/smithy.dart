import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../content.dart';
import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/describe.dart';
import '../hud/parts.dart';
import 'building_panel.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Lò Rèn: levels gear with iron, and changes what each hero wears.
Future<void> showSmithy(BuildContext context, BattleGame game) => showBuilding(
  context,
  game.store,
  name: 'Lò Rèn',
  purpose: 'Rèn trang bị bằng sắt. Đổi món thì cấp vẫn giữ nguyên.',
  resources: const [Resource.iron],
  builder: (_) => _Smithy(game),
);

class _Smithy extends StatelessWidget {
  const _Smithy(this.game);
  final BattleGame game;

  PlayerArmy get army => game.store.army;

  void _forge(bool Function(PlayerArmy) work) {
    if (game.store.change(work)) game.audio.play(Sfx.clash);
  }

  @override
  Widget build(BuildContext context) {
    final team = army.teamGearUpgrade;
    return Column(
      children: [
        Expanded(
          child: HeroPages(
            heroes: army.heroes,
            note: (h) {
              final level = describeLoadoutLevel(army.gearOf(h.id));
              return army.fights(h.id) ? level : 'Dự bị · $level';
            },
            page: _page,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Nâng cả đội: đưa mọi món thấp nhất lên thêm một cấp.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            if (team == null)
              const Text(
                'Cả đội đã đạt cấp cao nhất',
                style: TextStyle(color: _gold, fontSize: 13),
              )
            else
              PayButton(
                label: 'Nâng cả đội lên cấp ${team.level}',
                resource: Resource.iron,
                cost: team.cost,
                purse: army.purse,
                onPay: () => _forge((a) => a.upgradeTeamGear()),
              ),
          ],
        ),
      ],
    );
  }

  Widget _page(UnitDef hero) {
    final worn = army.unitOf(hero);
    final bare = Unit(
      hero,
      side: Side.player,
      slot: worn.slot,
      stage: worn.stage,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            children: [
              for (final slot in GearSlot.values)
                if (army.gearOf(hero.id)[slot] case final g?)
                  _SlotRow(
                    gear: g,
                    army: army,
                    cost: army.gearUpgrade(hero.id, slot),
                    onWear: (piece) {
                      if (game.store.change((a) => a.wear(hero.id, piece))) {
                        game.audio.play(Sfx.click);
                      }
                    },
                    onForge: () => _forge((a) => a.upgradeGear(hero.id, slot)),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        StatLine(bare: bare, worn: worn),
      ],
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.gear,
    required this.army,
    required this.cost,
    required this.onWear,
    required this.onForge,
  });
  final Gear gear;
  final PlayerArmy army;

  /// The price of the next level; null at the top.
  final Purse? cost;
  final ValueChanged<GearDef> onWear;
  final VoidCallback onForge;

  /// A choice of piece. Boss pieces stay locked until they drop.
  Widget _chip(GearDef c) {
    final owned = army.armory.owns(c);
    final on = gear.def == c;
    final src = content.dropSource(c);
    final chip = ChoiceChip(
      avatar: owned ? null : const Icon(Icons.lock, size: 14, color: _muted),
      label: Text(c.name),
      selected: on,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        color: on ? const Color(0xFF111111) : (owned ? _ink : _muted),
        fontSize: 12,
      ),
      selectedColor: _gold,
      backgroundColor: const Color(0x22FFFFFF),
      disabledColor: const Color(0x11FFFFFF),
      showCheckmark: false,
      onSelected: owned ? (_) => onWear(c) : null,
    );
    if (src == null) return chip;
    return Tooltip(
      triggerMode: owned ? null : TooltipTriggerMode.tap,
      message:
          'Rơi từ ${c.droppedBy} (${src.stage.name}), '
          '${(src.chance * 100).round()}% mỗi trận thắng',
      child: chip,
    );
  }

  @override
  Widget build(BuildContext context) {
    final choices = content.gearFor(gear.def.slot);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 5, 8, 5),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gear.def.slot.label,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                Text(
                  'Cấp ${gear.level}',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (choices.length > 1)
                  Wrap(
                    spacing: 4,
                    children: [for (final c in choices) _chip(c)],
                  )
                else
                  Text(
                    gear.def.name,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                Text(
                  describeGear(gear.stats),
                  style: const TextStyle(color: _gold, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (cost case final price?)
            PayButton(
              label: 'Rèn',
              resource: Resource.iron,
              cost: price,
              purse: army.purse,
              onPay: onForge,
            )
          else
            const Text(
              'Cấp cao nhất',
              style: TextStyle(color: _gold, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

/// "Cấp 10" when every piece shares a level, else the range.
String describeLoadoutLevel(Loadout l) {
  final levels = l.pieces.map((g) => g.level).toList()..sort();
  if (levels.isEmpty) return 'Không trang bị';
  final range = levels.first == levels.last
      ? 'Cấp ${levels.first}'
      : 'Cấp ${levels.first}–${levels.last}';
  return [range, ?l.mount?.def.name].join(' · ');
}

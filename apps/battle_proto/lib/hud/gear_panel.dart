import 'package:battle_engine/battle_engine.dart';

import '../content.dart';

import 'package:flutter/material.dart';

const _panel = Color(0xF21B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// One line describing what a piece adds, e.g. "+170 máu · +34 kháng".
String describeGear(GearStats g) {
  String n(double v) => v.round() > 0 ? '+${v.round()}' : '${v.round()}';
  String pct(double v) => '+${(v * 100).toStringAsFixed(1)}%';
  return [
    if (g.hp.round() != 0) '${n(g.hp)} máu',
    if (g.attack.round() != 0) '${n(g.attack)} công',
    if (g.spirit.round() != 0) '${n(g.spirit)} tinh thần',
    if (g.armour.round() != 0) '${n(g.armour)} giáp',
    if (g.resist.round() != 0) '${n(g.resist)} kháng',
    if (g.speed.round() != 0) '${n(g.speed)} tốc',
    if (g.crit > 0) '${pct(g.crit)} chí mạng',
    if (g.energyGain > 0) '${pct(g.energyGain)} nộ',
  ].join(' · ');
}

/// Short label for a worn piece, for the unit card.
String gearTag(Gear g) => switch (g.def.slot) {
  GearSlot.mount => '${g.def.name.split(' ').first} ${g.level}',
  GearSlot.book => 'Sách ${g.level}',
  GearSlot.weapon => '${g.def.name.split(' ').first} ${g.level}',
  _ => '${g.def.slot.label} ${g.level}',
};

/// Edits every hero's gear. Returns the new gear, or null when cancelled.
/// [inBattle] when putting it on starts the running battle again.
Future<Map<String, Loadout>?> showGearPanel(
  BuildContext context,
  Map<String, Loadout> gear,
  Armory armory, {
  required bool inBattle,
}) {
  return showDialog<Map<String, Loadout>>(
    context: context,
    barrierColor: const Color(0xAA000000),
    builder: (_) => _GearPanel(Map.of(gear), armory, inBattle: inBattle),
  );
}

class _GearPanel extends StatefulWidget {
  const _GearPanel(this.gear, this.armory, {required this.inBattle});
  final bool inBattle;
  final Map<String, Loadout> gear;
  final Armory armory;

  @override
  State<_GearPanel> createState() => _GearPanelState();
}

class _GearPanelState extends State<_GearPanel> {
  late final Map<String, Loadout> gear = widget.gear;
  int hero = 0;

  List<UnitDef> get heroes => [for (final s in content.starterLineup) s.def];
  UnitDef get def => heroes[hero];
  Loadout get loadout => gear[def.id] ?? Loadout.none;

  void _set(Loadout l) => setState(() => gear[def.id] = l);

  void _setAll(int level) => setState(() {
    for (final h in heroes) {
      gear[h.id] = (gear[h.id] ?? Loadout.none).atLevel(level);
    }
  });

  @override
  Widget build(BuildContext context) {
    final bare = Unit(
      def,
      side: Side.player,
      slot: content.starterLineup[hero].slot,
    );
    final worn = Unit(
      def,
      side: Side.player,
      slot: content.starterLineup[hero].slot,
      gear: loadout,
    );
    return Dialog(
      backgroundColor: _panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0x55FFFFFF)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Trang bị',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${widget.inBattle ? 'Màn này' : 'Các màn đầu'} cân cho trang bị '
                      'cấp ${content.starterGearLevel}. '
                      'Mỗi món lên được tới cấp $maxGearLevel.',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                  const Text(
                    'Cả đội:',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                  for (final l in const [1, 10, 30, 60, 100])
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: OutlinedButton(
                        onPressed: () => _setAll(l),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _ink,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                        ),
                        child: Text('Cấp $l'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 170,
                      child: ListView(
                        children: [
                          for (var i = 0; i < heroes.length; i++)
                            _HeroTab(
                              name: heroes[i].name,
                              note: describeLoadoutLevel(gear[heroes[i].id]),
                              selected: i == hero,
                              onTap: () => setState(() => hero = i),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView(
                              children: [
                                for (final slot in GearSlot.values)
                                  _SlotRow(
                                    slot: slot,
                                    gear: loadout[slot],
                                    armory: widget.armory,
                                    onChanged: (g) =>
                                        _set(loadout.put(slot, g)),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          _StatLine(bare: bare, worn: worn),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Huỷ', style: TextStyle(color: _muted)),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, gear),
                    child: Text(
                      widget.inBattle ? 'Áp dụng và đánh lại' : 'Áp dụng',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Cấp 10" when every piece shares a level, else the range.
String describeLoadoutLevel(Loadout? l) {
  final levels = l?.pieces.map((g) => g.level).toSet() ?? const <int>{};
  if (levels.isEmpty) return 'Không trang bị';
  final mount = l!.mount?.def.name;
  final lv = levels.length == 1
      ? 'Cấp ${levels.first}'
      : 'Cấp ${levels.reduce((a, b) => a < b ? a : b)}–'
            '${levels.reduce((a, b) => a > b ? a : b)}';
  return mount == null ? lv : '$lv · $mount';
}

class _HeroTab extends StatelessWidget {
  const _HeroTab({
    required this.name,
    required this.note,
    required this.selected,
    required this.onTap,
  });
  final String name;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? const Color(0xFF3A3150) : const Color(0x14FFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: selected ? _gold : const Color(0x22FFFFFF)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(note, style: const TextStyle(color: _muted, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.slot,
    required this.gear,
    required this.armory,
    required this.onChanged,
  });
  final GearSlot slot;
  final Gear? gear;
  final Armory armory;
  final ValueChanged<Gear?> onChanged;

  /// A choice of piece. Boss pieces stay locked until they drop.
  Widget _chip(GearDef c, Gear? g) {
    final owned = armory.owns(c);
    final on = g?.def == c;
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
      onSelected: owned
          ? (_) => onChanged(Gear(c, level: g?.level ?? 1))
          : null,
    );
    if (src == null) return chip;
    final where =
        'Rơi từ ${c.droppedBy} (${src.stage.name}), '
        '${(src.chance * 100).round()}% mỗi trận thắng';
    return Tooltip(
      message: owned
          ? '$where · đã có ${armory.copies(c)}'
          : '$where · chưa có',
      child: chip,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = gear;
    final choices = content.gearFor(slot);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              slot.label,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (choices.length > 1)
                  Wrap(
                    spacing: 4,
                    children: [for (final c in choices) _chip(c, g)],
                  )
                else
                  Text(
                    choices.first.name,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                Text(
                  g == null ? choices.first.note : describeGear(g.stats),
                  style: const TextStyle(color: _gold, fontSize: 11),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Slider(
              value: (g?.level ?? 1).toDouble(),
              min: 1,
              max: maxGearLevel.toDouble(),
              divisions: maxGearLevel - 1,
              activeColor: _gold,
              onChanged: (v) =>
                  onChanged((g ?? Gear(choices.first)).withLevel(v.round())),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              'Cấp ${g?.level ?? 1}',
              textAlign: TextAlign.right,
              style: const TextStyle(color: _ink, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({required this.bare, required this.worn});
  final Unit bare;
  final Unit worn;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, num a, num b, {String unit = ''}) {
      final diff = b - a;
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label ',
                style: const TextStyle(color: _muted),
              ),
              TextSpan(
                text: '$b$unit',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (diff != 0)
                TextSpan(
                  text: ' (${diff > 0 ? '+' : ''}$diff)',
                  style: TextStyle(
                    color: diff > 0
                        ? const Color(0xFF81C784)
                        : const Color(0xFFE57373),
                  ),
                ),
            ],
          ),
          style: const TextStyle(fontSize: 12),
        ),
      );
    }

    final a = bare.stats, b = worn.stats;
    return Wrap(
      runSpacing: 4,
      children: [
        stat('Máu', a.hp, b.hp),
        stat('Công', a.attack, b.attack),
        stat('Tinh thần', a.spirit, b.spirit),
        stat('Giáp', a.armour, b.armour),
        stat('Kháng', a.resist, b.resist),
        stat('Tốc', a.speed, b.speed),
        stat(
          'Chí mạng',
          (a.crit * 100).round(),
          (b.crit * 100).round(),
          unit: '%',
        ),
        stat('Tích nộ', 100, (worn.energyGain * 100).round(), unit: '%'),
      ],
    );
  }
}

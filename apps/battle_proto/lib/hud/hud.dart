import 'dart:math' as math;

import 'package:battle_engine/battle_engine.dart';

import 'package:flutter/material.dart';

import '../game/audio.dart';
import '../game/battle_game.dart';
import '../game/look.dart';
import 'describe.dart';
import 'gear_panel.dart';
import 'parts.dart';
import 'settings_panel.dart';

const _panel = Color(0xE01B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// The Flutter layer over the battlefield: turn bar, unit card, battle log.
/// Battles play themselves; the player watches, and hovers over (or taps) a
/// unit to see its card.
class Hud extends StatelessWidget {
  const Hud(this.game, {super.key});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: game.hud,
      builder: (context, _) {
        final hud = game.hud;
        final banner = hud.banner == null
            ? null
            : _Banner(
                title: hud.banner!,
                note: hud.bannerNote,
                side: hud.bannerSide ?? Side.player,
              );
        final log = hud.showLog
            ? _Log(lines: hud.log, onClose: game.toggleLog)
            : null;
        final logWidth = math.min(340.0, MediaQuery.sizeOf(context).width - 16);
        return Stack(
          children: [
            if (hud.paused && hud.phase != Phase.over)
              const Positioned.fill(
                // Lets the pointer through, so units can still be inspected.
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Color(0x66000000),
                    child: Center(
                      child: Text(
                        'Tạm dừng',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(top: 8, left: 8, right: 8, child: _TopBar(game: game)),
            if (banner != null)
              Positioned(top: 64, left: 0, right: 0, child: banner),
            if (hud.inspected != null)
              Positioned(
                left: 8,
                bottom: 8,
                child: IgnorePointer(child: _UnitCard(unit: hud.inspected!)),
              ),
            if (log != null)
              Positioned(
                top: 64,
                right: 8,
                bottom: 8,
                width: logWidth,
                child: log,
              ),
            if (hud.phase == Phase.over)
              Positioned.fill(child: _Result(game: game)),
          ],
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    final order = game.battle.previewOrder(8);
    final stage = _Box(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            game.stage.name,
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _CounterLegend(),
              const SizedBox(width: 8),
              _RoundTag(game.battle.round),
            ],
          ),
          if (game.battle.tide != null) ...[
            const SizedBox(height: 5),
            _TideMeter(game.battle.tide!),
          ],
        ],
      ),
    );
    final turns = _Box(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < order.length; i++)
            Expanded(
              child: _TurnChip(unit: order[i], now: i == 0),
            ),
        ],
      ),
    );
    final buttons = _Box(
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Bản đồ',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.map_outlined, color: _muted, size: 20),
            onPressed: () {
              game.audio.play(Sfx.click);
              game.toMap();
            },
          ),
          IconButton(
            tooltip: game.hud.paused ? 'Tiếp tục' : 'Tạm dừng',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              game.hud.paused ? Icons.play_arrow : Icons.pause,
              color: game.hud.paused ? _gold : _muted,
              size: 20,
            ),
            onPressed: game.battle.isOver
                ? null
                : () {
                    game.audio.play(Sfx.click);
                    game.setPaused(!game.hud.paused);
                  },
          ),
          _Toggle(
            label: '×2',
            on: game.hud.fast,
            onTap: () {
              game.audio.play(Sfx.click);
              game.setFast(!game.hud.fast);
            },
          ),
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
                inBattle: true,
              );
              if (next != null) await game.setGear(next);
            },
          ),
          IconButton(
            tooltip: 'Đánh lại',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh, color: _muted, size: 20),
            onPressed: game.restart,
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
          IconButton(
            tooltip: 'Nhật ký',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.receipt_long,
              color: game.hud.showLog ? _gold : _muted,
              size: 20,
            ),
            onPressed: game.toggleLog,
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        stage,
        const SizedBox(width: 8),
        Expanded(child: turns),
        const SizedBox(width: 8),
        buttons,
      ],
    );
  }
}

/// "Lượt 3/20", red in the last three rounds.
class _RoundTag extends StatelessWidget {
  const _RoundTag(this.round);
  final int round;

  @override
  Widget build(BuildContext context) {
    final late = Battle.maxRounds - round < 3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: late ? const Color(0xFFD84315) : const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        'Lượt $round/${Battle.maxRounds}',
        style: const TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Where the tide stands: one bar per level, and how long until the stakes.
class _TideMeter extends StatelessWidget {
  const _TideMeter(this.tide);
  final Tide tide;

  static const _water = Color(0xFF7FD6F2);

  static String _pct(double v) => '${((v - 1).abs() * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final (label, color) = tide.turning
        ? ('Triều rút: cọc đâm thuyền!', _gold)
        : tide.high
        ? ('Triều cao · địch mạnh', _water)
        : tide.low
        ? ('Triều thấp · địch chậm', _gold)
        : ('Triều lên · cọc sau ${tide.roundsToStakes} lượt', _water);
    return Tooltip(
      message:
          'Triều lên 3 lượt rồi rút 3 lượt.\n'
          'Triều cao: địch gây thêm ${_pct(Tide.highTideDamage)} sát thương.\n'
          'Bắt đầu rút: cọc lấy ${(Tide.stakesShare * 100).round()}% '
          'máu tối đa của mọi quân địch.\n'
          'Triều thấp: địch chậm đi ${_pct(Tide.lowTideSpeed)}.',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tide.falling ? Icons.south : Icons.north,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 3),
          for (var i = 1; i <= Tide.maxLevel; i++)
            Container(
              width: 12,
              height: 7,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: i <= tide.level ? _water : const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CounterLegend extends StatelessWidget {
  const _CounterLegend();

  @override
  Widget build(BuildContext context) {
    Widget tag(BinhChung b) => BinhChungTag(b);
    const arrow = Text(' › ', style: TextStyle(color: _muted, fontSize: 11));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        tag(BinhChung.kyBinh),
        arrow,
        tag(BinhChung.boBinh),
        arrow,
        tag(BinhChung.thuongBinh),
        arrow,
        tag(BinhChung.kyBinh),
        const SizedBox(width: 6),
        tag(BinhChung.thuatSi),
        const Text(' ±20%', style: TextStyle(color: _muted, fontSize: 11)),
      ],
    );
  }
}

class _TurnChip extends StatelessWidget {
  const _TurnChip({required this.unit, required this.now});
  final Unit unit;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final color = sideColor(unit.side);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: now ? color.withValues(alpha: 0.35) : const Color(0x22FFFFFF),
        border: Border.all(color: color, width: now ? 2 : 1),
        borderRadius: BorderRadius.circular(4),
      ),
      // Narrow bars show only the binh chủng letter.
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 44
            ? Center(child: FittedBox(child: BinhChungTag(unit.binhChung)))
            : Row(
                children: [
                  BinhChungTag(unit.binhChung),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      shortName(unit),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 11,
                        fontWeight: now ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({required this.unit});
  final Unit unit;

  @override
  Widget build(BuildContext context) {
    final u = unit;
    final buffs = u.statuses.where((s) => s.kind.isBuff).toList();
    final debuffs = u.statuses.where((s) => !s.kind.isBuff).toList();
    return SizedBox(
      width: 250,
      child: _Box(
        border: sideColor(u.side),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    u.name,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (u.side == Side.player && u.def.isHero) ...[
                  _TierTag(u.def.tier),
                  const SizedBox(width: 6),
                ],
                BinhChungTag(u.binhChung, label: true),
              ],
            ),
            Text(
              '${u.def.heroClass.label}'
              '${u.def.isHero ? ' · ${u.stage.label}' : ' · lính'}',
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
            const SizedBox(height: 6),
            _Bar(
              label: 'Máu',
              value: u.hp,
              max: u.maxHp,
              color: const Color(0xFF6BD46B),
            ),
            if (u.def.ultimate != null) ...[
              const SizedBox(height: 3),
              _Bar(
                label: 'Nộ',
                value: u.energy,
                max: Unit.maxEnergy,
                color: _gold,
              ),
            ],
            if (u.gear.pieces.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                u.gear.pieces.map(gearTag).join(' · '),
                style: const TextStyle(color: _gold, fontSize: 11),
              ),
            ],
            const SizedBox(height: 6),
            _Effects(title: 'Có lợi', list: buffs, good: true),
            const SizedBox(height: 3),
            _Effects(title: 'Bất lợi', list: debuffs, good: false),
            const SizedBox(height: 3),
            for (final (kind, s) in [
              ('Kỹ năng', u.def.skill),
              ('Tuyệt kỹ', u.def.ultimate),
            ])
              if (s != null)
                Tooltip(
                  message: describeSkill(s),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$kind ',
                            style: const TextStyle(color: _muted),
                          ),
                          TextSpan(
                            text: s.name,
                            style: const TextStyle(color: _ink),
                          ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
            if (u.def.passiveText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Nội tại: ${u.def.passiveText}',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });
  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 30,
          child: Text(
            label,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : value / max,
              minHeight: 6,
              color: color,
              backgroundColor: const Color(0x33FFFFFF),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 62,
          child: Text(
            '$value/$max',
            textAlign: TextAlign.right,
            style: const TextStyle(color: _ink, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

/// One row of status chips: buffs in green, debuffs in red.
class _Effects extends StatelessWidget {
  const _Effects({required this.title, required this.list, required this.good});
  final String title;
  final List<Status> list;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final color = good ? const Color(0xFF66BB6A) : const Color(0xFFEF5350);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 52,
          child: Text(
            title,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Text('—', style: TextStyle(color: _muted, fontSize: 11))
              : Wrap(
                  spacing: 4,
                  runSpacing: 3,
                  children: [
                    for (final s in list)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.18),
                          border: Border.all(color: color),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          '${s.kind.label} (${s.turns} lượt) · ${statusNote(s)}',
                          style: const TextStyle(color: _ink, fontSize: 10),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The full battle log, newest at the bottom.
class _Log extends StatefulWidget {
  const _Log({required this.lines, required this.onClose});
  final List<String> lines;
  final VoidCallback onClose;

  @override
  State<_Log> createState() => _LogState();
}

class _LogState extends State<_Log> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
    final lines = widget.lines;
    return _Box(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nhật ký trận',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Đóng',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, color: _muted, size: 18),
                onPressed: widget.onClose,
              ),
            ],
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemCount: lines.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: 2, right: 6),
                child: Text(
                  lines[i],
                  style: TextStyle(
                    color: i == lines.length - 1 ? _ink : _muted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.title, required this.note, required this.side});
  final String title;
  final String? note;
  final Side side;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xD0120F18),
          border: Border(
            top: BorderSide(color: sideColor(side), width: 2),
            bottom: BorderSide(color: sideColor(side), width: 2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (note != null && note!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  note!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.game});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    final won = game.battle.winner == Side.player;
    final timedOut = game.battle.endReason == EndReason.outOfRounds;
    final fallen = game.battle.units.where(
      (u) => u.side == Side.player && !u.alive,
    );
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: _Box(
            border: won ? _gold : const Color(0xFF8C8C8C),
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Scrolls on short screens, with the buttons always in reach.
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Text(
                          won ? 'Chiến thắng' : 'Thất bại',
                          style: TextStyle(
                            color: won ? _gold : _ink,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          timedOut
                              ? 'Hết ${Battle.maxRounds} lượt mà chưa phá được địch'
                              : 'Lượt ${game.battle.round}/${Battle.maxRounds}'
                                    '${fallen.isEmpty ? ' · không ai ngã' : ' · ${fallen.length} tướng ngã'}',
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                        if (won) ...[
                          const SizedBox(height: 10),
                          StarGoals(
                            held: game.store.progress.stars(game.stage),
                            added: game.newStars,
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              if (game.stage.history case final h?) _History(h),
                              if (game.stage.drops.isNotEmpty)
                                _Loot(game: game),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    // The likelier next step stands out.
                    if (won) ...[
                      FilledButton(
                        onPressed: game.toMap,
                        child: const Text('Về bản đồ'),
                      ),
                      OutlinedButton(
                        onPressed: game.restart,
                        child: Text(
                          game.stage.drops.isEmpty
                              ? 'Đánh lại'
                              : 'Đánh lại để săn đồ',
                        ),
                      ),
                    ] else ...[
                      FilledButton(
                        onPressed: game.restart,
                        child: const Text('Đánh lại'),
                      ),
                      OutlinedButton(
                        onPressed: game.toMap,
                        child: const Text('Về bản đồ'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What really happened at this battle.
class _History extends StatelessWidget {
  const _History(this.card);
  final HistoryCard card;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFE3C8),
        borderRadius: BorderRadius.circular(6),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFF2B2118), fontSize: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chuyện thật trong sử',
              style: TextStyle(
                color: Color(0xFF9A2B22),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              card.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              card.result,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(card.text, style: const TextStyle(height: 1.45)),
            const SizedBox(height: 8),
            Text(
              'Nguồn: ${card.source}',
              style: const TextStyle(
                color: Color(0xFF6B5A45),
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the boss dropped this time, and what it can drop.
class _Loot extends StatelessWidget {
  const _Loot({required this.game});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    final drop = game.lastDrop;
    return Container(
      width: 340,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Text(
            drop == null
                ? 'Lần này ${game.stage.drops.first.gear.droppedBy} '
                      'không rơi gì'
                : game.lastDropNew
                ? 'Chiến lợi phẩm mới: ${drop.name}'
                : 'Chiến lợi phẩm: ${drop.name} '
                      '(bản thứ ${game.armory.copies(drop)})',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: drop == null ? _muted : _gold,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (drop != null)
            Text(
              describeGear(drop.at(1)),
              style: const TextStyle(color: _ink, fontSize: 11),
            ),
          const SizedBox(height: 8),
          DropList(stage: game.stage, armory: game.armory),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: on ? _gold : const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                color: on ? const Color(0xFF111111) : _ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, required this.padding, this.border});
  final Widget child;
  final EdgeInsets padding;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border ?? const Color(0x33FFFFFF)),
      ),
      child: child,
    );
  }
}

/// A hero's rarity, D to SS. Gold for S and SS.
class _TierTag extends StatelessWidget {
  const _TierTag(this.tier);
  final Tier tier;

  @override
  Widget build(BuildContext context) {
    final color = switch (tier) {
      Tier.ss => const Color(0xFFFF7A59),
      Tier.s => _gold,
      Tier.a => const Color(0xFFB98CFF),
      Tier.b => const Color(0xFF6FB7FF),
      Tier.c => const Color(0xFF7FD48A),
      Tier.d => _muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        tier.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

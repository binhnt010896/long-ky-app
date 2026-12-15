import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../game/battle_game.dart';
import '../game/look.dart';
import 'describe.dart';

const _panel = Color(0xE01B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// The Flutter layer over the battlefield: turn bar, unit card, actions.
class Hud extends StatelessWidget {
  const Hud(this.game, {super.key});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: game.hud,
      builder: (context, _) {
        final hud = game.hud;
        final battle = game.battle;
        final playerTurn =
            !battle.isOver &&
            battle.current.side == Side.player &&
            !hud.auto &&
            (hud.phase == Phase.awaitingInput ||
                hud.phase == Phase.choosingTarget);
        return Stack(
          children: [
            Positioned(top: 8, left: 8, right: 8, child: _TopBar(game: game)),
            if (hud.banner != null)
              Positioned(
                top: 64,
                left: 0,
                right: 0,
                child: _Banner(
                  title: hud.banner!,
                  note: hud.bannerNote,
                  side: hud.bannerSide ?? Side.player,
                ),
              ),
            if (hud.phase == Phase.choosingTarget)
              const Positioned(
                bottom: 112,
                left: 0,
                right: 0,
                child: Center(child: _Pill('Chọn mục tiêu')),
              ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _UnitCard(
                    game: game,
                    unit:
                        hud.inspected ??
                        hud.acting ??
                        (battle.isOver ? null : battle.current),
                    canSwitch:
                        playerTurn &&
                        hud.inspected == null &&
                        battle.current.canSwitch,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: playerTurn
                        ? _Actions(game: game)
                        : _Log(lines: hud.log),
                  ),
                ],
              ),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Box(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                stageBachDang.name,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              const _CounterLegend(),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Box(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (var i = 0; i < order.length; i++)
                  Expanded(
                    child: _TurnChip(unit: order[i], now: i == 0),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _Box(
          padding: const EdgeInsets.all(2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Toggle(
                label: 'Tự động',
                on: game.hud.auto,
                onTap: () => game.setAuto(!game.hud.auto),
              ),
              _Toggle(
                label: '×2',
                on: game.hud.fast,
                onTap: () => game.setFast(!game.hud.fast),
              ),
              IconButton(
                tooltip: 'Đánh lại',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.refresh, color: _muted, size: 20),
                onPressed: game.restart,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CounterLegend extends StatelessWidget {
  const _CounterLegend();

  @override
  Widget build(BuildContext context) {
    Widget tag(BinhChung b) => _BinhChungTag(b);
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

class _BinhChungTag extends StatelessWidget {
  const _BinhChungTag(this.b, {this.label = false});
  final BinhChung b;
  final bool label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: binhChungColor(b),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label ? b.label : binhChungLetter(b),
        style: const TextStyle(
          color: Color(0xFF111111),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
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
      child: Row(
        children: [
          _BinhChungTag(unit.binhChung),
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
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({
    required this.game,
    required this.unit,
    required this.canSwitch,
  });
  final BattleGame game;
  final Unit? unit;
  final bool canSwitch;

  @override
  Widget build(BuildContext context) {
    final u = unit;
    if (u == null) return const SizedBox(width: 250);
    final statuses = u.statuses.map((s) => '${s.kind.label} (${s.turns})');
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
                _BinhChungTag(u.binhChung, label: true),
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
            if (statuses.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                statuses.join(' · '),
                style: const TextStyle(color: _ink, fontSize: 11),
              ),
            ],
            if (u.def.passiveText.isNotEmpty && !canSwitch) ...[
              const SizedBox(height: 4),
              Text(
                'Nội tại: ${u.def.passiveText}',
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
            if (canSwitch) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: game.onSwitch,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _ink,
                    side: BorderSide(color: binhChungColor(u.otherBinhChung)),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text('Đổi sang ${u.otherBinhChung.label} (miễn phí)'),
                ),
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

class _Actions extends StatelessWidget {
  const _Actions({required this.game});
  final BattleGame game;

  @override
  Widget build(BuildContext context) {
    final u = game.battle.current;
    final usable = game.battle.usableSkills(u);
    bool ok(SkillDef? s) => s != null && usable.any((x) => x.id == s.id);
    final skill = u.def.skill;
    final ult = u.def.ultimate;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _ActionButton(
          game: game,
          skill: u.def.basic,
          kind: 'Đánh thường',
          enabled: true,
          footer: '+25 nộ',
        ),
        if (skill != null)
          _ActionButton(
            game: game,
            skill: skill,
            kind: 'Kỹ năng',
            enabled: ok(skill),
            footer: u.skillCooldown > 0
                ? 'Hồi chiêu ${u.skillCooldown} lượt'
                : 'Hồi chiêu ${skill.cooldown} · +15 nộ',
          ),
        if (ult != null)
          _ActionButton(
            game: game,
            skill: ult,
            kind: 'Tuyệt kỹ',
            enabled: ok(ult),
            footer: 'Nộ ${u.energy}/100',
            accent: _gold,
          ),
        _ActionButton(
          game: game,
          skill: guardSkill,
          kind: 'Phòng thủ',
          enabled: true,
          footer: '',
          narrow: true,
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.game,
    required this.skill,
    required this.kind,
    required this.enabled,
    required this.footer,
    this.accent,
    this.narrow = false,
  });
  final BattleGame game;
  final SkillDef skill;
  final String kind;
  final bool enabled;
  final String footer;
  final Color? accent;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final selected = game.hud.selected?.id == skill.id;
    final edge = selected ? Colors.white : (accent ?? const Color(0x55FFFFFF));
    final button = Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: selected ? const Color(0xFF3A3150) : _panel,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: edge, width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: enabled ? () => game.onSkill(skill) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  kind.toUpperCase(),
                  style: TextStyle(
                    color: accent ?? _muted,
                    fontSize: 9,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  skill.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  describeSkill(skill),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _ink, fontSize: 11),
                ),
                if (footer.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    footer,
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final tip = skill.note.isEmpty
        ? button
        : Tooltip(message: skill.note, child: button);
    return narrow
        ? Padding(
            padding: const EdgeInsets.only(left: 6),
            child: SizedBox(width: 120, child: tip),
          )
        : Expanded(
            child: Padding(padding: const EdgeInsets.only(left: 6), child: tip),
          );
  }
}

class _Log extends StatelessWidget {
  const _Log({required this.lines});
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final last = lines.length > 4 ? lines.sublist(lines.length - 4) : lines;
    return _Box(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < last.length; i++)
            Text(
              last[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: i == last.length - 1 ? _ink : _muted,
                fontSize: 12,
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
    final fallen = game.battle.units.where(
      (u) => u.side == Side.player && !u.alive,
    );
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: _Box(
          border: won ? _gold : const Color(0xFF8C8C8C),
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                '${game.battle.actionCount} lượt hành động'
                '${fallen.isEmpty ? ' · không ai ngã' : ' · ${fallen.length} tướng ngã'}',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
              if (won) ...[
                const SizedBox(height: 10),
                const Text(
                  'Bạch Đằng, 1288: Ô Mã Nhi bị bắt sống.\n'
                  'Đọc thêm về trận này trong Long Ky.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _ink, fontSize: 13),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: game.restart,
                child: const Text('Đánh lại'),
              ),
            ],
          ),
        ),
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

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: _gold,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF111111),
          fontWeight: FontWeight.w800,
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

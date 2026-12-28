import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/describe.dart';
import '../hud/parts.dart';
import '../map/troop.dart';
import 'building_panel.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Giảng Võ Đường (founded in 1253, Toàn thư, Bản kỷ, quyển 5): trains skills
/// with Binh thư and raises heroes to the next stage with Hào khí. Opens on
/// [hero]'s page, or the first one's.
Future<void> showMartialHall(
  BuildContext context,
  BattleGame game, {
  String? hero,
}) => showBuilding(
  context,
  game.store,
  name: 'Giảng Võ Đường',
  purpose: 'Luyện kỹ năng bằng Binh thư, thăng bậc bằng Hào khí.',
  resources: const [Resource.binhThu, Resource.haoKhi],
  builder: (_) => _MartialHall(game, hero),
);

class _MartialHall extends StatelessWidget {
  const _MartialHall(this.game, this.first);
  final BattleGame game;

  /// Whose page to open on.
  final String? first;

  PlayerArmy get army => game.store.army;

  @override
  Widget build(BuildContext context) => HeroPages(
    heroes: army.heroes,
    first: first,
    note: (h) {
      final g = army.growthOf(h.id);
      return '${g.stage.label} · kỹ năng ${g.skillLevel}';
    },
    page: _page,
  );

  Widget _page(UnitDef hero) {
    final g = army.growthOf(hero.id);
    final unit = army.muster().firstWhere((u) => u.def.id == hero.id);
    final skill = army.skillUpgrade(hero.id);
    final next = army.promotion(hero.id);
    const effects = 'Sát thương, hồi máu, khiên, nộ';
    String percent(double x) => '${(x * 100).round()}%';
    String bonus(int level) => '+${percent(skillLevelMultiplier(level) - 1)}';

    return ListView(
      children: [
        Row(
          children: [
            SizedBox(
              width: 150,
              height: 96,
              child: CustomPaint(
                painter: TroopPainter(
                  Troop.of(unit),
                  images: game.images,
                  feetY: 80,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          hero.name,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TierTag(hero.tier),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      for (final b in hero.binhChung) ...[
                        BinhChungTag(b, label: true),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        hero.heroClass.label,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _Stages(g.stage),
                ],
              ),
            ),
          ],
        ),
        _Work(
          title: 'Kỹ năng cấp ${g.skillLevel}/${g.stage.skillCap}',
          text: skill == null
              ? next == null
                    ? '$effects ${bonus(g.skillLevel)}. Đã luyện hết mức.'
                    : 'Đã hết mức của bậc ${g.stage.label}. '
                          'Thăng bậc để luyện tiếp.'
              : g.skillLevel == 1
              ? '$effects ${bonus(2)} ở cấp sau.'
              : '$effects ${bonus(g.skillLevel)}, '
                    'cấp sau ${bonus(g.skillLevel + 1)}.',
          button: skill == null
              ? null
              : PayButton(
                  label: 'Luyện',
                  resource: Resource.binhThu,
                  cost: skill,
                  purse: army.purse,
                  onPay: () {
                    if (game.store.change((a) => a.upgradeSkills(hero.id))) {
                      game.audio.play(Sfx.shield);
                    }
                  },
                ),
        ),
        _Work(
          title: next == null
              ? 'Bậc ${g.stage.label}'
              : 'Thăng bậc ${next.stage.label}',
          text: next == null
              ? 'Đã ở bậc cao nhất.'
              : 'Máu, công, giáp, kháng tăng từ '
                    '${percent(g.stage.statMultiplier)} lên '
                    '${percent(next.stage.statMultiplier)}. '
                    'Kỹ năng luyện được tới cấp ${next.stage.skillCap}.',
          button: next == null
              ? null
              : PayButton(
                  label: 'Thăng bậc',
                  resource: Resource.haoKhi,
                  cost: next.cost,
                  purse: army.purse,
                  onPay: () {
                    if (game.store.change((a) => a.promote(hero.id))) {
                      game.audio.play(Sfx.morale);
                    }
                  },
                ),
        ),
        const SizedBox(height: 2),
        for (final (kind, s) in [
          ('Kỹ năng', hero.skill),
          ('Tuyệt kỹ', hero.ultimate),
        ])
          if (s != null) _SkillLine(kind: kind, skill: s),
        if (hero.passiveText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Nội tại: ${hero.passiveText}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// The three stages in a row, with the ones reached lit.
class _Stages extends StatelessWidget {
  const _Stages(this.now);
  final HeroStage now;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final s in HeroStage.values) ...[
        if (s.index > 0)
          const Icon(Icons.chevron_right, size: 16, color: _muted),
        Text(
          s.label,
          style: TextStyle(
            color: s == now ? _gold : _muted,
            fontSize: 12,
            fontWeight: s == now ? FontWeight.w900 : FontWeight.w500,
          ),
        ),
      ],
    ],
  );
}

/// One thing to spend on: what it does, and the button that pays for it.
class _Work extends StatelessWidget {
  const _Work({required this.title, required this.text, this.button});
  final String title;
  final String text;
  final Widget? button;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(text, style: const TextStyle(color: _muted, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ?button,
      ],
    ),
  );
}

class _SkillLine extends StatelessWidget {
  const _SkillLine({required this.kind, required this.skill});
  final String kind;
  final SkillDef skill;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$kind ',
                style: const TextStyle(color: _muted),
              ),
              TextSpan(
                text: skill.name,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextSpan(
                text: '  ${describeSkill(skill)}',
                style: const TextStyle(color: _gold),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 12),
        ),
        if (skill.note.isNotEmpty)
          Text(
            skill.note,
            style: const TextStyle(
              color: _muted,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
      ],
    ),
  );
}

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
      final skill = 'kỹ năng ${g.skillLevel}';
      return army.fights(h.id)
          ? '${g.stage.label} · $skill'
          : 'Dự bị · ${g.stage.label} · $skill';
    },
    page: _page,
  );

  void _raise(bool Function(PlayerArmy) work) {
    if (game.store.change(work)) game.audio.play(Sfx.morale);
  }

  Widget _page(UnitDef hero) {
    final g = army.growthOf(hero.id);
    final unit = army.unitOf(hero);
    final skill = army.skillUpgrade(hero.id);
    final next = army.promotion(hero.id);
    final shards = army.promotionShards(hero.id);
    const effects = 'Sát thương, hồi máu, khiên, nộ';
    String percent(double x) => '${(x * 100).round()}%';
    String bonus(int level) => '+${percent(skillLevelMultiplier(level) - 1)}';

    return ListView(
      children: [
        HeroHeader(game, unit, below: _Stages(g.stage)),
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
              : Wrap(
                  spacing: 8,
                  children: [
                    PayButton(
                      label: 'Thăng bậc',
                      resource: Resource.haoKhi,
                      cost: next.cost,
                      purse: army.purse,
                      onPay: () => _raise((a) => a.promote(hero.id)),
                    ),
                    if (shards != null)
                      ShardButton(
                        label: 'Bằng mảnh',
                        cost: shards,
                        have: army.shardsOf(hero.id),
                        onPay: () =>
                            _raise((a) => a.promoteWithShards(hero.id)),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 2),
        HeroSkills(hero),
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

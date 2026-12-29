import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../content.dart';
import '../game/audio.dart';
import '../game/battle_game.dart';
import '../hud/parts.dart';
import 'building_panel.dart';
import 'formation.dart';
import 'hero_card.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Chiêu Hiền: recruits heroes with shards, and shows where to find them.
Future<void> showRecruiting(BuildContext context, BattleGame game) =>
    showBuilding(
      context,
      game.store,
      name: 'Chiêu Hiền',
      purpose: 'Gom đủ mảnh tướng thì chiêu mộ được tướng mới.',
      resources: const [],
      builder: (_) => _Recruiting(game),
    );

class _Recruiting extends StatelessWidget {
  const _Recruiting(this.game);
  final BattleGame game;

  PlayerArmy get army => game.store.army;

  /// Heroes who don't start with the player, the easiest to get first. The
  /// order stays put when one is recruited.
  static final _heroes = content.heroes.where((h) => !h.starter).toList()
    ..sort((a, b) => a.tier.index.compareTo(b.tier.index));

  @override
  Widget build(BuildContext context) => HeroPages(
    heroes: _heroes,
    first: _heroes.where(army.canRecruit).firstOrNull?.id,
    note: (h) => army.owns(h.id)
        ? 'Đã chiêu mộ'
        : army.canRecruit(h)
        ? 'Đủ mảnh, chiêu mộ được'
        : '${shardCount(army, h)} mảnh',
    page: (hero) => _page(context, hero),
  );

  Widget _page(BuildContext context, UnitDef hero) {
    final mine = army.owns(hero.id);
    return ListView(
      children: [
        HeroHeader(
          game,
          army.unitOf(hero),
          below: mine ? _here(context, hero) : _shards(hero),
        ),
        const SizedBox(height: 4),
        for (final line in _ways(hero))
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              line,
              style: const TextStyle(color: _ink, fontSize: 13),
            ),
          ),
        HeroSkills(hero),
      ],
    );
  }

  Widget _here(BuildContext context, UnitDef hero) => Row(
    children: [
      Expanded(
        child: Text(
          'Đang có ${army.shardsOf(hero.id)} mảnh, '
          'dùng để thăng bậc ở Giảng Võ Đường.',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
      ),
      if (!army.fights(hero.id)) ...[
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () {
            game.audio.play(Sfx.click);
            showFormation(context, game, hero: hero.id);
          },
          child: const Text('Đưa vào đội'),
        ),
      ],
    ],
  );

  Widget _shards(UnitDef hero) {
    final need = shardsToRecruit(hero.tier), have = army.shardsOf(hero.id);
    return Row(
      children: [
        const Icon(shardIcon, size: 16, color: _gold),
        const SizedBox(width: 6),
        Text(
          '$have/$need',
          style: const TextStyle(
            color: _ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (have / need).clamp(0, 1),
              minHeight: 6,
              color: _gold,
              backgroundColor: const Color(0x22FFFFFF),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ShardButton(
          label: 'Chiêu mộ',
          cost: need,
          have: have,
          onPay: () {
            if (game.store.change((a) => a.recruit(hero))) {
              game.audio.play(Sfx.morale);
            }
          },
        ),
      ],
    );
  }

  /// Every way to get [hero], or more of their shards.
  List<String> _ways(UnitDef hero) {
    final mine = army.owns(hero.id);
    String stage(int chapter, int number) =>
        'màn $number'
        '${content.stages.every((s) => s.chapter == chapter) ? '' : ' chương $chapter'}';
    final how = hero.joins;
    return [
      for (final s in content.shardSources(hero))
        'Thắng ${stage(s.stage.chapter, s.stage.number)}: '
            '${(s.drop.chance * 100).round()}% rơi ${s.drop.count} mảnh.',
      if (how != null && !mine)
        if (how.stars case final n?)
          'Đạt $n sao thì ${hero.name} tự gia nhập, đang có '
              '${game.store.progress.totalStars(content)} sao.'
        else if (how.trial case final name?)
          'Vượt thử thách $name (sắp ra mắt).'
        else if (content.stages.any(
          (s) => s.chapter == how.chapter && s.number == how.stage,
        ))
          'Thắng ${stage(how.chapter!, how.stage!)} lần đầu thì ${hero.name} tự gia nhập.'
        else
          'Thắng màn ${how.stage} lần đầu thì ${hero.name} tự gia nhập '
              '(màn này sắp ra mắt).',
    ];
  }
}

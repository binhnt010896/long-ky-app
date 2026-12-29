import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../game/battle_game.dart';
import '../game/look.dart';
import '../hud/describe.dart';
import '../hud/parts.dart';
import '../map/troop.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// A hero standing alone, fitted into [size]. Nobody is drawn bigger than in
/// battle.
class HeroFigure extends StatelessWidget {
  const HeroFigure(this.game, this.unit, {required this.size, super.key});
  final BattleGame game;
  final Unit unit;
  final Size size;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: CustomPaint(
      painter: TroopPainter(
        Troop.leader(unit),
        images: game.images,
        feetY: size.height - 8,
        scale: min(1, (size.height - 12) / heroSetFor(unit).tall),
      ),
    ),
  );
}

/// The top of a hero's page: the hero, name, tier and binh chủng.
class HeroHeader extends StatelessWidget {
  const HeroHeader(this.game, this.unit, {required this.below, super.key});
  final BattleGame game;
  final Unit unit;
  final Widget below;

  @override
  Widget build(BuildContext context) {
    final hero = unit.def;
    return Row(
      children: [
        HeroFigure(game, unit, size: const Size(150, 96)),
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
              below,
            ],
          ),
        ),
      ],
    );
  }
}

/// What a hero does in battle.
class HeroSkills extends StatelessWidget {
  const HeroSkills(this.hero, {super.key});
  final UnitDef hero;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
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

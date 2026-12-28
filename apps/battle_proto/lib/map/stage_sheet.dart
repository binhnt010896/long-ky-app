import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../content.dart';
import '../game/battle_game.dart';
import '../hud/parts.dart';
import 'troop.dart';

const _panel = Color(0xF21B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Shows what waits at [stage]. Returns true when the player chooses to fight.
Future<bool> showStageSheet(
  BuildContext context,
  BattleGame game,
  StageDef stage,
) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xAA000000),
      builder: (_) => _StageSheet(game, stage),
    ) ??
    false;

class _StageSheet extends StatelessWidget {
  const _StageSheet(this.game, this.stage);
  final BattleGame game;
  final StageDef stage;

  @override
  Widget build(BuildContext context) {
    final progress = game.store.progress;
    final open = progress.isOpen(content, stage);
    final before = progress.next(content);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: _gold,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return Dialog(
      backgroundColor: _panel,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0x55F2C14E)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stage.name,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              // The buttons stay in reach on short screens; the rest scrolls.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        stage.intro,
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                      heading('Sao'),
                      StarGoals(held: progress.stars(stage)),
                      heading('Quân địch'),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final u in buildSide(stage.enemies, Side.enemy))
                            _Enemy(game, u),
                        ],
                      ),
                      if (stage.drops.isNotEmpty) ...[
                        heading('Chiến lợi phẩm có thể rơi'),
                        DropList(stage: stage, armory: game.armory),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      open || before == null
                          ? ''
                          : 'Thắng màn ${before.number} trước',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Đóng'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: open ? () => Navigator.pop(context, true) : null,
                    child: const Text('Xuất trận'),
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

class _Enemy extends StatelessWidget {
  const _Enemy(this.game, this.unit);
  final BattleGame game;
  final Unit unit;

  @override
  Widget build(BuildContext context) {
    final boss = unit.def.isHero;
    return Container(
      width: 132,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: boss ? _gold : Colors.transparent),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 60,
            width: double.infinity,
            child: CustomPaint(
              painter: TroopPainter(
                Troop.of(unit),
                images: game.images,
                feetY: 50,
                scale: 0.72,
              ),
            ),
          ),
          Text(
            unit.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          BinhChungTag(unit.binhChung, label: true),
        ],
      ),
    );
  }
}

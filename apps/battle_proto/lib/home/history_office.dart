import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../content.dart';
import '../game/battle_game.dart';
import '../hud/parts.dart';
import 'building_panel.dart';

const _muted = Color(0xFFB3AAB8);

/// Quốc Sử Viện (where Lê Văn Hưu wrote the first Đại Việt sử ký; Toàn thư, Bản
/// kỷ, quyển 5): the true stories of the battles won so far.
Future<void> showHistoryOffice(BuildContext context, BattleGame game) =>
    showBuilding(
      context,
      game.store,
      name: 'Quốc Sử Viện',
      purpose: 'Chuyện thật của những trận đã thắng.',
      builder: (_) => _Pages(game.store.progress),
    );

class _Pages extends StatefulWidget {
  const _Pages(this.progress);
  final CampaignProgress progress;

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final _stages = [
    for (final s in content.stagesInOrder)
      if (s.history != null) s,
  ];

  /// Opens on the latest page there is to read.
  late StageDef? _picked = _stages.where(widget.progress.won).lastOrNull;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 220,
        child: ListView(
          children: [
            for (final s in _stages)
              if (widget.progress.won(s))
                HeroTab(
                  name: s.name,
                  note: s.history!.result,
                  selected: s.id == _picked?.id,
                  onTap: () => setState(() => _picked = s),
                )
              else
                Opacity(
                  opacity: 0.6,
                  child: HeroTab(
                    name: 'Màn ${s.number}',
                    note: 'Thắng để mở trang này',
                    selected: false,
                  ),
                ),
          ],
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: switch (_picked?.history) {
          final card? => SingleChildScrollView(
            child: HistoryPage(card, width: double.infinity),
          ),
          null => const Center(
            child: Text(
              'Chưa có trang sử nào.\nThắng màn đầu tiên để mở trang đầu tiên.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 14, height: 1.5),
            ),
          ),
        },
      ),
    ],
  );
}

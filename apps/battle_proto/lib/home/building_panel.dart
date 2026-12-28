import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../hud/parts.dart';
import '../progress_store.dart';

const _panel = Color(0xF21B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);

/// The inside of one of the citadel's buildings. Rebuilds as the army changes.
Future<void> showBuilding(
  BuildContext context,
  ProgressStore store, {
  required String name,
  required String purpose,
  required WidgetBuilder builder,
  List<Resource> resources = const [],
}) => showDialog<void>(
  context: context,
  barrierColor: const Color(0xAA000000),
  builder: (context) => Dialog(
    backgroundColor: _panel,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: const BorderSide(color: Color(0x55F2C14E)),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860, maxHeight: 520),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      purpose,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                  PurseBar(store.army.purse, show: resources),
                  IconButton(
                    tooltip: 'Đóng',
                    icon: const Icon(Icons.close, color: _muted, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(child: Builder(builder: builder)),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// A building's list of heroes on the left and the picked one's page on the
/// right.
class HeroPages extends StatefulWidget {
  const HeroPages({
    required this.heroes,
    required this.note,
    required this.page,
    this.first,
    super.key,
  });
  final List<UnitDef> heroes;

  /// The line under a hero's name.
  final String Function(UnitDef hero) note;
  final Widget Function(UnitDef hero) page;

  /// Id of the hero to open on; the first in the list when null.
  final String? first;

  @override
  State<HeroPages> createState() => _HeroPagesState();
}

class _HeroPagesState extends State<HeroPages> {
  late int _picked = max(
    0,
    widget.heroes.indexWhere((h) => h.id == widget.first),
  );

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 176,
        child: ListView(
          children: [
            for (final (i, h) in widget.heroes.indexed)
              HeroTab(
                name: h.name,
                note: widget.note(h),
                selected: i == _picked,
                onTap: () => setState(() => _picked = i),
              ),
          ],
        ),
      ),
      const SizedBox(width: 14),
      Expanded(child: widget.page(widget.heroes[_picked])),
    ],
  );
}

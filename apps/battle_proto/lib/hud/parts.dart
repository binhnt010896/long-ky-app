/// Small pieces shared by the battle screen and the chapter map.
library;

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/material.dart';

import '../game/look.dart';

const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

class BinhChungTag extends StatelessWidget {
  const BinhChungTag(this.b, {this.label = false, super.key});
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

/// What a boss can drop, with the chance per win; owned pieces are ticked.
class DropList extends StatelessWidget {
  const DropList({required this.stage, required this.armory, super.key});
  final StageDef stage;
  final Armory armory;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final d in stage.drops)
          Row(
            children: [
              Icon(
                armory.owns(d.gear) ? Icons.check_circle : Icons.lock_outline,
                size: 14,
                color: armory.owns(d.gear) ? _gold : _muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${d.gear.name} · ${d.gear.slot.label}',
                  style: const TextStyle(color: _ink, fontSize: 12),
                ),
              ),
              Text(
                '${(d.chance * 100).round()}%',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
      ],
    );
  }
}

/// The three goals of a stage: gold stars for the ones held, and a note on
/// the ones just won.
class StarGoals extends StatelessWidget {
  const StarGoals({required this.held, this.added = const {}, super.key});
  final Set<StarGoal> held;
  final Set<StarGoal> added;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final g in StarGoal.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  held.contains(g) ? Icons.star : Icons.star_border,
                  size: 18,
                  color: held.contains(g) ? _gold : _muted,
                ),
                const SizedBox(width: 6),
                Text(
                  g.label,
                  style: TextStyle(
                    color: held.contains(g) ? _ink : _muted,
                    fontSize: 13,
                  ),
                ),
                if (added.contains(g))
                  const Text(
                    '  Mới!',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

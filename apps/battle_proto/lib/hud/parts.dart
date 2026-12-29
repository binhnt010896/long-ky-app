/// Small pieces shared by the citadel, the chapter map and the battle screen.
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

/// What a boss can drop, with the chance per win: gear, ticked once owned, and
/// hero shards with how many the player holds.
class DropList extends StatelessWidget {
  const DropList({required this.stage, required this.army, super.key});
  final StageDef stage;
  final PlayerArmy army;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, bool have, String text, double chance) => Row(
      children: [
        Icon(icon, size: 14, color: have ? _gold : _muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(color: _ink, fontSize: 12)),
        ),
        Text(
          '${(chance * 100).round()}%',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    );
    return Column(
      children: [
        for (final d in stage.drops)
          if (army.armory.owns(d.gear) case final have)
            line(
              have ? Icons.check_circle : Icons.lock_outline,
              have,
              '${d.gear.name} · ${d.gear.slot.label}',
              d.chance,
            ),
        for (final d in stage.shards)
          line(
            shardIcon,
            army.owns(d.hero.id),
            '${d.count} mảnh ${d.hero.name} · ${shardCount(army, d.hero)}',
            d.chance,
          ),
      ],
    );
  }
}

const shardIcon = Icons.extension;

/// The shards held of [hero] and how many recruit them, or just the shards
/// held once they are here.
String shardCount(PlayerArmy army, UnitDef hero) => army.owns(hero.id)
    ? 'có ${army.shardsOf(hero.id)}'
    : '${army.shardsOf(hero.id)}/${shardsToRecruit(hero.tier)}';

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

/// What really happened at this battle.
class HistoryPage extends StatelessWidget {
  const HistoryPage(this.card, {this.width = 340, super.key});
  final HistoryCard card;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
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

/// A hero's rarity, D to SS. Gold for S and SS.
class TierTag extends StatelessWidget {
  const TierTag(this.tier, {super.key});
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

/// A hero to pick in a building.
class HeroTab extends StatelessWidget {
  const HeroTab({
    required this.name,
    required this.note,
    required this.selected,
    this.onTap,
    super.key,
  });
  final String name;
  final String note;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? const Color(0xFF3A3150) : const Color(0x14FFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: selected ? _gold : const Color(0x22FFFFFF)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(note, style: const TextStyle(color: _muted, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A hero's stats, with what [worn] adds to [bare].
class StatLine extends StatelessWidget {
  const StatLine({required this.bare, required this.worn, super.key});
  final Unit bare;
  final Unit worn;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, num a, num b, {String unit = ''}) {
      final diff = b - a;
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label ',
                style: const TextStyle(color: _muted),
              ),
              TextSpan(
                text: '$b$unit',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (diff != 0)
                TextSpan(
                  text: ' (${diff > 0 ? '+' : ''}$diff)',
                  style: TextStyle(
                    color: diff > 0
                        ? const Color(0xFF81C784)
                        : const Color(0xFFE57373),
                  ),
                ),
            ],
          ),
          style: const TextStyle(fontSize: 12),
        ),
      );
    }

    final a = bare.stats, b = worn.stats;
    return Wrap(
      runSpacing: 4,
      children: [
        stat('Máu', a.hp, b.hp),
        stat('Công', a.attack, b.attack),
        stat('Tinh thần', a.spirit, b.spirit),
        stat('Giáp', a.armour, b.armour),
        stat('Kháng', a.resist, b.resist),
        stat('Tốc', a.speed, b.speed),
        stat(
          'Chí mạng',
          (a.crit * 100).round(),
          (b.crit * 100).round(),
          unit: '%',
        ),
        stat('Tích nộ', 100, (worn.energyGain * 100).round(), unit: '%'),
      ],
    );
  }
}

IconData resourceIcon(Resource r) => switch (r) {
  Resource.iron => Icons.hardware,
  Resource.binhThu => Icons.menu_book,
  Resource.haoKhi => Icons.local_fire_department,
};

Color resourceColor(Resource r) => switch (r) {
  Resource.iron => const Color(0xFFB9C7D6),
  Resource.binhThu => const Color(0xFFE9CF97),
  Resource.haoKhi => const Color(0xFFFF8A5C),
};

/// A short message at the foot of the screen.
void showNote(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 320,
        duration: const Duration(seconds: 2),
        content: Text(text, textAlign: TextAlign.center),
      ),
    );
}

/// What a resource is for and where it comes from.
String resourceNote(Resource r) => switch (r) {
  Resource.iron => 'Sắt: nâng trang bị ở Lò Rèn. Có được sau mỗi trận thắng.',
  Resource.binhThu =>
    'Binh thư: luyện kỹ năng ở Giảng Võ Đường. Có được sau mỗi trận thắng.',
  Resource.haoKhi =>
    'Hào khí: thăng bậc tướng ở Giảng Võ Đường. Mỗi sao mới được 1.',
};

/// 1234567 as "1.234.567".
String grouped(int n) =>
    '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

/// One amount of one resource.
class Amount extends StatelessWidget {
  const Amount(
    this.resource,
    this.amount, {
    this.gain = false,
    this.color,
    super.key,
  });
  final Resource resource;
  final int amount;

  /// Shown as a gain: "+120 Sắt".
  final bool gain;

  /// Colour of the number and icon, when it isn't the usual.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$amount ${resource.label}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            resourceIcon(resource),
            size: 16,
            color: color ?? resourceColor(resource),
          ),
          const SizedBox(width: 4),
          Text(
            gain ? '+${grouped(amount)} ${resource.label}' : grouped(amount),
            style: TextStyle(
              color: color ?? _ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the player has to spend.
class PurseBar extends StatelessWidget {
  const PurseBar(this.purse, {this.show = Resource.values, super.key});
  final Purse purse;
  final List<Resource> show;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final r in show)
        Tooltip(
          message: resourceNote(r),
          triggerMode: TooltipTriggerMode.tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
            child: Amount(r, purse[r]),
          ),
        ),
    ],
  );
}

/// Pays [cost] for something; greyed out while [purse] can't cover it.
class PayButton extends StatelessWidget {
  const PayButton({
    required this.label,
    required this.resource,
    required this.cost,
    required this.purse,
    required this.onPay,
    super.key,
  });
  final String label;
  final Resource resource;
  final Purse cost;
  final Purse purse;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final can = purse.covers(cost);
    return _Pay(
      label: label,
      onPay: can ? onPay : null,
      price: Amount(resource, cost[resource], color: _Pay.priceColor(can)),
    );
  }
}

/// Pays [cost] shards of a hero; greyed out while the player [have]s fewer.
class ShardButton extends StatelessWidget {
  const ShardButton({
    required this.label,
    required this.cost,
    required this.have,
    required this.onPay,
    super.key,
  });
  final String label;
  final int cost;
  final int have;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final can = have >= cost, color = _Pay.priceColor(can);
    return _Pay(
      label: label,
      onPay: can ? onPay : null,
      price: Semantics(
        label: '$cost mảnh',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(shardIcon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              '$cost',
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pay extends StatelessWidget {
  const _Pay({required this.label, required this.price, required this.onPay});
  final String label;
  final Widget price;

  /// Null while the player can't pay.
  final VoidCallback? onPay;

  static const _dark = Color(0xFF1B1408);
  static Color priceColor(bool can) => can ? _dark : const Color(0xFFE57373);

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: _gold,
        foregroundColor: _dark,
        disabledBackgroundColor: const Color(0x22FFFFFF),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 38),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      onPressed: onPay,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: onPay == null ? _muted : _dark,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          price,
        ],
      ),
    );
  }
}

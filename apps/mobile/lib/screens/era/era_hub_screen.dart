import 'dart:math';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../state/media_prefetch.dart';
import '../../state/providers.dart';
import '../../state/unlock_store.dart';
import '../../state/visit_store.dart';
import '../../theme/era_palette_mapping.dart';
import '../../widgets/circle_icon_button.dart';
import '../../widgets/lang_toggle.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/narration_button.dart';
import '../../widgets/pressable.dart';
import '../../widgets/scroll_chrome.dart';
import '../../state/narration_controller.dart';
import '../../widgets/tilted_backdrop.dart';
import '../event/widgets/event_figures.dart';

/// Era Hub — the era's home. A parallax hero (kicker, title, span, tagline)
/// opening onto a scroll that answers *who* and *why*: an editorial intro, the
/// chronicle it is drawn from, and the era's key figures — then the CTA into the
/// chronological timeline (the *when*). VI primary, EN toggle.
class EraHubScreen extends ConsumerWidget {
  const EraHubScreen({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eraAsync = ref.watch(eraProvider(slug));
    final lang = ref.watch(langProvider);

    // Warm this era's event/figure art and its cover video in the background
    // as soon as it loads — cheap to repeat (cache-checked) on later rebuilds
    // (e.g. the VI/EN toggle), so no extra guard is needed.
    eraAsync.whenData((era) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => MediaPrefetcher.instance.queue(eraHubMediaFor(era)));
    });

    return Scaffold(
      backgroundColor: VSColors.lacquer,
      body: eraAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VSColors.gold),
        ),
        error: (e, _) => LoadErrorView(
          error: e,
          onRetry: () => ref.invalidate(eraProvider(slug)),
        ),
        data: (era) => TiltedBackdrop(
          era: era,
          palette: paletteForEra(era),
          allowVideo: true,
          child: SafeArea(
            bottom: false,
            child: ScrollChrome(
              safeTop: false,
              body: Stack(
                children: <Widget>[
                  // The whole hub scrolls over the fixed parallax scene: hero band
                  // first, then the era-home facets on a dark reading sheet.
                  ListView(
                    key: const ValueKey<String>('era-hub-scroll'),
                    padding: EdgeInsets.zero,
                    children: <Widget>[
                      _HubHero(era: era, lang: lang),
                      _HubBody(era: era, lang: lang),
                    ],
                  ),
                  // The timeline CTA floats over the scroll so it is seen on the
                  // first screen, not only at the end of the sheet.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _ExploreDock(
                      era: era,
                      lang: lang,
                      onTap: () => context.push('/era/${era.slug}/timeline'),
                    ),
                  ),
                ],
              ),
              // Pinned chrome over the hero.
              bar: Padding(
                padding: const EdgeInsets.symmetric(horizontal: VSSpacing.xl)
                    .add(const EdgeInsets.only(top: VSSpacing.sm)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    CircleIconButton.back(
                      // Up-navigate to the era list (Home) when there is
                      // nothing to pop — e.g. after arriving here via a
                      // stack-replacing `go` from event detail / timeline.
                      onTap: () =>
                          context.canPop() ? context.pop() : context.go('/'),
                    ),
                    Row(
                      children: <Widget>[
                        NarrationButton(
                          kind: NarrationKind.era,
                          id: era.slug,
                        ),
                        CircleIconButton(
                          icon: Icons.map_outlined,
                          labelVi: 'Bản đồ lãnh thổ thời kỳ này',
                          labelEn: 'Territory map for this era',
                          onTap: () => context.push('/map?era=${era.slug}'),
                        ),
                        const SizedBox(width: VSSpacing.xxs),
                        const LangToggle(compact: true),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HubHero extends StatelessWidget {
  const _HubHero({required this.era, required this.lang});

  final Era era;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    // A tall band so the era lands as a "chapter cover" before the sheet.
    final height = MediaQuery.sizeOf(context).height * 0.62;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // A soft dark pool, so the words hold up on any part of the art. It
          // fades out fully before the band's top and bottom edges: cut off
          // there, it would draw a hard line across the picture.
          IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius:
                        constraints.maxHeight / 2 / constraints.biggest.shortestSide,
                    colors: const <Color>[
                      Color(0xC7060D0C),
                      Color(0x99060D0C),
                      Color(0x00060D0C),
                    ],
                    stops: const <double>[0, 0.58, 1],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: VSSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    era.kicker.resolve(lang).toUpperCase(),
                    style: VSType.kicker.copyWith(shadows: _heroTextShadow),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: VSSpacing.lg),
                  Hero(
                    tag: 'era-title-${era.slug}',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        era.title.resolve(lang),
                        style: VSType.hub.copyWith(
                          shadows: const <Shadow>[
                            Shadow(
                                color: Color(0x99000000),
                                blurRadius: 26,
                                offset: Offset(0, 2)),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: VSSpacing.lg),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(width: 24, height: 1, color: VSColors.gold),
                      const SizedBox(width: VSSpacing.sm + 2),
                      Text(
                        era.yearRange.display.resolve(lang),
                        style: VSType.label.copyWith(shadows: _heroTextShadow),
                      ),
                      const SizedBox(width: VSSpacing.sm + 2),
                      Container(width: 24, height: 1, color: VSColors.gold),
                    ],
                  ),
                  const SizedBox(height: VSSpacing.lg),
                  Text(
                    era.subtitle.resolve(lang),
                    style: VSType.subtitleItalic.copyWith(shadows: _heroTextShadow),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: VSSpacing.xl),
                  const _ScrollCue(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const List<Shadow> _heroTextShadow = <Shadow>[
  Shadow(color: Color(0xCC000000), blurRadius: 14, offset: Offset(0, 1)),
];

/// A faint "scroll for more" affordance seated under the hero.
class _ScrollCue extends StatelessWidget {
  const _ScrollCue();

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.keyboard_arrow_down,
      size: 26,
      color: VSColors.gold.withValues(alpha: 0.7),
    );
  }
}

/// Bottom inset of the floating timeline CTA: 24px, raised when the system
/// navigation bar would cover it (the hub is edge-to-edge at the bottom).
double _dockBottomInset(BuildContext context) =>
    max(VSSpacing.xl, MediaQuery.paddingOf(context).bottom + VSSpacing.md);

/// Height of the explore pill.
const double _explorePillHeight = 56;

/// The era-home sheet below the hero: editorial intro, chronicle provenance,
/// the roster of figures, and the event count and quiz link that close it.
class _HubBody extends StatelessWidget {
  const _HubBody({required this.era, required this.lang});

  final Era era;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    const sheet = Color(0xF2060D0C);
    final n = era.events.length;
    final count = lang == Lang.vi
        ? '$n sự kiện · 1 bộ chính sử'
        : '$n events · 1 chronicle';
    return Column(
      children: <Widget>[
        // Fade the scene into the reading sheet.
        Container(
          height: 72,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0x00060D0C), sheet],
            ),
          ),
        ),
        Container(
          color: sheet,
          // The bottom inset keeps the sheet's last lines clear of the
          // floating explore pill once scrolled to the end.
          padding: EdgeInsets.fromLTRB(VSSpacing.xl, 0, VSSpacing.xl,
              _explorePillHeight + _dockBottomInset(context) + VSSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (era.overview != null) ...<Widget>[
                Text(era.overview!.resolve(lang), style: VSType.reading),
                const SizedBox(height: VSSpacing.xl),
              ],
              _ChronicleCard(source: era.primarySource, lang: lang),
              if (era.characters.isNotEmpty) ...<Widget>[
                const SizedBox(height: VSSpacing.xl),
                _EraUnlockHeader(slug: era.slug),
                EventFigures(figures: era.characters, slug: era.slug, lang: lang),
              ],
              const SizedBox(height: VSSpacing.xxl),
              Center(
                child: Column(
                  children: <Widget>[
                    Text(
                      count.toUpperCase(),
                      style: VSType.caption.copyWith(
                        letterSpacing: VSType.track(0.24, 11),
                        fontSize: 11,
                        color: VSColors.inkFaint,
                      ),
                    ),
                    _ReadProgress(era: era, lang: lang),
                    const SizedBox(height: VSSpacing.xs),
                    _QuizLink(eraSlug: era.slug, lang: lang),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The single chronicle this era is drawn from — provenance, made visible.
class _ChronicleCard extends StatelessWidget {
  const _ChronicleCard({required this.source, required this.lang});

  final Citation source;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    final label = lang == Lang.vi ? 'BỘ CHÍNH SỬ' : 'THE CHRONICLE';
    final section = source.section?.resolve(lang);
    final meta = <String>[
      if (section != null) section,
      if (source.author != null) source.author!,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: VSSpacing.md, vertical: VSSpacing.md),
      decoration: BoxDecoration(
        color: VSColors.inkPrimary.withValues(alpha: 0.03),
        borderRadius: VSRadii.cardAll,
        border: Border.all(color: VSColors.goldBorder),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.auto_stories, size: 20, color: VSColors.goldBright),
          const SizedBox(width: VSSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: VSType.overline.copyWith(
                    color: VSColors.goldBright,
                    letterSpacing: VSType.track(0.34, 10),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(source.work, style: VSType.cardTitle.copyWith(fontSize: 15)),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: VSType.caption.copyWith(
                      color: VSColors.inkMuted,
                      letterSpacing: VSType.track(0.14, 11),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The timeline CTA, docked at the bottom of the hub over a dark scrim so it
/// stays legible over both the hero scene and the reading sheet.
class _ExploreDock extends StatelessWidget {
  const _ExploreDock({
    required this.era,
    required this.lang,
    required this.onTap,
  });

  final Era era;
  final Lang lang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ctaLabel = lang == Lang.vi ? 'Xem dòng sự kiện' : 'Explore the events';

    return Stack(
      children: <Widget>[
        // The scrim never takes touches, so the hub still scrolls through it.
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0x00060D0C), Color(0xE6060D0C)],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(VSSpacing.xl, VSSpacing.huge,
              VSSpacing.xl, _dockBottomInset(context)),
          child: Pressable(
            key: const ValueKey<String>('era-hub-explore'),
            onTap: onTap,
            child: Container(
              // At least the pill's height; taller when large text needs it.
              constraints: const BoxConstraints(minHeight: _explorePillHeight),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // The in-sheet pill's gold wash, flattened onto lacquer so it
                // stays solid over the hero scene.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color.alphaBlend(VSColors.goldBright.withValues(alpha: 0.16),
                        VSColors.lacquerVoid),
                    Color.alphaBlend(VSColors.gold.withValues(alpha: 0.10),
                        VSColors.lacquerVoid),
                  ],
                ),
                borderRadius: VSRadii.pillAll,
                border: Border.all(color: VSColors.gold.withValues(alpha: 0.6)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 30,
                      offset: Offset(0, 8)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    ctaLabel,
                    style: VSType.label.copyWith(
                      color: VSColors.inkPrimary,
                      letterSpacing: VSType.track(0.14, 14),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: VSSpacing.sm + 2),
                  const Icon(Icons.arrow_forward,
                      size: 16, color: VSColors.goldBright),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A quiet text link into Câu đố, scoped to this one era — not a badge or a
/// pill, just a line of text under the timeline CTA.
class _QuizLink extends StatelessWidget {
  const _QuizLink({required this.eraSlug, required this.lang});

  final String eraSlug;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      minSize: kMinTapTarget,
      onTap: () {
        final seed = Random().nextInt(1 << 31);
        context.push('/sanh/cau-do/choi?mode=era&era=$eraSlug&seed=$seed');
      },
      child: Text(
        lang == Lang.vi
            ? 'Thử sức kỷ nguyên này ›'
            : 'Test yourself on this era ›',
        style: VSType.caption.copyWith(color: VSColors.goldBright),
      ),
    );
  }
}

/// "Đã đọc 3/7 sự kiện" over a thin gold bar — how far into this era's events
/// the reader is. Nothing until they have opened one.
class _ReadProgress extends ConsumerWidget {
  const _ReadProgress({required this.era, required this.lang});

  final Era era;
  final Lang lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visited =
        ref.watch(visitedProvider).valueOrNull ?? const <String>{};
    final total = era.events.length;
    final read =
        era.events.where((e) => visited.contains(VisitKey.event(e.id))).length;
    if (read == 0 || total == 0) return const SizedBox(height: VSSpacing.sm);
    return Padding(
      key: const ValueKey<String>('era-read-progress'),
      padding: const EdgeInsets.only(top: VSSpacing.md, bottom: VSSpacing.xs),
      child: Column(
        children: <Widget>[
          Text(
            lang == Lang.vi
                ? 'Đã đọc $read/$total sự kiện'
                : '$read of $total events read',
            style: VSType.caption.copyWith(color: VSColors.gold),
          ),
          const SizedBox(height: VSSpacing.xs),
          SizedBox(
            width: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: read / total,
                minHeight: 3,
                color: VSColors.goldBright,
                backgroundColor: VSColors.inkHairline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "3/6 chân dung · 2/6 tranh sự kiện": how much of this era's hidden art is
/// open. Nothing for an era whose art is not hidden (the photographed ones).
class _EraUnlockHeader extends ConsumerWidget {
  const _EraUnlockHeader({required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(eraUnlockProgressProvider(slug));
    if (p == null) return const SizedBox.shrink();
    final en = ref.watch(langProvider) == Lang.en;
    final parts = <String>[
      if (p.peopleTotal > 0)
        en
            ? '${p.peopleOpened}/${p.peopleTotal} portraits'
            : '${p.peopleOpened}/${p.peopleTotal} chân dung',
      if (p.eventsTotal > 0)
        en
            ? '${p.eventsOpened}/${p.eventsTotal} event pictures'
            : '${p.eventsOpened}/${p.eventsTotal} tranh sự kiện',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: VSSpacing.sm),
      child: Text(
        parts.join(' · '),
        key: const ValueKey<String>('era-unlock-header'),
        style: VSType.caption.copyWith(color: VSColors.goldBright),
      ),
    );
  }
}

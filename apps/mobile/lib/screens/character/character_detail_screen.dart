import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../feedback/feedback.dart';
import '../../state/providers.dart';
import '../../theme/content_assets.dart';
import '../../theme/era_palette_mapping.dart';
import '../streets/street_reverse_chip.dart';
import '../../widgets/art_viewer.dart';
import '../../widgets/circle_icon_button.dart';
import '../../widgets/figure_bust.dart';
import '../../widgets/lang_toggle.dart';
import '../../widgets/scroll_chrome.dart';
import '../../widgets/narration_button.dart';
import '../../state/narration_controller.dart';
import '../../widgets/tilted_backdrop.dart';
import '../../widgets/unlock/art_gate.dart';
import '../../widgets/unlock/mystery_art.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/pressable.dart';

/// Character Detail — a figure's portrait, chronicle-grounded biography, and the
/// events in the era where they appear. Reached by tapping a figure avatar.
class CharacterDetailScreen extends ConsumerWidget {
  const CharacterDetailScreen({
    required this.slug,
    required this.figureId,
    super.key,
  });

  final String slug;
  final String figureId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eraAsync = ref.watch(eraProvider(slug));
    final lang = ref.watch(langProvider);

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
        data: (era) {
          final figure = era.figureById(figureId);
          if (figure == null) {
            return Center(
              child: Text(
                lang == Lang.vi ? 'Không tìm thấy nhân vật' : 'Figure not found',
                style: VSType.bodySmall,
              ),
            );
          }
          final appearances = era.eventsWithFigure(figureId);
          // Events no era lists that feature this person (none until one is
          // authored). The main list above stays era-scoped.
          final alsoIn = <HistoryEvent>[
            for (final e in ref.watch(standaloneEventsProvider).valueOrNull ??
                const <HistoryEvent>[])
              if (e.figureIds.contains(figureId)) e,
          ];
          return TiltedBackdrop(
            era: era,
            palette: paletteForEra(era),
            scrim: 0.4,
            child: SafeArea(
              bottom: false,
              child: ScrollChrome(
                safeTop: false,
                body: ListView(
                  padding: EdgeInsets.zero,
                  children: <Widget>[
                    _FigureHero(figure: figure, lang: lang),
                    _FigureSheet(
                      era: era,
                      figure: figure,
                      appearances: appearances,
                      alsoIn: alsoIn,
                      lang: lang,
                    ),
                  ],
                ),
                bar: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: VSSpacing.xl)
                          .add(const EdgeInsets.only(top: VSSpacing.sm)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      CircleIconButton.back(
                        onTap: () => context.pop(),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          NarrationButton(
                            kind: NarrationKind.person,
                            id: figure.id,
                          ),
                          FeedbackButton(
                            target: FeedbackTarget(
                              type: 'person',
                              id: figure.id,
                              title: figure.name.resolve(Lang.vi),
                              route: '/era/$slug/figure/${figure.id}',
                            ),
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
          );
        },
      ),
    );
  }
}

class _FigureHero extends StatelessWidget {
  const _FigureHero({required this.figure, required this.lang});

  final Character figure;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // A dedicated full-body image is a 2:3 portrait, rendered whole. A legacy
    // sheet instead exposes its full-body figure in the left panel (aspect
    // ~0.52). Either way the frame keeps the art's aspect so nothing stretches.
    final fullBody = figure.fullBody;
    final fullBodyPath = fullBody?.flagship ?? fullBody?.reduced;
    final sheetPath = figure.portrait?.flagship ?? figure.portrait?.reduced;
    final aspect = fullBodyPath != null ? 2 / 3 : FigureBust.fullBody.width;
    final frameWidth = (size.width * 0.58).clamp(180.0, 260.0);
    final frameHeight = frameWidth / aspect;
    return Padding(
      // Top pad clears the pinned back/toggle chrome.
      padding: const EdgeInsets.fromLTRB(
          VSSpacing.xl, 64, VSSpacing.xl, VSSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // The portrait stands on its own — rounded corners and a soft drop
          // shadow for depth, but NO frame/border around the image itself.
          Container(
            width: frameWidth,
            height: frameHeight,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              borderRadius: VSRadii.cardAll,
              boxShadow: <BoxShadow>[
                BoxShadow(
                    color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 16)),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ArtGate(
                  visitKey: VisitKey.person(figure.id),
                  kind: MysteryKind.full,
                  child: fullBodyPath != null
                      ? Image(
                          image: contentImageProvider(fullBodyPath),
                          fit: BoxFit.cover,
                          frameBuilder: fadeInImageFrame,
                          errorBuilder: (_, __, ___) =>
                              const ColoredBox(color: VSColors.lacquerRaised),
                        )
                      : sheetPath == null
                          ? const ColoredBox(color: VSColors.lacquerRaised)
                          : FigureBust(
                              path: sheetPath,
                              srcFraction: FigureBust.fullBody,
                            ),
                ),
                // Only a picture made to stand alone: a legacy sheet holds
                // several panels, of which this frame shows one.
                if (fullBodyPath != null)
                  ArtViewButton(
                    visitKey: VisitKey.person(figure.id),
                    path: fullBodyPath,
                    label: figure.name.resolve(lang),
                  ),
              ],
            ),
          ),
          UnlockPrompt(visitKey: VisitKey.person(figure.id)),
          const SizedBox(height: VSSpacing.lg),
          Text(
            figure.name.resolve(lang),
            style: VSType.title.copyWith(
              shadows: const <Shadow>[
                Shadow(
                    color: Color(0x99000000),
                    blurRadius: 22,
                    offset: Offset(0, 2)),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          if (figure.epithet != null) ...<Widget>[
            const SizedBox(height: VSSpacing.sm),
            Text(
              figure.epithet!.resolve(lang).toUpperCase(),
              style: VSType.label.copyWith(
                color: VSColors.goldBright,
                letterSpacing: VSType.track(0.24, 12),
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

class _FigureSheet extends StatelessWidget {
  const _FigureSheet({
    required this.era,
    required this.figure,
    required this.appearances,
    required this.alsoIn,
    required this.lang,
  });

  final Era era;
  final Character figure;
  final List<HistoryEvent> appearances;

  /// Standalone events featuring this person — "Cũng xuất hiện trong".
  final List<HistoryEvent> alsoIn;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    const sheet = Color(0xF2060D0C);
    final source = era.primarySource;
    final section = source.section?.resolve(lang);
    return Column(
      children: <Widget>[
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
          padding: const EdgeInsets.fromLTRB(
              VSSpacing.xl, 0, VSSpacing.xl, VSSpacing.huge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (figure.bio != null)
                Text(figure.bio!.resolve(lang), style: VSType.reading),
              if (appearances.isNotEmpty) ...<Widget>[
                const SizedBox(height: VSSpacing.xl),
                FigureSectionHeader(
                  label: lang == Lang.vi ? 'XUẤT HIỆN TRONG' : 'APPEARS IN',
                ),
                const SizedBox(height: VSSpacing.md),
                for (final e in appearances) ...<Widget>[
                  FigureAppearanceRow(
                    event: e,
                    lang: lang,
                    onTap: () =>
                        context.push('/era/${era.slug}/event/${e.id}'),
                  ),
                  const SizedBox(height: VSSpacing.sm),
                ],
              ],
              if (alsoIn.isNotEmpty) ...<Widget>[
                const SizedBox(height: VSSpacing.xl),
                FigureSectionHeader(
                  label: lang == Lang.vi ? 'CŨNG XUẤT HIỆN TRONG' : 'ALSO APPEARS IN',
                ),
                const SizedBox(height: VSSpacing.md),
                for (final e in alsoIn) ...<Widget>[
                  FigureAppearanceRow(
                    event: e,
                    lang: lang,
                    onTap: () => context.push('/su-kien/${e.id}'),
                  ),
                  const SizedBox(height: VSSpacing.sm),
                ],
              ],
              StreetReverseChip(type: StreetTargetType.person, id: figure.id),
              const SizedBox(height: VSSpacing.xl),
              // Provenance line — the era's single chronicle.
              Row(
                children: <Widget>[
                  const Icon(Icons.auto_stories,
                      size: 15, color: VSColors.gold),
                  const SizedBox(width: VSSpacing.sm),
                  Expanded(
                    child: Text(
                      section == null
                          ? source.work
                          : '${source.work} · $section',
                      style: VSType.caption.copyWith(
                        color: VSColors.inkMuted,
                        letterSpacing: VSType.track(0.1, 11),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class FigureSectionHeader extends StatelessWidget {
  const FigureSectionHeader({required this.label, super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          label,
          style: VSType.overline.copyWith(
            color: VSColors.goldBright,
            letterSpacing: VSType.track(0.34, 10),
            fontSize: 11,
          ),
        ),
        const SizedBox(width: VSSpacing.sm),
        Expanded(
          child: Container(
            height: 1,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[VSColors.goldBorder, Color(0x00C9A24B)],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class FigureAppearanceRow extends StatelessWidget {
  const FigureAppearanceRow({
    required this.event,
    required this.lang,
    required this.onTap,
    super.key,
  });

  final HistoryEvent event;
  final Lang lang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: VSSpacing.md, vertical: VSSpacing.md - 3),
        decoration: BoxDecoration(
          color: VSColors.inkPrimary.withValues(alpha: 0.03),
          borderRadius: VSRadii.cardAll,
          border: Border.all(color: VSColors.inkPrimary.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    event.year.display.resolve(lang),
                    style: VSType.caption.copyWith(
                      color: VSColors.gold,
                      fontWeight: FontWeight.w500,
                      letterSpacing: VSType.track(0.14, 11),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    event.title.resolve(lang),
                    style: VSType.cardTitle.copyWith(fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: VSSpacing.sm),
            const Icon(Icons.arrow_forward, size: 16, color: VSColors.goldBright),
          ],
        ),
      ),
    );
  }
}

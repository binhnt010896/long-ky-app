import 'package:experience/experience.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import 'app_router.dart';
import 'screens/splash/splash_gate.dart';
import 'state/firestore_content_sync.dart';
import 'state/providers.dart';
import 'state/reminder_service.dart';
import 'state/text_size_store.dart';
import 'state/unlock_store.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/max_width_frame.dart';

/// Root of the Việt Sử app.
///
/// Resolves the [ExperienceTier] once and threads it to the whole tree via
/// [ExperienceScope] — the single axis screens branch on. Themed with the
/// founding-era palette by default; per-era screens recolour from content.
class VietSuApp extends ConsumerWidget {
  const VietSuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(tierProvider);
    // Keeps `lang` / `content_version` on every event — see providers.dart.
    // Before the observer below, so the first screen view carries them too.
    ref.watch(telemetryCommonPropertiesProvider);
    // Instantiates the screen-view listener for the app's lifetime; also
    // ensures a router exists before we read it below.
    ref.watch(routeTelemetryObserverProvider);
    // Records which pages the reader has opened (lights up the street map).
    ref.watch(visitRecorderProvider);
    // Loads the unlock game early, so pages opened before it existed are
    // carried over before anything new is visited.
    ref.watch(unlockProvider);
    // Keeps the opt-in daily reminder in step (does nothing until it is on).
    ref.watch(reminderSyncProvider);
    // Instantiates the Firestore live-content listener (Cycle K5/K6) for the
    // app's lifetime. Safe even before Firestore is enabled for the project
    // or the app is offline — see FirestoreContentSource's doc comment.
    ref.watch(firestoreContentSyncProvider);

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    return ExperienceScope(
      tier: tier,
      child: MaterialApp.router(
        title: 'Long Ký',
        debugShowCheckedModeBanner: false,
        theme: VSTheme.build(era: VSEraPalette.hongBangVanLang),
        routerConfig: ref.watch(routerProvider),
        // The Long Ký brand splash overlays the app on launch, then fades.
        builder: (context, child) => _ReaderTextScale(
          child: MaxWidthFrame(
            child: AppUpdateGate(
              child: SplashGate(child: child ?? const SizedBox.shrink()),
            ),
          ),
        ),
      ),
    );
  }
}

/// Applies the reader's text size on top of the phone's own setting, held to
/// [kMaxTextScale] so the largest accessibility sizes enlarge the app without
/// breaking its chrome.
class _ReaderTextScale extends ConsumerWidget {
  const _ReaderTextScale({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mq = MediaQuery.of(context);
    final scale = effectiveTextScale(
        mq.textScaler.scale(100) / 100, ref.watch(textSizeProvider));
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(scale)),
      child: child,
    );
  }
}

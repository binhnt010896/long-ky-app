import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../state/app_update.dart';
import '../state/providers.dart';
import '../telemetry/telemetry.dart';
import 'pressable.dart';

/// Wraps the app and applies the published update policy: a full-screen block
/// for a build that may no longer open, or a reminder the reader can put off.
///
/// It lives in `MaterialApp.router`'s `builder`, above the Navigator, so no
/// route can cover the block.
class AppUpdateGate extends ConsumerStatefulWidget {
  const AppUpdateGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends ConsumerState<AppUpdateGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(ref.read(appUpdateProvider.notifier).check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(appUpdateProvider.notifier).onResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppUpdateStatus>(appUpdateProvider, (previous, next) {
      if (next.level != AppUpdateLevel.none && previous?.level != next.level) {
        _logPrompt(ref, next.level, 'shown');
      }
    });
    final level = ref.watch(appUpdateProvider).level;
    final blocked = level == AppUpdateLevel.required;
    // The reminder waits for the splash and the first-run tour to finish.
    final remind = level == AppUpdateLevel.available &&
        ref.watch(splashDoneProvider) &&
        ref.watch(homeTourSeenProvider);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ExcludeFocus(excluding: blocked, child: widget.child),
        if (remind)
          const Positioned(left: 0, right: 0, bottom: 0, child: AppUpdateReminder()),
        if (blocked)
          const Positioned.fill(child: BlockSemantics(child: AppUpdateRequiredView())),
      ],
    );
  }
}

void _logPrompt(WidgetRef ref, AppUpdateLevel level, String action) {
  unawaited(ref.read(telemetryProvider).event('app_update_prompt',
      <String, Object>{'level': level.name, 'action': action}));
}

/// Opens this phone's store page; false when nothing could open it.
Future<bool> _openStore(WidgetRef ref) async {
  final uri = storeUriFor(ref.read(appUpdatePlatformProvider));
  if (uri == null) return false;
  try {
    return await ref.read(urlOpenerProvider)(uri);
  } catch (_) {
    return false;
  }
}

String _storeFailedText(bool en) => en
    ? 'Couldn’t open the store. Search for “Long Ký” there to update.'
    : 'Chưa mở được cửa hàng ứng dụng. Hãy tìm “Long Ký” để cập nhật.';

/// The full-screen block. Its only way forward is the store.
class AppUpdateRequiredView extends ConsumerStatefulWidget {
  const AppUpdateRequiredView({super.key});

  @override
  ConsumerState<AppUpdateRequiredView> createState() =>
      _AppUpdateRequiredViewState();
}

class _AppUpdateRequiredViewState extends ConsumerState<AppUpdateRequiredView> {
  bool _openFailed = false;

  Future<void> _update() async {
    _logPrompt(ref, AppUpdateLevel.required, 'update');
    final opened = await _openStore(ref);
    if (mounted) setState(() => _openFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final en = ref.watch(langProvider) == Lang.en;
    return Material(
      key: const ValueKey<String>('app-update-required'),
      color: VSColors.lacquerVoid,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(VSSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/brand/long-ky-logo.png',
                    width: 96,
                    height: 96,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: VSSpacing.xl),
                Text(
                  en ? 'Please update Long Ký' : 'Hãy cập nhật Long Ký',
                  textAlign: TextAlign.center,
                  style: VSType.headline,
                ),
                const SizedBox(height: VSSpacing.sm),
                Text(
                  en
                      ? 'This version is no longer supported. Update the app to keep reading.'
                      : 'Phiên bản này không còn được hỗ trợ. Hãy cập nhật ứng dụng để tiếp tục đọc.',
                  textAlign: TextAlign.center,
                  style: VSType.body,
                ),
                const SizedBox(height: VSSpacing.xl),
                _UpdateButton(
                  key: const ValueKey<String>('app-update-store'),
                  label: en ? 'Update now' : 'Cập nhật ngay',
                  onTap: _update,
                ),
                if (_openFailed) ...<Widget>[
                  const SizedBox(height: VSSpacing.md),
                  Text(
                    _storeFailedText(en),
                    key: const ValueKey<String>('app-update-store-failed'),
                    textAlign: TextAlign.center,
                    style: VSType.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The reminder card along the bottom of the screen.
class AppUpdateReminder extends ConsumerStatefulWidget {
  const AppUpdateReminder({super.key});

  @override
  ConsumerState<AppUpdateReminder> createState() => _AppUpdateReminderState();
}

class _AppUpdateReminderState extends ConsumerState<AppUpdateReminder> {
  bool _openFailed = false;

  Future<void> _update() async {
    _logPrompt(ref, AppUpdateLevel.available, 'update');
    final opened = await _openStore(ref);
    if (!mounted) return;
    if (opened) {
      await ref.read(appUpdateProvider.notifier).dismiss();
    } else {
      setState(() => _openFailed = true);
    }
  }

  void _later() {
    _logPrompt(ref, AppUpdateLevel.available, 'later');
    unawaited(ref.read(appUpdateProvider.notifier).dismiss());
  }

  @override
  Widget build(BuildContext context) {
    final en = ref.watch(langProvider) == Lang.en;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(VSSpacing.md),
        child: Material(
          key: const ValueKey<String>('app-update-reminder'),
          color: VSColors.lacquerVoid,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: VSColors.goldBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(VSSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  en ? 'A new version is available' : 'Đã có phiên bản mới',
                  style: VSType.cardTitle,
                ),
                const SizedBox(height: VSSpacing.xs),
                Text(
                  _openFailed
                      ? _storeFailedText(en)
                      : (en
                          ? 'Update Long Ký for the latest improvements.'
                          : 'Cập nhật Long Ký để dùng những cải tiến mới nhất.'),
                  style: VSType.bodySmall,
                ),
                const SizedBox(height: VSSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: VSSpacing.md,
                    children: <Widget>[
                      Pressable(
                        key: const ValueKey<String>('app-update-later'),
                        minSize: kMinTapTarget,
                        onTap: _later,
                        child:
                            Text(en ? 'Later' : 'Để sau', style: VSType.label),
                      ),
                      _UpdateButton(
                        key: const ValueKey<String>('app-update-store'),
                        label: en ? 'Update' : 'Cập nhật',
                        onTap: _update,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpdateButton extends StatelessWidget {
  const _UpdateButton({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(
            horizontal: VSSpacing.xl, vertical: VSSpacing.sm),
        decoration: BoxDecoration(
          borderRadius: VSRadii.pillAll,
          border: Border.all(color: VSColors.gold.withValues(alpha: 0.6)),
          color: VSColors.goldWash,
        ),
        // Sized to its label, so the reminder's two buttons share a row.
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: VSType.label.copyWith(
              color: VSColors.inkPrimary,
              letterSpacing: VSType.track(0.1, 14),
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

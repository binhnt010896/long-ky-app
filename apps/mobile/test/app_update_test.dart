import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:viet_su/state/app_update.dart';
import 'package:viet_su/state/providers.dart';
import 'package:viet_su/widgets/app_update_gate.dart';

class _MemoryStore implements AppUpdateStore {
  int dismissed = 0;

  @override
  Future<int> dismissedBuild() async => dismissed;

  @override
  Future<void> saveDismissedBuild(int build) async => dismissed = build;
}

const AppUpdateStatus _required =
    AppUpdateStatus(AppUpdateLevel.required, latestBuild: 20);
const AppUpdateStatus _available =
    AppUpdateStatus(AppUpdateLevel.available, latestBuild: 20);

const Key _blockKey = ValueKey<String>('app-update-required');
const Key _reminderKey = ValueKey<String>('app-update-reminder');
const Key _storeKey = ValueKey<String>('app-update-store');
const Key _laterKey = ValueKey<String>('app-update-later');

Future<void> _pumpGate(
  WidgetTester tester, {
  required AppUpdateStatus? status,
  _MemoryStore? store,
  bool splashDone = true,
  bool tourSeen = true,
  String platform = 'android',
  Future<bool> Function(Uri)? opener,
  VoidCallback? onAppTap,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      appUpdateCheckerProvider.overrideWithValue(() async => status),
      appUpdateStoreProvider.overrideWithValue(store ?? _MemoryStore()),
      appUpdatePlatformProvider.overrideWithValue(platform),
      splashDoneProvider.overrideWith((ref) => splashDone),
      homeTourSeenProvider.overrideWith((ref) => tourSeen),
      urlOpenerProvider.overrideWithValue(opener ?? (uri) async => true),
    ],
    child: MaterialApp(
      theme: VSTheme.build(),
      builder: (context, child) => AppUpdateGate(child: child!),
      home: Scaffold(
        body: Center(
          child: TextButton(
            onPressed: onAppTap ?? () {},
            child: const Text('the app'),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  group('the policy', () {
    const policy = AppUpdatePolicy(minBuild: 18, latestBuild: 20);

    test('blocks below the minimum, reminds below the latest', () {
      expect(policy.statusFor(17).level, AppUpdateLevel.required);
      expect(policy.statusFor(18).level, AppUpdateLevel.available);
      expect(policy.statusFor(19).level, AppUpdateLevel.available);
      expect(policy.statusFor(20).level, AppUpdateLevel.none);
      expect(policy.statusFor(21).level, AppUpdateLevel.none);
    });

    test('reads each platform from the published file', () {
      const body = '{"ios":{"minBuild":3,"latestBuild":4},'
          '"android":{"minBuild":18,"latestBuild":20}}';
      expect(AppUpdatePolicy.parse(body, 'ios')!.minBuild, 3);
      expect(AppUpdatePolicy.parse(body, 'android')!.latestBuild, 20);
    });

    test('the file in the repo starts out blocking nobody', () {
      final body = File('../../tool/app-update.json').readAsStringSync();
      for (final platform in <String>['ios', 'android']) {
        final parsed = AppUpdatePolicy.parse(body, platform)!;
        expect(parsed.statusFor(1).level, AppUpdateLevel.none);
      }
    });

    for (final body in <String>[
      'not json',
      '[]',
      '{}',
      '{"android":7}',
      '{"android":{"minBuild":"18","latestBuild":20}}',
      '{"android":{"latestBuild":20}}',
    ]) {
      test('ignores a malformed file: $body', () {
        expect(AppUpdatePolicy.parse(body, 'android'), isNull);
      });
    }

    test('each platform goes to its own store', () {
      expect(storeUriFor('ios'), kAppStoreUri);
      expect(storeUriFor('android'), kPlayStoreUri);
      expect(storeUriFor(null), isNull);
    });
  });

  group('the controller', () {
    test('a failed check at launch leaves the app open', () async {
      final controller =
          AppUpdateController(() async => null, _MemoryStore());
      addTearDown(controller.dispose);
      await controller.check();
      expect(controller.state.level, AppUpdateLevel.none);

      final throwing = AppUpdateController(
          () async => throw const SocketException('offline'), _MemoryStore());
      addTearDown(throwing.dispose);
      await throwing.check();
      expect(throwing.state.level, AppUpdateLevel.none);
    });

    test('a failed recheck keeps the block; a lowered minimum lifts it',
        () async {
      AppUpdateStatus? next = _required;
      final controller =
          AppUpdateController(() async => next, _MemoryStore());
      addTearDown(controller.dispose);
      final start = DateTime(2026, 11, 18, 9);
      await controller.check(now: start);
      expect(controller.state.level, AppUpdateLevel.required);

      next = null;
      await controller.onResumed(now: start.add(const Duration(minutes: 1)));
      expect(controller.state.level, AppUpdateLevel.required);

      next = AppUpdateStatus.none;
      await controller.onResumed(now: start.add(const Duration(minutes: 2)));
      expect(controller.state.level, AppUpdateLevel.none);
    });

    test('coming back checks at most every half hour', () async {
      var checks = 0;
      final controller = AppUpdateController(() async {
        checks++;
        return AppUpdateStatus.none;
      }, _MemoryStore());
      addTearDown(controller.dispose);
      final start = DateTime(2026, 11, 18, 9);
      await controller.check(now: start);
      await controller.onResumed(now: start.add(const Duration(minutes: 29)));
      expect(checks, 1);
      await controller.onResumed(now: start.add(kAppUpdateCheckEvery));
      expect(checks, 2);
    });

    test('a reminder put off returns only for a newer build', () async {
      var next = _available;
      final store = _MemoryStore();
      final controller = AppUpdateController(() async => next, store);
      addTearDown(controller.dispose);
      await controller.check();
      await controller.dismiss();
      expect(store.dismissed, 20);
      await controller.check();
      expect(controller.state.level, AppUpdateLevel.none);

      next = const AppUpdateStatus(AppUpdateLevel.available, latestBuild: 21);
      await controller.check();
      expect(controller.state.level, AppUpdateLevel.available);
    });

    test('putting off a reminder never excuses a block', () async {
      final store = _MemoryStore()..dismissed = 99;
      final controller = AppUpdateController(() async => _required, store);
      addTearDown(controller.dispose);
      await controller.check();
      expect(controller.state.level, AppUpdateLevel.required);
    });
  });

  test('the put-off build survives a relaunch', () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('app_update_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async =>
        call.method == 'getApplicationSupportDirectory' ? dir.path : null);
    addTearDown(() =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    expect(await FileAppUpdateStore().dismissedBuild(), 0);
    await FileAppUpdateStore().saveDismissedBuild(20);
    expect(await FileAppUpdateStore().dismissedBuild(), 20);
  });

  group('the gate', () {
    testWidgets('shows nothing when the check fails', (tester) async {
      await _pumpGate(tester, status: null);
      expect(find.byKey(_blockKey), findsNothing);
      expect(find.byKey(_reminderKey), findsNothing);
      expect(find.text('the app'), findsOneWidget);
    });

    testWidgets('a block covers the app and offers no way past it',
        (tester) async {
      var appTaps = 0;
      await _pumpGate(tester, status: _required, onAppTap: () => appTaps++);
      expect(find.byKey(_blockKey), findsOneWidget);
      expect(find.byKey(_laterKey), findsNothing);

      await tester.tapAt(tester.getCenter(find.text('the app')));
      await tester.pump();
      expect(appTaps, 0);
    });

    testWidgets('a block shows even before the splash has finished',
        (tester) async {
      await _pumpGate(tester, status: _required, splashDone: false);
      expect(find.byKey(_blockKey), findsOneWidget);
    });

    for (final (platform, store) in <(String, Uri)>[
      ('android', kPlayStoreUri),
      ('ios', kAppStoreUri),
    ]) {
      testWidgets('the update button opens the $platform store', (tester) async {
        final opened = <Uri>[];
        await _pumpGate(tester, status: _required, platform: platform,
            opener: (uri) async {
          opened.add(uri);
          return true;
        });
        await tester.tap(find.byKey(_storeKey));
        await tester.pump();
        expect(opened, <Uri>[store]);
      });
    }

    testWidgets('says so when the store can not be opened', (tester) async {
      await _pumpGate(tester,
          status: _required, opener: (uri) async => throw Exception('no store'));
      await tester.tap(find.byKey(_storeKey));
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('app-update-store-failed')),
          findsOneWidget);
      expect(find.byKey(_blockKey), findsOneWidget);
    });

    testWidgets('the block fits a small phone at the largest text size',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpGate(tester, status: _required);
      expect(tester.takeException(), isNull);
      expect(find.byKey(_storeKey), findsOneWidget);
    });

    testWidgets('the reminder waits for the splash', (tester) async {
      await _pumpGate(tester, status: _available, splashDone: false);
      expect(find.byKey(_reminderKey), findsNothing);
    });

    testWidgets('the reminder waits for the first-run tour', (tester) async {
      await _pumpGate(tester, status: _available, tourSeen: false);
      expect(find.byKey(_reminderKey), findsNothing);
    });

    testWidgets('Later closes the reminder and leaves the app usable',
        (tester) async {
      var appTaps = 0;
      final store = _MemoryStore();
      await _pumpGate(tester,
          status: _available, store: store, onAppTap: () => appTaps++);
      expect(find.byKey(_reminderKey), findsOneWidget);

      await tester.tap(find.text('the app'));
      expect(appTaps, 1);

      await tester.tap(find.byKey(_laterKey));
      await tester.pump();
      expect(find.byKey(_reminderKey), findsNothing);
      expect(store.dismissed, 20);
    });

    testWidgets('updating from the reminder closes it', (tester) async {
      final opened = <Uri>[];
      await _pumpGate(tester, status: _available, opener: (uri) async {
        opened.add(uri);
        return true;
      });
      await tester.tap(find.byKey(_storeKey));
      await tester.pump();
      await tester.pump();
      expect(opened, <Uri>[kPlayStoreUri]);
      expect(find.byKey(_reminderKey), findsNothing);
    });

    testWidgets('the reminder stays when the store can not be opened',
        (tester) async {
      await _pumpGate(tester, status: _available, opener: (uri) async => false);
      await tester.tap(find.byKey(_storeKey));
      await tester.pump();
      expect(find.byKey(_reminderKey), findsOneWidget);
    });
  });
}

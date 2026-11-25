import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../theme/content_assets.dart';

/// Which builds may still open, per platform — see `tool/app-update.json` and
/// `tool/publish_app_update.sh`. Nothing published here means no prompt at all.
String get kAppUpdateUrl => '$kContentMediaBase/app/update.json';

final Uri kAppStoreUri = Uri.parse('https://apps.apple.com/app/id6821866573');
final Uri kPlayStoreUri =
    Uri.parse('https://play.google.com/store/apps/details?id=app.longky');

/// How long after the last check a return to the foreground checks again.
const Duration kAppUpdateCheckEvery = Duration(minutes: 30);

enum AppUpdateLevel {
  /// Up to date, or the check could not say otherwise.
  none,

  /// A newer build exists: a reminder the reader can put off.
  available,

  /// This build may no longer open.
  required,
}

/// The outcome of comparing this build with the published policy.
class AppUpdateStatus {
  const AppUpdateStatus(this.level, {this.latestBuild = 0});

  static const AppUpdateStatus none = AppUpdateStatus(AppUpdateLevel.none);

  final AppUpdateLevel level;

  /// The newest build published; a dismissed reminder stays away until this
  /// rises.
  final int latestBuild;
}

/// One platform's entry in the published file.
class AppUpdatePolicy {
  const AppUpdatePolicy({required this.minBuild, required this.latestBuild});

  /// Builds below this are blocked.
  final int minBuild;

  /// Builds below this get the reminder.
  final int latestBuild;

  /// Reads [platform]'s entry from the file's [body]. Null for anything
  /// malformed, so a bad publish can never lock readers out.
  static AppUpdatePolicy? parse(String body, String platform) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final entry = decoded[platform];
      if (entry is! Map<String, dynamic>) return null;
      final minBuild = entry['minBuild'];
      final latestBuild = entry['latestBuild'];
      if (minBuild is! int || latestBuild is! int) return null;
      return AppUpdatePolicy(minBuild: minBuild, latestBuild: latestBuild);
    } on FormatException {
      return null;
    }
  }

  AppUpdateStatus statusFor(int build) {
    if (build < minBuild) {
      return AppUpdateStatus(AppUpdateLevel.required, latestBuild: latestBuild);
    }
    if (build < latestBuild) {
      return AppUpdateStatus(AppUpdateLevel.available, latestBuild: latestBuild);
    }
    return AppUpdateStatus.none;
  }
}

/// The key of this platform's entry; null where no store update applies.
String? appUpdatePlatform() {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
}

/// The store page for [platform].
Uri? storeUriFor(String? platform) => switch (platform) {
      'ios' => kAppStoreUri,
      'android' => kPlayStoreUri,
      _ => null,
    };

/// Compares this build with the published policy. Null when it can't tell.
Future<AppUpdateStatus?> checkAppUpdate() async {
  final platform = appUpdatePlatform();
  if (platform == null) return null;
  final build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  if (build == null) return null;
  final response = await http
      .get(Uri.parse(kAppUpdateUrl))
      .timeout(const Duration(seconds: 3));
  if (response.statusCode != 200) return null;
  return AppUpdatePolicy.parse(response.body, platform)?.statusFor(build);
}

/// Remembers the newest build whose reminder the reader put off.
abstract class AppUpdateStore {
  Future<int> dismissedBuild();
  Future<void> saveDismissedBuild(int build);
}

class FileAppUpdateStore implements AppUpdateStore {
  int? _cached;

  static Future<File?> _storeFile() async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/app_update.json');
  }

  @override
  Future<int> dismissedBuild() async {
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final file = await _storeFile();
      if (file == null || !file.existsSync()) return _cached = 0;
      final raw = jsonDecode(await file.readAsString());
      final build = raw is Map<String, dynamic> ? raw['dismissedBuild'] : null;
      return _cached = build is int ? build : 0;
    } catch (_) {
      // Unreadable file: at worst the reminder shows once more.
      return _cached = 0;
    }
  }

  @override
  Future<void> saveDismissedBuild(int build) async {
    _cached = build;
    try {
      final file = await _storeFile();
      if (file != null) {
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(
            jsonEncode(<String, dynamic>{'dismissedBuild': build}));
        await tmp.rename(file.path);
      }
    } catch (_) {
      // The in-memory copy still holds for this session.
    }
  }
}

/// Runs the checks and holds what the app should show.
///
/// A check that fails changes nothing: at launch the app simply opens, so an
/// offline reader is never locked out, and a block already on screen stays
/// until a successful check lifts it.
class AppUpdateController extends StateNotifier<AppUpdateStatus> {
  AppUpdateController(this._check, this._store) : super(AppUpdateStatus.none);

  final Future<AppUpdateStatus?> Function() _check;
  final AppUpdateStore _store;

  bool _busy = false;
  DateTime? _lastCheck;

  Future<void> check({DateTime? now}) async {
    if (_busy) return;
    _busy = true;
    _lastCheck = now ?? DateTime.now();
    try {
      final result = await _check();
      if (result == null) return;
      final dismissed = result.level == AppUpdateLevel.available &&
          result.latestBuild <= await _store.dismissedBuild();
      if (mounted) state = dismissed ? AppUpdateStatus.none : result;
    } catch (_) {
      // Same as a failed check: keep what's showing.
    } finally {
      _busy = false;
    }
  }

  /// Back in the foreground: checks again when due, and always while blocked,
  /// so lowering the minimum frees a reader without a restart.
  Future<void> onResumed({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final last = _lastCheck;
    if (state.level == AppUpdateLevel.required ||
        last == null ||
        at.difference(last) >= kAppUpdateCheckEvery) {
      await check(now: at);
    }
  }

  /// Puts the reminder off until a newer build is published.
  Future<void> dismiss() async {
    if (state.level != AppUpdateLevel.available) return;
    final build = state.latestBuild;
    state = AppUpdateStatus.none;
    await _store.saveDismissedBuild(build);
  }
}

/// A seam so tests never touch the network or the platform.
final appUpdateCheckerProvider =
    Provider<Future<AppUpdateStatus?> Function()>((ref) => checkAppUpdate);

/// This phone's platform key; a seam so tests can pick a store.
final appUpdatePlatformProvider = Provider<String?>((ref) => appUpdatePlatform());

final appUpdateStoreProvider =
    Provider<AppUpdateStore>((ref) => FileAppUpdateStore());

final appUpdateProvider =
    StateNotifierProvider<AppUpdateController, AppUpdateStatus>(
  (ref) => AppUpdateController(
    ref.watch(appUpdateCheckerProvider),
    ref.watch(appUpdateStoreProvider),
  ),
);

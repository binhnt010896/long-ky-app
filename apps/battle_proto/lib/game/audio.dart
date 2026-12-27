import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every sound effect; each is a file of that name in assets/audio, brought to
/// one loudness by docs/battle/sound/level_sfx.py.
enum Sfx {
  slash,
  clash,
  spear,
  crit,
  spirit,
  hooves,
  ultimate,
  heal,
  shield,
  morale,
  bind,
  defeat,
  tide,
  stakes,
  win,
  lose,
  click,
}

/// Battle music and sound effects, with their volume settings (kept between
/// sessions). Browsers only allow sound after the first click or tap, so
/// nothing plays there until [unlock].
class GameAudio extends ChangeNotifier {
  static const _track = 'battle.m4a';

  /// Volume of the music at 100%. Held down so that effects stay on top of it
  /// even when both sliders are at the same place.
  static const _musicCeiling = 0.45;
  static const defaultMusic = 0.6, defaultEffects = 0.9;

  /// The same effect on five units at once is heard once.
  static const _minGap = Duration(milliseconds: 220);

  /// The long ones land on a whole army, one unit after another.
  static const _longGap = Duration(milliseconds: 900);
  static const _long = {Sfx.morale, Sfx.heal, Sfx.shield, Sfx.bind};

  bool _on = true;
  double _music = defaultMusic, _effects = defaultEffects;
  bool _playing = false, _paused = false, _quiet = false;

  /// Trying to play too early would hang, not fail, and never recover.
  bool _unlocked = !kIsWeb;
  final _pools = <Sfx, AudioPool>{};
  final _last = <Sfx, DateTime>{};

  bool get on => _on;
  double get music => _music;
  double get effects => _effects;

  double get _musicVolume => _music * _musicCeiling * (_quiet ? 0.35 : 1);

  /// Reads the saved settings, then gets the effects ready in the background.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _on = p.getBool('sound.on') ?? _on;
      _music = (p.getDouble('sound.music') ?? _music).clamp(0, 1);
      _effects = (p.getDouble('sound.effects') ?? _effects).clamp(0, 1);
    } catch (e) {
      debugPrint('Sound settings not read: $e');
    }
    notifyListeners();
    unawaited(_loadEffects());
  }

  Future<void> _loadEffects() => Future.wait([
    for (final s in Sfx.values)
      FlameAudio.createPool('${s.name}.m4a', maxPlayers: 3).then<void>(
        (pool) => _pools[s] = pool,
        onError: (Object e) => debugPrint('${s.name} not loaded: $e'),
      ),
  ]);

  /// Call when a click or tap ends (phones don't count its start).
  void unlock() {
    _unlocked = true;
    unawaited(start());
  }

  Future<void> start() async {
    if (!_unlocked || !_on || _playing || _paused) return;
    _playing = true;
    try {
      await FlameAudio.bgm.play(_track, volume: _musicVolume);
    } catch (e) {
      _playing = false;
      debugPrint('Music not started: $e');
    }
  }

  void play(Sfx sound) {
    if (!_unlocked || !_on || _effects == 0) return;
    final now = DateTime.now(), last = _last[sound];
    final gap = _long.contains(sound) ? _longGap : _minGap;
    if (last != null && now.difference(last) < gap) return;
    _last[sound] = now;
    unawaited(
      _pools[sound]
          ?.start(volume: _effects)
          .then<void>(
            (_) {},
            onError: (Object e) => debugPrint('${sound.name} not played: $e'),
          ),
    );
  }

  void setPaused(bool paused) {
    _paused = paused;
    if (!paused && !_playing) {
      unawaited(start());
    } else if (_playing) {
      unawaited(paused ? FlameAudio.bgm.pause() : FlameAudio.bgm.resume());
    }
  }

  /// Turns the music down under the result screen.
  void setQuiet(bool quiet) {
    _quiet = quiet;
    _applyMusic();
  }

  // ------------------------------------------------------------- settings

  Future<void> setOn(bool on) async {
    _on = on;
    notifyListeners();
    unawaited(_save());
    if (on) return start();
    _playing = false;
    await FlameAudio.bgm.stop();
  }

  void setMusic(double level) {
    _music = level;
    _applyMusic();
    notifyListeners();
    unawaited(_save());
  }

  void setEffects(double level) {
    _effects = level;
    notifyListeners();
    unawaited(_save());
  }

  void reset() {
    setMusic(defaultMusic);
    setEffects(defaultEffects);
    if (!_on) unawaited(setOn(true));
  }

  void _applyMusic() {
    if (_playing) {
      unawaited(FlameAudio.bgm.audioPlayer.setVolume(_musicVolume));
    }
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('sound.on', _on);
      await p.setDouble('sound.music', _music);
      await p.setDouble('sound.effects', _effects);
    } catch (e) {
      debugPrint('Sound settings not saved: $e');
    }
  }
}

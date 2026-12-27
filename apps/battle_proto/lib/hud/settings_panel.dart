import 'package:flutter/material.dart';

import '../game/audio.dart';

const _panel = Color(0xF21B1724);
const _ink = Color(0xFFF5F0E6);
const _muted = Color(0xFFB3AAB8);
const _gold = Color(0xFFF2C14E);

/// Game settings. Changes apply at once and are kept for next time.
Future<void> showSettingsPanel(BuildContext context, GameAudio audio) =>
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x88000000),
      builder: (_) => _SettingsPanel(audio),
    );

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel(this.audio);
  final GameAudio audio;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0x33FFFFFF)),
      ),
      child: SizedBox(
        width: 380,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 14),
          child: ListenableBuilder(
            listenable: audio,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Cài đặt',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      icon: const Icon(Icons.close, color: _muted, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Âm thanh',
                        style: TextStyle(color: _ink, fontSize: 14),
                      ),
                    ),
                    Switch(
                      value: audio.on,
                      activeTrackColor: _gold,
                      onChanged: audio.setOn,
                    ),
                  ],
                ),
                _Level(
                  label: 'Hiệu ứng',
                  value: audio.effects,
                  enabled: audio.on,
                  onChanged: audio.setEffects,
                  // Lets the player hear the new level.
                  onDone: () => audio.play(Sfx.clash),
                ),
                _Level(
                  label: 'Nhạc nền',
                  value: audio.music,
                  enabled: audio.on,
                  onChanged: audio.setMusic,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: audio.reset,
                    child: const Text('Về mặc định'),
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

class _Level extends StatelessWidget {
  const _Level({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.onDone,
  });
  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final percent = '${(value * 100).round()}%';
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: TextStyle(color: enabled ? _ink : _muted, fontSize: 14),
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            divisions: 20,
            label: percent,
            activeColor: _gold,
            semanticFormatterCallback: (_) => '$label $percent',
            onChanged: enabled ? onChanged : null,
            onChangeEnd: (_) => onDone?.call(),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            percent,
            textAlign: TextAlign.right,
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

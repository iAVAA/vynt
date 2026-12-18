import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

/// Audio bubble rendered inside flutter_chat_ui via audioMessageBuilder.
class AudioMessageWidget extends StatefulWidget {
  final types.AudioMessage message;
  final bool isCurrentUser;

  const AudioMessageWidget({
    super.key,
    required this.message,
    required this.isCurrentUser,
  });

  @override
  State<AudioMessageWidget> createState() => _AudioMessageWidgetState();
}

class _AudioMessageWidgetState extends State<AudioMessageWidget> {
  final AudioPlayer _player = AudioPlayer();

  PlayerState _playerState = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  StreamSubscription? _stateSub;
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;

  @override
  void initState() {
    super.initState();
    _duration = widget.message.duration;

    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playerState = s);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _position = Duration.zero);
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_playerState == PlayerState.playing) {
      await _player.pause();
    } else {
      await _player.play(UrlSource(widget.message.uri));
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isMe = widget.isCurrentUser;
    final accent = isMe ? Colors.white : Theme.of(context).colorScheme.tertiary;
    final textColor = isMe
        ? Colors.white.withValues(alpha: 0.9)
        : Theme.of(context).textTheme.bodyMedium?.color ?? Colors.grey;

    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final isPlaying = _playerState == PlayerState.playing;

    return Container(
      width: 240,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          // Play / Pause button
          GestureDetector(
            onTap: _togglePlay,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: isMe ? 0.25 : 0.15),
                border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.5),
              ),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: accent,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Waveform + progress
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Static decorative waveform with progress overlay
                _WaveformBar(progress: progress, color: accent),
                const SizedBox(height: 4),
                // Time display
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isPlaying || _position > Duration.zero
                          ? _fmt(_position)
                          : _fmt(_duration),
                      style: TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '🎤',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative waveform visualization with progress fill.
class _WaveformBar extends StatelessWidget {
  final double progress; // 0..1
  final Color color;

  const _WaveformBar({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    // Pre-defined heights that look like a natural voice waveform
    const heights = [
      4, 8, 14, 10, 18, 22, 16, 24, 20, 14,
      10, 18, 22, 16, 12, 20, 18, 10, 14, 8,
      12, 18, 22, 16, 20, 14, 10, 16, 8, 4,
    ];
    final barCount = heights.length;

    return SizedBox(
      height: 26,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(barCount, (i) {
          final filled = i / barCount <= progress;
          return Container(
            width: 3,
            height: heights[i].toDouble(),
            margin: const EdgeInsets.symmetric(horizontal: 0.8),
            decoration: BoxDecoration(
              color: filled
                  ? color
                  : color.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../services/player_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import 'now_playing_screen.dart';

/// Floating "now playing" pill that sits above the tab bar.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerService>();
    final track = player.track;
    final notice = player.notice;
    if (notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || player.notice == null) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          content: Text(player.notice!),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 150),
        ));
        player.clearNotice();
      });
    }

    return AnimatedSwitcher(
      duration: VyntMotion.of(context, VyntMotion.medium),
      switchInCurve: VyntMotion.emphasized,
      transitionBuilder: (child, a) => SizeTransition(
        sizeFactor: a,
        alignment: Alignment.bottomCenter,
        child: FadeTransition(opacity: a, child: child),
      ),
      child: track == null
          ? const SizedBox(key: ValueKey('none'), width: double.infinity)
          : _Pill(key: const ValueKey('pill'), player: player),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.player});
  final PlayerService player;

  @override
  Widget build(BuildContext context) {
    final track = player.track!;
    final t = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = VyntPalette.of(context);

    return Pressable(
      scale: 0.98,
      onTap: () => Navigator.of(context).push(NowPlayingScreen.route()),
      onLongPress: player.stop,
      semanticLabel: 'Now playing ${track.title}. Tap to open the player.',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VyntRadii.md),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF2E0E3E) : Colors.white).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(VyntRadii.md),
              border: Border.all(color: palette.line, width: 0.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 6),
                  child: Row(
                    children: [
                      Hero(
                        tag: 'np-cover',
                        child: CoverArt(url: track.thumb, size: 42, radius: 8, seed: track.title),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                            Text(
                              player.source == PlaybackSource.spotify ? '${track.artist} · on Spotify' : track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: player.isPlaying ? 'Pause' : 'Play',
                        onPressed: player.loading ? null : (player.isPlaying ? player.pause : player.resume),
                        icon: player.loading
                            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : Icon(player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30),
                      ),
                    ],
                  ),
                ),
                _Progress(player: player),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.player});
  final PlayerService player;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Duration>(
      valueListenable: player.position,
      builder: (context, pos, _) {
        final total = player.duration.inMilliseconds;
        final v = total == 0 ? 0.0 : (pos.inMilliseconds / total).clamp(0.0, 1.0);
        return Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            child: Container(height: 2.5, decoration: const BoxDecoration(gradient: VyntColors.brandGradient)),
          ),
        );
      },
    );
  }
}

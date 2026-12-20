import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/music_models.dart';
import '../../../services/player_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/vinyl.dart';
import '../music/track_actions.dart';

class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  static Route<void> route() => PageRouteBuilder(
        transitionDuration: VyntMotion.slow,
        reverseTransitionDuration: VyntMotion.medium,
        pageBuilder: (_, _, _) => const NowPlayingScreen(),
        transitionsBuilder: (context, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: VyntMotion.emphasized, reverseCurve: Curves.easeInCubic);
          return SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
            child: child,
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerService>();
    final track = player.track;
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;

    if (track == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && Navigator.canPop(context)) Navigator.pop(context);
      });
      return const Scaffold();
    }

    final w = MediaQuery.sizeOf(context).width;
    final sleeve = (w - VyntSpace.page * 2) * 0.62;

    return Scaffold(
      body: Stack(
        children: [
          // Blurred cover as an ambient backdrop.
          Positioned.fill(
            child: Opacity(
              opacity: 0.35,
              child: ImageFiltered(
                imageFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.2), BlendMode.darken),
                child: CoverArt(url: track.coverSmallUrl ?? track.coverUrl, seed: track.title, radius: 0),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.55),
                    Theme.of(context).scaffoldBackgroundColor,
                  ],
                  stops: const [0.0, 0.62],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                      ),
                      const Spacer(),
                      Text(
                        player.source == PlaybackSource.spotify ? 'Playing on Spotify' : 'Preview',
                        style: t.labelMedium?.copyWith(color: muted),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'More',
                        onPressed: () => showTrackActions(context, track),
                        icon: const Icon(Icons.more_horiz_rounded),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Hero(
                    tag: 'np-cover',
                    child: VinylSleeve(track: track, size: sleeve, playing: player.isPlaying),
                  ),
                  const Spacer(),
                  Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.headlineLarge),
                  const SizedBox(height: 6),
                  Text(
                    [track.artist, if (track.album != null) track.album].join(' — '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyLarge?.copyWith(color: muted),
                  ),
                  const SizedBox(height: VyntSpace.xl),
                  _Scrubber(player: player),
                  const SizedBox(height: VyntSpace.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Back 10 seconds',
                        onPressed: () => player.seek(
                          player.position.value - const Duration(seconds: 10) < Duration.zero
                              ? Duration.zero
                              : player.position.value - const Duration(seconds: 10),
                        ),
                        icon: const Icon(Icons.replay_10_rounded, size: 30),
                      ),
                      _PlayButton(player: player),
                      IconButton(
                        tooltip: 'Share',
                        onPressed: () => showTrackActions(context, track),
                        icon: const Icon(Icons.ios_share_rounded, size: 28),
                      ),
                    ],
                  ),
                  const SizedBox(height: VyntSpace.xl),
                  TrackActionRow(track: track),
                  const SizedBox(height: VyntSpace.lg),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player});
  final PlayerService player;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: player.loading ? null : (player.isPlaying ? player.pause : player.resume),
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: VyntColors.brandGradient,
          boxShadow: [BoxShadow(color: VyntColors.magenta.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Semantics(
          button: true,
          label: player.isPlaying ? 'Pause' : 'Play',
          child: AnimatedSwitcher(
            duration: VyntMotion.fast,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: player.loading
                ? const Padding(
                    key: ValueKey('l'),
                    padding: EdgeInsets.all(26),
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                  )
                : Icon(
                    player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    key: ValueKey(player.isPlaying),
                    size: 40,
                    color: Colors.white,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Scrubber extends StatefulWidget {
  const _Scrubber({required this.player});
  final PlayerService player;

  @override
  State<_Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<_Scrubber> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final muted = VyntPalette.of(context).textMuted;
    final t = Theme.of(context).textTheme;
    return ValueListenableBuilder<Duration>(
      valueListenable: widget.player.position,
      builder: (context, pos, _) {
        final total = widget.player.duration;
        final max = total.inMilliseconds.toDouble().clamp(1.0, double.infinity);
        final value = (_drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max);
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: VyntColors.magenta,
                inactiveTrackColor: muted.withValues(alpha: 0.25),
                thumbColor: Colors.white,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              ),
              child: Slider(
                value: value,
                max: max,
                onChanged: (v) => setState(() => _drag = v),
                onChangeEnd: (v) {
                  widget.player.seek(Duration(milliseconds: v.round()));
                  setState(() => _drag = null);
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(Duration(milliseconds: value.round())), style: t.labelSmall),
                Text(formatDuration(total), style: t.labelSmall),
              ],
            ),
          ],
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/music_models.dart';
import '../../services/player_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import 'cover_art.dart';
import 'pressable.dart';
import 'vinyl.dart';

/// A track row. Tapping plays the preview; the trailing slot is for actions.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    this.index,
    this.onTap,
    this.trailing,
    this.showCover = true,
    this.subtitle,
  });

  final Track track;
  final int? index;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showCover;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final player = context.watch<PlayerService>();
    final current = player.isCurrent(track);
    final playing = current && player.isPlaying;

    return Pressable(
      scale: 0.98,
      onTap: onTap ?? () => player.toggle(track),
      semanticLabel: '${track.title} by ${track.artist}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: 7),
        child: Row(
          children: [
            if (index != null)
              SizedBox(
                width: 28,
                child: current
                    ? EqualizerBars(size: 14, active: playing)
                    : Text('$index', style: t.labelMedium?.copyWith(color: muted)),
              ),
            if (showCover) ...[
              Stack(
                alignment: Alignment.center,
                children: [
                  CoverArt(url: track.thumb, size: 52, seed: track.title),
                  if (current && index == null)
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(VyntRadii.sm),
                      ),
                      alignment: Alignment.center,
                      child: EqualizerBars(size: 18, active: playing, color: Colors.white),
                    ),
                ],
              ),
              const SizedBox(width: VyntSpace.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleMedium?.copyWith(color: current ? VyntColors.magenta : null),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (track.explicit) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(color: muted.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(3)),
                          child: Text('E', style: t.labelSmall?.copyWith(fontSize: 9, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          subtitle ?? track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

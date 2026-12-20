import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/music_catalog.dart';
import '../../../data/music_models.dart';
import '../../../data/users_repo.dart';
import '../../../services/player_service.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/track_tile.dart';
import 'artist_screen.dart';
import 'track_actions.dart';

class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key, required this.albumId, this.preview});
  final String albumId;

  /// Shown instantly while the full album loads.
  final Album? preview;

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  late Future<Album> _album = context.read<MusicCatalog>().album(widget.albumId);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final w = MediaQuery.sizeOf(context).width;

    return Scaffold(
      body: FutureBuilder<Album>(
        future: _album,
        builder: (context, snap) {
          final album = snap.data ?? widget.preview;
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                title: Text(album?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                actions: [if (snap.data != null) _SaveAlbum(album: snap.data!)],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.sm, VyntSpace.page, VyntSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          decoration: BoxDecoration(boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 30, offset: const Offset(0, 16)),
                          ]),
                          child: CoverArt(url: album?.coverUrl, size: w * 0.68, radius: VyntRadii.md, seed: album?.title ?? ''),
                        ),
                      ),
                      const SizedBox(height: VyntSpace.xl),
                      Text(album?.title ?? '', style: t.headlineLarge),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: album?.artistId == null
                            ? null
                            : () => push(context, ArtistScreen(artistId: album!.artistId!, name: album.artist)),
                        child: Text(album?.artist ?? '', style: t.titleMedium?.copyWith(color: VyntColors.magenta)),
                      ),
                      if (snap.data != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (snap.data!.releaseDate != null) '${snap.data!.releaseDate!.year}',
                            '${snap.data!.tracks.length} songs',
                            formatDuration(snap.data!.totalDuration),
                          ].join(', '),
                          style: t.bodySmall,
                        ),
                        const SizedBox(height: VyntSpace.lg),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: snap.data!.tracks.isEmpty
                                    ? null
                                    : () => context.read<PlayerService>().play(snap.data!.tracks.first),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Play preview'),
                              ),
                            ),
                            const SizedBox(width: VyntSpace.md),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: snap.data!.tracks.isEmpty
                                    ? null
                                    : () => startRoomWith(context, snap.data!.tracks.first),
                                icon: const Icon(Icons.headphones_rounded),
                                label: const Text('Listen together'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (snap.hasError)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'Couldn’t load this album',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Try again',
                    onAction: () => setState(() => _album = context.read<MusicCatalog>().album(widget.albumId)),
                  ),
                )
              else if (snap.data == null)
                const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))
              else
                SliverList.builder(
                  itemCount: snap.data!.tracks.length,
                  itemBuilder: (context, i) {
                    final track = snap.data!.tracks[i];
                    return TrackTile(
                      track: track,
                      index: i + 1,
                      showCover: false,
                      subtitle: '${track.artist} · ${formatDuration(track.duration)}',
                      trailing: IconButton(
                        tooltip: 'More',
                        icon: Icon(Icons.more_horiz_rounded, color: muted),
                        onPressed: () => showTrackActions(context, track),
                      ),
                    );
                  },
                ),
              if (snap.data?.label != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(VyntSpace.page),
                    child: Text('© ${snap.data!.label}', style: t.bodySmall),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 160)),
            ],
          );
        },
      ),
    );
  }
}

class _SaveAlbum extends StatelessWidget {
  const _SaveAlbum({required this.album});
  final Album album;

  @override
  Widget build(BuildContext context) {
    final uid = context.read<Session>().uid;
    if (uid == null) return const SizedBox.shrink();
    final users = context.read<UsersRepo>();
    return StreamBuilder<List<SavedItem>>(
      stream: users.savedItems(uid),
      builder: (context, snap) {
        final saved = snap.data?.any((s) => s.id == SavedItem.albumKey(album)) ?? false;
        return IconButton(
          tooltip: saved ? 'Remove from library' : 'Save album',
          onPressed: () {
            saved ? users.unsave(uid, SavedItem.albumKey(album)) : users.saveAlbum(uid, album);
            showToast(context, saved ? 'Removed from your library' : 'Album saved to your library');
          },
          icon: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: saved ? VyntColors.magenta : null),
        );
      },
    );
  }
}

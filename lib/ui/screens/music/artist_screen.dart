import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/music_catalog.dart';
import '../../../data/music_models.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../../widgets/track_tile.dart';
import 'album_screen.dart';
import 'track_actions.dart';

class ArtistScreen extends StatefulWidget {
  const ArtistScreen({super.key, required this.artistId, required this.name});
  final String artistId;
  final String name;

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  late final MusicCatalog _catalog = context.read<MusicCatalog>();
  late final Future<Artist> _artist = _catalog.artist(widget.artistId);
  late final Future<List<Track>> _top = _catalog.artistTopTracks(widget.artistId);
  late final Future<List<Album>> _albums = _catalog.artistAlbums(widget.artistId);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final w = MediaQuery.sizeOf(context).width;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: w * 0.85,
            flexibleSpace: FutureBuilder<Artist>(
              future: _artist,
              builder: (context, snap) => FlexibleSpaceBar(
                titlePadding: const EdgeInsetsDirectional.only(start: VyntSpace.page, bottom: 16, end: 60),
                title: Text(widget.name, style: t.headlineMedium?.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                stretchModes: const [StretchMode.zoomBackground],
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArt(url: snap.data?.pictureUrl, radius: 0, seed: widget.name),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xCC12041A)],
                          stops: [0.45, 1],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<Artist>(
              future: _artist,
              builder: (context, snap) => snap.data?.fans == null
                  ? const SizedBox(height: VyntSpace.md)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.lg, VyntSpace.page, 0),
                      child: Text('${compactCount(snap.data!.fans!)} fans', style: t.bodyMedium?.copyWith(color: muted)),
                    ),
            ),
          ),
          const SliverToBoxAdapter(child: SectionHeader('Popular')),
          FutureBuilder<List<Track>>(
            future: _top,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())));
              }
              final tracks = snap.data!;
              return SliverList.builder(
                itemCount: tracks.length,
                itemBuilder: (context, i) => TrackTile(
                  track: tracks[i],
                  trailing: IconButton(
                    tooltip: 'More',
                    icon: Icon(Icons.more_horiz_rounded, color: muted),
                    onPressed: () => showTrackActions(context, tracks[i]),
                  ),
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SectionHeader('Albums')),
          SliverToBoxAdapter(
            child: FutureBuilder<List<Album>>(
              future: _albums,
              builder: (context, snap) => AlbumShelf(albums: snap.data),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 160)),
        ],
      ),
    );
  }
}

/// Horizontal row of album covers.
class AlbumShelf extends StatelessWidget {
  const AlbumShelf({super.key, required this.albums, this.size = 148});
  final List<Album>? albums;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final list = albums;
    return SizedBox(
      height: size + 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
        itemCount: list?.length ?? 5,
        separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.md),
        itemBuilder: (context, i) {
          if (list == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: size, height: size, radius: VyntRadii.sm),
                const SizedBox(height: 8),
                Skeleton(width: size * 0.7),
              ],
            );
          }
          final a = list[i];
          return Pressable(
            onTap: () => push(context, AlbumScreen(albumId: a.id, preview: a)),
            semanticLabel: '${a.title} by ${a.artist}',
            child: SizedBox(
              width: size,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoverArt(url: a.coverSmallUrl ?? a.coverUrl, size: size, seed: a.title),
                  const SizedBox(height: 8),
                  Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                  Text(
                    a.releaseDate != null ? '${a.releaseDate!.year}' : a.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

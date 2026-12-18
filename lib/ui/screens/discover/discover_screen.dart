import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/music_catalog.dart';
import '../../../data/music_models.dart';
import '../../../data/users_repo.dart';
import '../../../state/feed_controller.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../../widgets/track_tile.dart';
import '../music/album_screen.dart';
import '../music/artist_screen.dart';
import '../music/track_actions.dart';
import '../profile/profile_screen.dart';
import '../shell/home_shell.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';

  late final MusicCatalog _catalog = context.read<MusicCatalog>();
  late Future<List<Track>> _top = _catalog.topTracks(limit: 10);
  late Future<List<Album>> _albums = _catalog.topAlbums();
  late Future<List<Artist>> _artists = _catalog.topArtists();
  late Future<List<AppUser>> _people = context.read<UsersRepo>().newest(limit: 20);

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _top = _catalog.topTracks(limit: 10);
      _albums = _catalog.topAlbums();
      _artists = _catalog.topArtists();
      _people = context.read<UsersRepo>().newest(limit: 20);
    });
    await _top.catchError((_) => <Track>[]);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: () => _focus.unfocus(),
      child: CustomScrollView(
        controller: TabScroll.of(context, 1),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 64,
            titleSpacing: VyntSpace.page,
            title: Text('Discover', style: t.headlineLarge),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(64),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md),
                child: TextField(
                  controller: _q,
                  focusNode: _focus,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v.trim()));
                  },
                  decoration: InputDecoration(
                    hintText: 'Songs, albums, artists or people',
                    prefixIcon: const Icon(Icons.search_rounded),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    suffixIcon: _q.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _q.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            SliverToBoxAdapter(child: _SearchResults(key: ValueKey(_query), query: _query))
          else ...[
            const SliverToBoxAdapter(child: SectionHeader('People on Vynt')),
            SliverToBoxAdapter(child: _PeopleRow(future: _people)),
            const SliverToBoxAdapter(child: SectionHeader('Top songs today')),
            FutureBuilder<List<Track>>(
              future: _top,
              builder: (context, snap) {
                if (snap.hasError) {
                  return SliverToBoxAdapter(
                    child: EmptyState(
                      compact: true,
                      icon: Icons.wifi_off_rounded,
                      title: 'Charts didn’t load',
                      message: 'Check your connection and try again.',
                      actionLabel: 'Try again',
                      onAction: _reload,
                    ),
                  );
                }
                if (!snap.hasData) return const SliverToBoxAdapter(child: _ListSkeleton());
                final list = snap.data!;
                return SliverList.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) => TrackTile(
                    track: list[i],
                    index: i + 1,
                    trailing: IconButton(
                      tooltip: 'More',
                      icon: Icon(Icons.more_horiz_rounded, color: VyntPalette.of(context).textMuted),
                      onPressed: () => showTrackActions(context, list[i]),
                    ),
                  ),
                );
              },
            ),
            const SliverToBoxAdapter(child: SectionHeader('Albums everyone’s playing')),
            SliverToBoxAdapter(
              child: FutureBuilder<List<Album>>(
                future: _albums,
                builder: (context, snap) => AlbumShelf(albums: snap.hasError ? const [] : snap.data, size: 160),
              ),
            ),
            const SliverToBoxAdapter(child: SectionHeader('Artists')),
            SliverToBoxAdapter(
              child: FutureBuilder<List<Artist>>(
                future: _artists,
                builder: (context, snap) => _ArtistRow(artists: snap.hasError ? const [] : snap.data),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 180)),
          ],
        ],
      ),
    );
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        5,
        (_) => const Padding(
          padding: EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: 8),
          child: Row(children: [
            Skeleton(width: 52, height: 52),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 160), SizedBox(height: 6), Skeleton(width: 90, height: 10)])),
          ]),
        ),
      ),
    );
  }
}

class _ArtistRow extends StatelessWidget {
  const _ArtistRow({required this.artists});
  final List<Artist>? artists;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final list = artists;
    return SizedBox(
      height: 140,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
        itemCount: list?.length ?? 6,
        separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.lg),
        itemBuilder: (context, i) {
          if (list == null) return const Skeleton(width: 96, height: 96, circle: true);
          final a = list[i];
          return Pressable(
            onTap: () => push(context, ArtistScreen(artistId: a.id, name: a.name)),
            semanticLabel: a.name,
            child: SizedBox(
              width: 96,
              child: Column(
                children: [
                  CoverArt(url: a.pictureUrl, size: 96, circle: true, seed: a.name),
                  const SizedBox(height: 8),
                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall, textAlign: TextAlign.center),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PeopleRow extends StatelessWidget {
  const _PeopleRow({required this.future});
  final Future<List<AppUser>> future;

  @override
  Widget build(BuildContext context) {
    final me = context.select<Session, String?>((s) => s.uid);
    final following = context.select<FeedController, List<String>>((f) => f.following);
    return FutureBuilder<List<AppUser>>(
      future: future,
      builder: (context, snap) {
        final people = (snap.data ?? const <AppUser>[])
            .where((u) => u.uid != me && !u.needsSetup)
            .toList()
          ..sort((a, b) => (following.contains(a.uid) ? 1 : 0).compareTo(following.contains(b.uid) ? 1 : 0));
        if (snap.hasData && people.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: VyntSpace.page),
            child: Text('You’re early. Invite friends and they’ll show up here.'),
          );
        }
        return SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
            itemCount: snap.hasData ? people.length : 4,
            separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.md),
            itemBuilder: (context, i) {
              if (!snap.hasData) return const Skeleton(width: 128, height: 160, radius: VyntRadii.md);
              return PersonCard(user: people[i]);
            },
          ),
        );
      },
    );
  }
}

class PersonCard extends StatelessWidget {
  const PersonCard({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final palette = VyntPalette.of(context);
    return Pressable(
      onTap: () => push(context, ProfileScreen(uid: user.uid)),
      semanticLabel: user.displayName,
      child: Container(
        width: 128,
        padding: const EdgeInsets.all(VyntSpace.md),
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(VyntRadii.md),
          border: Border.all(color: palette.line),
        ),
        child: Column(
          children: [
            Avatar(user: user, size: 56, showLive: true),
            const SizedBox(height: 8),
            Text(user.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
            Text(user.handle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall),
            const Spacer(),
            FollowButton(uid: user.uid, compact: true),
          ],
        ),
      ),
    );
  }
}

enum _Kind { songs, albums, artists, people }

class _SearchResults extends StatefulWidget {
  const _SearchResults({super.key, required this.query});
  final String query;

  @override
  State<_SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<_SearchResults> {
  _Kind _kind = _Kind.songs;
  late final MusicCatalog _c = context.read<MusicCatalog>();
  late final Future<List<Track>> _songs = _c.searchTracks(widget.query);
  late final Future<List<Album>> _albums = _c.searchAlbums(widget.query);
  late final Future<List<Artist>> _artists = _c.searchArtists(widget.query);
  late final Future<List<AppUser>> _people = context.read<UsersRepo>().search(widget.query);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    Widget chip(_Kind k, String label) {
      final sel = k == _kind;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: sel,
          showCheckmark: false,
          onSelected: (_) => setState(() => _kind = k),
          labelStyle: t.labelMedium?.copyWith(color: sel ? Colors.white : null),
          selectedColor: VyntColors.magenta,
          shape: const StadiumBorder(),
          side: BorderSide(color: sel ? VyntColors.magenta : VyntPalette.of(context).line),
        ),
      );
    }

    Widget empty() => EmptyState(compact: true, icon: Icons.search_off_rounded, title: 'Nothing matches “${widget.query}”', message: 'Check the spelling or try fewer words.');
    Widget loading() => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    Widget failed() => const EmptyState(compact: true, icon: Icons.wifi_off_rounded, title: 'Search isn’t reachable', message: 'Check your connection and try again.');

    final Widget body = switch (_kind) {
      _Kind.songs => FutureBuilder<List<Track>>(
          future: _songs,
          builder: (context, s) => s.hasError
              ? failed()
              : !s.hasData
                  ? loading()
                  : s.data!.isEmpty
                      ? empty()
                      : Column(
                          children: [
                            for (final tr in s.data!)
                              TrackTile(
                                track: tr,
                                trailing: IconButton(
                                  tooltip: 'More',
                                  icon: Icon(Icons.more_horiz_rounded, color: muted),
                                  onPressed: () => showTrackActions(context, tr),
                                ),
                              ),
                          ],
                        ),
        ),
      _Kind.albums => FutureBuilder<List<Album>>(
          future: _albums,
          builder: (context, s) => s.hasError
              ? failed()
              : !s.hasData
                  ? loading()
                  : s.data!.isEmpty
                      ? empty()
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                          child: _AlbumGrid(albums: s.data!),
                        ),
        ),
      _Kind.artists => FutureBuilder<List<Artist>>(
          future: _artists,
          builder: (context, s) => s.hasError
              ? failed()
              : !s.hasData
                  ? loading()
                  : s.data!.isEmpty
                      ? empty()
                      : Column(
                          children: [
                            for (final a in s.data!)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                                leading: CoverArt(url: a.pictureUrl, size: 52, circle: true, seed: a.name),
                                title: Text(a.name, style: t.titleMedium),
                                subtitle: a.fans == null ? null : Text('${compactCount(a.fans!)} fans', style: t.bodySmall),
                                onTap: () => push(context, ArtistScreen(artistId: a.id, name: a.name)),
                              ),
                          ],
                        ),
        ),
      _Kind.people => FutureBuilder<List<AppUser>>(
          future: _people,
          builder: (context, s) => s.hasError
              ? failed()
              : !s.hasData
                  ? loading()
                  : s.data!.isEmpty
                      ? EmptyState(compact: true, icon: Icons.person_search_rounded, title: 'No one goes by “${widget.query}”', message: 'Search by username, like @iava.')
                      : Column(
                          children: [
                            for (final u in s.data!)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                                leading: Avatar(user: u, size: 48, showLive: true),
                                title: Text(u.displayName, style: t.titleMedium),
                                subtitle: Text(u.handle, style: t.bodySmall),
                                trailing: FollowButton(uid: u.uid, compact: true),
                                onTap: () => push(context, ProfileScreen(uid: u.uid)),
                              ),
                          ],
                        ),
        ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: VyntSpace.sm),
          child: Row(children: [
            chip(_Kind.songs, 'Songs'),
            chip(_Kind.albums, 'Albums'),
            chip(_Kind.artists, 'Artists'),
            chip(_Kind.people, 'People'),
          ]),
        ),
        AnimatedSwitcher(duration: VyntMotion.fast, child: KeyedSubtree(key: ValueKey(_kind), child: body)),
        const SizedBox(height: 180),
      ],
    );
  }
}

class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid({required this.albums});
  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - VyntSpace.md) / 2;
      return Wrap(
        spacing: VyntSpace.md,
        runSpacing: VyntSpace.lg,
        children: [
          for (final a in albums)
            Pressable(
              onTap: () => push(context, AlbumScreen(albumId: a.id, preview: a)),
              semanticLabel: '${a.title} by ${a.artist}',
              child: SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CoverArt(url: a.coverUrl, size: w, seed: a.title),
                    const SizedBox(height: 8),
                    Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                    Text(a.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../data/posts_repo.dart';
import '../../../data/users_repo.dart';
import '../../../services/player_service.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../../widgets/track_tile.dart';
import '../../widgets/vinyl.dart';
import '../chat/chat_screen.dart';
import '../music/album_screen.dart';
import '../music/track_actions.dart';
import '../rooms/room_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/home_shell.dart';
import 'edit_profile_screen.dart';
import 'follow_list_screen.dart';
import 'post_detail_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.uid, this.isTab = false});
  final String uid;
  final bool isTab;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _tab = 0;
  late Future<({int followers, int following})> _counts = context.read<UsersRepo>().followCounts(widget.uid);

  void _refreshCounts() => setState(() => _counts = context.read<UsersRepo>().followCounts(widget.uid));

  @override
  Widget build(BuildContext context) {
    final me = context.select<Session, String?>((s) => s.uid);
    final isMe = widget.uid == me;
    final users = context.read<UsersRepo>();
    final t = Theme.of(context).textTheme;

    return Scaffold(
      body: StreamBuilder<AppUser?>(
        stream: users.watch(widget.uid),
        builder: (context, snap) {
          final user = snap.data;
          if (snap.connectionState == ConnectionState.waiting && user == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (user == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyState(icon: Icons.person_off_outlined, title: 'This profile doesn’t exist', message: 'The account may have been deleted.'),
            );
          }
          return CustomScrollView(
            controller: widget.isTab ? TabScroll.of(context, 3) : null,
            slivers: [
              SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: !widget.isTab,
                titleSpacing: widget.isTab ? VyntSpace.page : null,
                title: Text(user.handle, style: t.titleMedium),
                actions: [
                  if (isMe)
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: () => push(context, const SettingsScreen()),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                ],
              ),
              SliverToBoxAdapter(child: _Header(user: user, isMe: isMe, counts: _counts, onFollowChanged: _refreshCounts)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.xl, VyntSpace.page, VyntSpace.md),
                  child: Row(children: [
                    _TabLabel(label: 'Posts', selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
                    if (isMe) _TabLabel(label: 'Library', selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
                  ]),
                ),
              ),
              if (_tab == 0) _PostsGrid(uid: user.uid, isMe: isMe) else _LibraryList(uid: user.uid),
              const SliverToBoxAdapter(child: SizedBox(height: 180)),
            ],
          );
        },
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.only(right: VyntSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.headlineSmall?.copyWith(color: selected ? null : VyntPalette.of(context).textMuted)),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: VyntMotion.medium,
              curve: VyntMotion.emphasized,
              height: 3,
              width: selected ? 24 : 0,
              decoration: BoxDecoration(color: VyntColors.magenta, borderRadius: BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.isMe, required this.counts, required this.onFollowChanged});
  final AppUser user;
  final bool isMe;
  final Future<({int followers, int following})> counts;
  final VoidCallback onFollowChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final np = user.nowPlaying;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(user: user, size: 84, showLive: true),
              const SizedBox(width: VyntSpace.lg),
              Expanded(
                child: FutureBuilder<({int followers, int following})>(
                  future: counts,
                  builder: (context, snap) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _Stat(
                        value: snap.data?.followers,
                        label: snap.data?.followers == 1 ? 'Follower' : 'Followers',
                        onTap: () => push(context, FollowListScreen(uid: user.uid, followers: true)),
                      ),
                      _Stat(
                        value: snap.data?.following,
                        label: 'Following',
                        onTap: () => push(context, FollowListScreen(uid: user.uid, followers: false)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: VyntSpace.lg),
          Text(user.displayName, style: t.headlineMedium),
          if ((user.bio ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(user.bio!, style: t.bodyMedium),
          ],
          if (np != null && np.isFresh) ...[
            const SizedBox(height: VyntSpace.lg),
            _NowPlayingCard(user: user),
          ] else if (user.favoriteTrack != null) ...[
            const SizedBox(height: VyntSpace.lg),
            Text('On repeat', style: t.labelMedium?.copyWith(color: muted)),
            const SizedBox(height: 6),
            _MiniTrack(track: user.favoriteTrack!),
          ],
          const SizedBox(height: VyntSpace.lg),
          if (isMe)
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              onPressed: () => push(context, EditProfileScreen(user: user)),
              child: const Text('Edit profile'),
            )
          else
            Row(
              children: [
                Expanded(child: FollowButton(uid: user.uid, onChanged: onFollowChanged)),
                const SizedBox(width: VyntSpace.md),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    onPressed: () async {
                      final me = context.read<Session>().uid!;
                      final id = await context.read<ChatsRepo>().openWith(me, user.uid);
                      if (context.mounted) push(context, ChatScreen(chatId: id, other: user));
                    },
                    child: const Text('Message'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NowPlayingCard extends StatelessWidget {
  const _NowPlayingCard({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final np = user.nowPlaying!;
    final t = Theme.of(context).textTheme;
    final palette = VyntPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(VyntSpace.md),
      decoration: BoxDecoration(
        color: palette.raised,
        borderRadius: BorderRadius.circular(VyntRadii.md),
        border: Border.all(color: VyntColors.magenta.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          VinylRecord(size: 52, labelUrl: np.track.thumb, spinning: true, seed: np.track.title),
          const SizedBox(width: VyntSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const EqualizerBars(size: 11),
                  const SizedBox(width: 6),
                  Text(np.roomId != null ? 'In a listening room' : 'Listening now', style: t.labelSmall?.copyWith(color: VyntColors.magenta)),
                ]),
                const SizedBox(height: 2),
                Text(np.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                Text(np.track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
              ],
            ),
          ),
          if (np.roomId != null)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 36)),
              onPressed: () => push(context, RoomScreen(roomId: np.roomId!)),
              child: const Text('Join'),
            )
          else
            IconButton(
              tooltip: 'Play preview',
              onPressed: () => context.read<PlayerService>().toggle(np.track),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 34, color: VyntColors.magenta),
            ),
        ],
      ),
    );
  }
}

class _MiniTrack extends StatelessWidget {
  const _MiniTrack({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final player = context.watch<PlayerService>();
    final playing = player.isCurrent(track) && player.isPlaying;
    return Pressable(
      onTap: () => player.toggle(track),
      semanticLabel: '${track.title} by ${track.artist}',
      child: Row(
        children: [
          CoverArt(url: track.thumb, size: 48, seed: track.title),
          const SizedBox(width: VyntSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
              ],
            ),
          ),
          Icon(playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, size: 32, color: VyntColors.magenta),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.onTap});
  final int? value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      semanticLabel: '${value ?? ''} $label',
      child: Column(
        children: [
          Text(value == null ? '–' : compactCount(value!), style: t.headlineSmall),
          Text(label, style: t.bodySmall),
        ],
      ),
    );
  }
}

class FollowButton extends StatelessWidget {
  const FollowButton({super.key, required this.uid, this.compact = false, this.onChanged});
  final String uid;
  final bool compact;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final me = context.select<Session, String?>((s) => s.uid);
    if (me == null || me == uid) return const SizedBox.shrink();
    final users = context.read<UsersRepo>();
    final size = compact ? const Size(96, 34) : const Size.fromHeight(44);
    return StreamBuilder<bool>(
      stream: users.isFollowing(me, uid),
      builder: (context, snap) {
        final following = snap.data ?? false;
        Future<void> toggle() async {
          following ? await users.unfollow(me, uid) : await users.follow(me, uid);
          onChanged?.call();
        }

        return AnimatedSwitcher(
          duration: VyntMotion.fast,
          child: following
              ? OutlinedButton(
                  key: const ValueKey('f'),
                  style: OutlinedButton.styleFrom(minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: toggle,
                  child: const Text('Following'),
                )
              : FilledButton(
                  key: const ValueKey('n'),
                  style: FilledButton.styleFrom(minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: toggle,
                  child: const Text('Follow'),
                ),
        );
      },
    );
  }
}

class _PostsGrid extends StatelessWidget {
  const _PostsGrid({required this.uid, required this.isMe});
  final String uid;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Post>>(
      stream: context.read<PostsRepo>().byAuthor(uid),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
        }
        final posts = snap.data!;
        if (posts.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyState(
              compact: true,
              icon: Icons.album_outlined,
              title: isMe ? 'Your shelf is empty' : 'No posts yet',
              message: isMe ? 'Tap the + button to share your first track.' : null,
            ),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: posts.length,
            itemBuilder: (context, i) {
              final p = posts[i];
              return Pressable(
                onTap: () => push(context, PostDetailScreen(post: p)),
                semanticLabel: p.track?.title ?? 'Post',
                child: CoverArt(
                  url: p.photoUrl ?? p.track?.coverSmallUrl ?? p.track?.coverUrl,
                  radius: VyntRadii.sm,
                  seed: p.id,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _LibraryList extends StatelessWidget {
  const _LibraryList({required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context) {
    final muted = VyntPalette.of(context).textMuted;
    final t = Theme.of(context).textTheme;
    return StreamBuilder<List<SavedItem>>(
      stream: context.read<UsersRepo>().savedItems(uid),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
        }
        final items = snap.data!;
        if (items.isEmpty) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              compact: true,
              icon: Icons.favorite_border_rounded,
              title: 'Nothing saved yet',
              message: 'Tap the heart on any song or album to keep it here.',
            ),
          );
        }
        final albums = items.where((i) => i.album != null).toList();
        final tracks = items.where((i) => i.track != null).toList();
        return SliverList.list(children: [
          if (albums.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md),
              child: Text('Albums', style: t.labelMedium?.copyWith(color: muted)),
            ),
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                itemCount: albums.length,
                separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.md),
                itemBuilder: (context, i) {
                  final a = albums[i].album!;
                  return Pressable(
                    onTap: () => push(context, AlbumScreen(albumId: a.id, preview: a)),
                    semanticLabel: a.title,
                    child: SizedBox(
                      width: 140,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CoverArt(url: a.coverSmallUrl ?? a.coverUrl, size: 140, seed: a.title),
                          const SizedBox(height: 6),
                          Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                          Text(a.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: VyntSpace.lg),
          ],
          if (tracks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.sm),
              child: Text('Songs', style: t.labelMedium?.copyWith(color: muted)),
            ),
          for (final s in tracks)
            TrackTile(
              track: s.track!,
              trailing: IconButton(
                tooltip: 'More',
                icon: Icon(Icons.more_horiz_rounded, color: muted),
                onPressed: () => showTrackActions(context, s.track!),
              ),
            ),
        ]);
      },
    );
  }
}

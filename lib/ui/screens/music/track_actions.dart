import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/music_models.dart';
import '../../../data/rooms_repo.dart';
import '../../../data/users_repo.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../compose/compose_sheet.dart';
import '../rooms/room_screen.dart';
import 'album_screen.dart';
import 'artist_screen.dart';

Future<void> showTrackActions(BuildContext context, Track track) =>
    sheet(context, TrackActionsSheet(track: track));

/// Quick actions shown under the big player.
class TrackActionRow extends StatelessWidget {
  const TrackActionRow({super.key, required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        SaveTrackButton(track: track, labeled: true),
        _Labeled(icon: Icons.dynamic_feed_rounded, label: 'Post', onTap: () => sheet(context, ComposeSheet(initialTrack: track), full: true)),
        _Labeled(icon: Icons.send_rounded, label: 'Send', onTap: () => sendToFriend(context, track)),
        _Labeled(icon: Icons.headphones_rounded, label: 'Room', onTap: () => startRoomWith(context, track)),
      ],
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Icon(icon, size: 26, color: color),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

/// Heart that saves a track to the library.
class SaveTrackButton extends StatelessWidget {
  const SaveTrackButton({super.key, required this.track, this.labeled = false});
  final Track track;
  final bool labeled;

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    if (uid == null || !track.hasCatalogId) return const SizedBox.shrink();
    final users = context.read<UsersRepo>();
    return StreamBuilder<List<SavedItem>>(
      stream: users.savedItems(uid),
      builder: (context, snap) {
        final saved = snap.data?.any((s) => s.id == SavedItem.trackKey(track)) ?? false;
        void toggle() {
          saved ? users.unsave(uid, SavedItem.trackKey(track)) : users.saveTrack(uid, track);
          showToast(context, saved ? 'Removed from your library' : 'Saved to your library');
        }

        final icon = saved ? Icons.favorite_rounded : Icons.favorite_border_rounded;
        final color = saved ? VyntColors.magenta : null;
        if (labeled) return _Labeled(icon: icon, label: saved ? 'Saved' : 'Save', onTap: toggle, color: color);
        return IconButton(
          tooltip: saved ? 'Remove from library' : 'Save to library',
          onPressed: toggle,
          icon: Icon(icon, color: color),
        );
      },
    );
  }
}

class TrackActionsSheet extends StatelessWidget {
  const TrackActionsSheet({super.key, required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget action(IconData icon, String label, VoidCallback onTap) => ListTile(
          leading: Icon(icon),
          title: Text(label, style: t.titleMedium),
          onTap: () {
            Navigator.pop(context);
            onTap();
          },
        );
    final nav = Navigator.of(context);
    final root = nav.context;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md),
            child: Row(
              children: [
                CoverArt(url: track.thumb, size: 56, seed: track.title),
                const SizedBox(width: VyntSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(track.title, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(track.artist, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                SaveTrackButton(track: track),
              ],
            ),
          ),
          const Divider(),
          action(Icons.dynamic_feed_rounded, 'Post to your feed', () => sheet(root, ComposeSheet(initialTrack: track), full: true)),
          action(Icons.send_rounded, 'Send to a friend', () => sendToFriend(root, track)),
          action(Icons.headphones_rounded, 'Listen together in a room', () => startRoomWith(root, track)),
          if (track.albumId != null)
            action(Icons.album_rounded, 'Go to album', () => push(root, AlbumScreen(albumId: track.albumId!))),
          if (track.artistId != null)
            action(Icons.person_rounded, 'Go to artist', () => push(root, ArtistScreen(artistId: track.artistId!, name: track.artist))),
          const SizedBox(height: VyntSpace.sm),
        ],
      ),
    );
  }
}

Future<void> startRoomWith(BuildContext context, Track track) async {
  final me = context.read<Session>().me;
  if (me == null) return;
  final id = await context.read<RoomsRepo>().create(host: me, name: '', track: track);
  if (context.mounted) push(context, RoomScreen(roomId: id));
}

Future<void> sendToFriend(BuildContext context, Track track) =>
    sheet(context, _SendSheet(track: track));

class _SendSheet extends StatefulWidget {
  const _SendSheet({required this.track});
  final Track track;

  @override
  State<_SendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends State<_SendSheet> {
  final Set<String> _sent = {};
  late final Future<List<AppUser>> _people = _load();

  Future<List<AppUser>> _load() async {
    final me = context.read<Session>().uid!;
    final users = context.read<UsersRepo>();
    final chatsRepo = context.read<ChatsRepo>();
    final following = await users.followingIds(me).first;
    final chats = await chatsRepo.threads(me).first;
    final ids = <String>{...chats.map((c) => c.otherUser(me)), ...following}..remove(me);
    final map = await users.getMany(ids);
    return ids.map((id) => map[id]).whereType<AppUser>().toList();
  }

  Future<void> _send(AppUser to) async {
    final me = context.read<Session>().uid!;
    final chats = context.read<ChatsRepo>();
    setState(() => _sent.add(to.uid));
    try {
      final chatId = await chats.openWith(me, to.uid);
      await chats.sendTrack(chatId, me, widget.track);
    } catch (e) {
      setState(() => _sent.remove(to.uid));
      if (mounted) showToast(context, 'Couldn’t send. Check your connection.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md),
            child: Text('Send “${widget.track.title}”', style: t.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          FutureBuilder<List<AppUser>>(
            future: _people,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
              }
              final people = snap.data!;
              if (people.isEmpty) {
                return const EmptyState(
                  compact: true,
                  icon: Icons.group_outlined,
                  title: 'No one to send to yet',
                  message: 'Follow friends from Discover, then share tracks with them here.',
                );
              }
              return Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: people.length,
                  itemBuilder: (context, i) {
                    final u = people[i];
                    final sent = _sent.contains(u.uid);
                    return ListTile(
                      leading: Avatar(user: u, size: 44),
                      title: Text(u.displayName, style: t.titleMedium),
                      subtitle: Text(u.handle, style: t.bodySmall),
                      trailing: AnimatedSwitcher(
                        duration: VyntMotion.fast,
                        child: sent
                            ? Icon(Icons.check_circle_rounded, key: const ValueKey('s'), color: VyntPalette.of(context).textMuted)
                            : FilledButton(
                                key: const ValueKey('b'),
                                style: FilledButton.styleFrom(minimumSize: const Size(72, 36)),
                                onPressed: () => _send(u),
                                child: const Text('Send'),
                              ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: VyntSpace.md),
        ],
      ),
    );
  }
}

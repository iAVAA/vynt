import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/rooms_repo.dart';
import '../../../state/feed_controller.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/common.dart';
import '../../widgets/pressable.dart';
import '../../widgets/vinyl.dart';
import '../shell/home_shell.dart';
import 'create_room_sheet.dart';
import 'room_screen.dart';

class RoomsScreen extends StatelessWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final following = context.select<FeedController, List<String>>((f) => f.following);
    return CustomScrollView(
      controller: TabScroll.of(context, 2),
      slivers: [
        SliverAppBar(
          pinned: true,
          titleSpacing: VyntSpace.page,
          title: Text('Rooms', style: t.headlineLarge),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.sm, VyntSpace.page, VyntSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Press play together. Everyone in a room hears the same song at the same second.',
                  style: t.bodyLarge?.copyWith(color: muted),
                ),
                const SizedBox(height: VyntSpace.lg),
                FilledButton.icon(
                  onPressed: () => sheet(context, const CreateRoomSheet()),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Start a room'),
                ),
              ],
            ),
          ),
        ),
        StreamBuilder<List<Room>>(
          stream: context.read<RoomsRepo>().live(),
          builder: (context, snap) {
            if (snap.hasError) {
              return const SliverToBoxAdapter(
                child: EmptyState(compact: true, icon: Icons.wifi_off_rounded, title: 'Rooms didn’t load', message: 'Check your connection.'),
              );
            }
            if (!snap.hasData) {
              return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
            }
            final rooms = [...snap.data!]
              ..sort((a, b) {
                final fa = following.contains(a.hostId) ? 0 : 1;
                final fb = following.contains(b.hostId) ? 0 : 1;
                return fa.compareTo(fb);
              });
            if (rooms.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.headphones_outlined,
                  title: 'No rooms are open',
                  message: 'Start one and your followers will see it here.',
                ),
              );
            }
            return SliverMainAxisGroup(slivers: [
              const SliverToBoxAdapter(child: SectionHeader('Live now', padding: EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md))),
              SliverList.builder(
                itemCount: rooms.length,
                itemBuilder: (context, i) => RoomCard(room: rooms[i], friend: following.contains(rooms[i].hostId)),
              ),
            ]);
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 180)),
      ],
    );
  }
}

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.room, this.friend = false});
  final Room room;
  final bool friend;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final palette = VyntPalette.of(context);
    final track = room.track;
    return Pressable(
      scale: 0.98,
      onTap: () => push(context, RoomScreen(roomId: room.id)),
      semanticLabel: 'Join ${room.name}',
      child: Container(
        margin: const EdgeInsets.fromLTRB(VyntSpace.page, 0, VyntSpace.page, VyntSpace.md),
        padding: const EdgeInsets.all(VyntSpace.md),
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(VyntRadii.lg),
          border: Border.all(color: friend ? VyntColors.magenta.withValues(alpha: 0.45) : palette.line),
        ),
        child: Row(
          children: [
            VinylRecord(size: 72, labelUrl: track?.thumb, spinning: room.isPlaying, seed: room.id),
            const SizedBox(width: VyntSpace.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    track == null ? 'Picking the first song' : '${track.title} · ${track.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: VyntColors.live.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(VyntRadii.pill)),
                        child: Row(children: [
                          const Icon(Icons.circle, size: 7, color: VyntColors.live),
                          const SizedBox(width: 5),
                          Text('${room.memberIds.length} listening', style: t.labelSmall?.copyWith(color: VyntColors.live)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          friend ? 'Hosted by ${room.hostName}, you follow them' : 'Hosted by ${room.hostName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

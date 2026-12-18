import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/users_repo.dart';
import '../../../state/feed_controller.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/pressable.dart';
import '../../widgets/vinyl.dart';
import '../chat/inbox_screen.dart';
import '../compose/compose_sheet.dart';
import '../profile/profile_screen.dart';
import '../shell/home_shell.dart';
import 'post_card.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedController>();
    final controller = TabScroll.of(context, 0);

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 800) feed.loadMore();
        return false;
      },
      child: RefreshIndicator(
        color: VyntColors.magenta,
        edgeOffset: 100,
        onRefresh: feed.refresh,
        child: CustomScrollView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            const _FeedAppBar(),
            const SliverToBoxAdapter(child: _ListeningNow()),
            SliverToBoxAdapter(child: _ScopeSwitch(scope: feed.scope, onChanged: feed.setScope)),
            ..._body(context, feed),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 180,
                child: feed.loadingMore ? const Center(child: CircularProgressIndicator()) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, FeedController feed) {
    if (!feed.loadedOnce || (feed.loading && feed.items.isEmpty)) {
      return [SliverList.builder(itemCount: 3, itemBuilder: (_, _) => const PostSkeleton())];
    }
    if (feed.error != null && feed.items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.wifi_off_rounded,
            title: 'The feed didn’t load',
            message: feed.error,
            actionLabel: 'Try again',
            onAction: feed.refresh,
          ),
        ),
      ];
    }
    if (feed.items.isEmpty) {
      final following = feed.scope == FeedScope.following;
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: following ? Icons.group_add_outlined : Icons.album_outlined,
            title: following ? 'Nothing from your people yet' : 'Be the first to share a track',
            message: following
                ? 'Follow friends in Discover and their posts will show up here.'
                : 'Post what you’re listening to and get the feed going.',
            actionLabel: following ? null : 'Share a track',
            onAction: following ? null : () => sheet(context, const ComposeSheet(), full: true),
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: feed.items.length,
        itemBuilder: (context, i) => PostCard(key: ValueKey(feed.items[i].id), post: feed.items[i]),
      ),
    ];
  }
}

class _FeedAppBar extends StatelessWidget {
  const _FeedAppBar();

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid) ?? '';
    return SliverAppBar(
      floating: true,
      snap: true,
      titleSpacing: VyntSpace.page,
      title: const Wordmark(size: 26),
      actions: [
        StreamBuilder<List<ChatThread>>(
          stream: uid.isEmpty ? const Stream.empty() : context.read<ChatsRepo>().threads(uid),
          builder: (context, snap) {
            final unread = snap.data?.where((c) => c.unreadFor(uid)).length ?? 0;
            return IconButton(
              tooltip: unread > 0 ? 'Messages, $unread unread' : 'Messages',
              onPressed: () => push(context, const InboxScreen()),
              icon: Badge(
                isLabelVisible: unread > 0,
                backgroundColor: VyntColors.magenta,
                label: Text('$unread'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
            );
          },
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

/// Friends who are playing something right now.
class _ListeningNow extends StatelessWidget {
  const _ListeningNow();

  @override
  Widget build(BuildContext context) {
    final following = context.select<FeedController, List<String>>((f) => f.following);
    if (following.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    return StreamBuilder<List<AppUser>>(
      stream: context.read<UsersRepo>().watchMany(following),
      builder: (context, snap) {
        final live = (snap.data ?? const <AppUser>[]).where((u) => u.nowPlaying?.isFresh ?? false).toList()
          ..sort((a, b) => b.nowPlaying!.at.compareTo(a.nowPlaying!.at));
        if (live.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.sm, VyntSpace.page, VyntSpace.md),
              child: Row(
                children: [
                  const EqualizerBars(size: 12),
                  const SizedBox(width: 8),
                  Text('Listening now', style: t.labelMedium),
                ],
              ),
            ),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                itemCount: live.length,
                separatorBuilder: (_, _) => const SizedBox(width: VyntSpace.lg),
                itemBuilder: (context, i) {
                  final u = live[i];
                  return Pressable(
                    onTap: () => push(context, ProfileScreen(uid: u.uid)),
                    semanticLabel: '${u.displayName} is listening to ${u.nowPlaying!.track.title}',
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          Avatar(user: u, size: 64, showLive: true),
                          const SizedBox(height: 6),
                          Text(u.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelMedium),
                          Text(u.nowPlaying!.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScopeSwitch extends StatelessWidget {
  const _ScopeSwitch({required this.scope, required this.onChanged});
  final FeedScope scope;
  final ValueChanged<FeedScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    Widget tab(FeedScope s, String label) {
      final selected = s == scope;
      return Pressable(
        onTap: () => onChanged(s),
        semanticLabel: label,
        child: Padding(
          padding: const EdgeInsets.only(right: VyntSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedDefaultTextStyle(
                duration: VyntMotion.fast,
                style: t.headlineSmall!.copyWith(color: selected ? null : muted),
                child: Text(label),
              ),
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.lg, VyntSpace.page, VyntSpace.sm),
      child: Row(children: [tab(FeedScope.everyone, 'Everyone'), tab(FeedScope.following, 'Following')]),
    );
  }
}

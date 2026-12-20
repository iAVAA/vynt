import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/models.dart';
import '../../../services/player_service.dart';
import '../../../state/feed_controller.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/pressable.dart';
import '../../widgets/vinyl.dart';
import '../music/track_actions.dart';
import '../profile/profile_screen.dart';
import 'comments_sheet.dart';

class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post});
  final Post post;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with SingleTickerProviderStateMixin {
  late final AnimationController _burst =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _doubleTapLike() {
    final feed = context.read<FeedController>();
    final uid = context.read<Session>().uid;
    HapticFeedback.mediumImpact();
    if (!widget.post.likedBy(uid)) feed.toggleLike(widget.post);
    _burst.forward(from: 0);
  }

  Future<void> _more() async {
    final me = context.read<Session>().uid;
    final isMine = widget.post.authorId == me;
    final t = Theme.of(context).textTheme;
    await sheet(
      context,
      SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: Text('Share', style: t.titleMedium),
              onTap: () {
                Navigator.pop(context);
                final tr = widget.post.track;
                SharePlus.instance.share(ShareParams(
                  text: tr == null
                      ? widget.post.caption
                      : '${tr.title} by ${tr.artist}, shared on Vynt${widget.post.caption.isEmpty ? '' : ': “${widget.post.caption}”'}',
                ));
              },
            ),
            if (widget.post.track != null)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text('Track options', style: t.titleMedium),
                onTap: () {
                  Navigator.pop(context);
                  showTrackActions(context, widget.post.track!);
                },
              ),
            if (isMine)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
                title: Text('Delete post', style: t.titleMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                onTap: () async {
                  Navigator.pop(context);
                  final ok = await confirm(context,
                      title: 'Delete this post?',
                      message: 'It will disappear from every feed. This can’t be undone.',
                      confirmLabel: 'Delete',
                      destructive: true);
                  if (!ok || !mounted) return;
                  try {
                    await context.read<FeedController>().delete(widget.post);
                    if (mounted) showToast(context, 'Post deleted');
                  } catch (_) {
                    if (mounted) showToast(context, 'Couldn’t delete the post. Try again.');
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final uid = context.select<Session, String?>((s) => s.uid);
    final player = context.watch<PlayerService>();
    final track = post.track;
    final playing = track != null && player.isCurrent(track) && player.isPlaying;
    final w = MediaQuery.sizeOf(context).width;
    final liked = post.likedBy(uid);

    return Padding(
      padding: const EdgeInsets.only(bottom: VyntSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author
          Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.sm, 8, VyntSpace.md),
            child: Row(
              children: [
                Pressable(
                  onTap: () => push(context, ProfileScreen(uid: post.authorId)),
                  semanticLabel: 'Open ${post.author?.displayName ?? 'profile'}',
                  child: Row(
                    children: [
                      Avatar(user: post.author, size: 36),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(post.author?.displayName ?? 'Someone', style: t.titleSmall),
                          Text(timeAgo(post.createdAt), style: t.labelSmall),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Post options',
                  onPressed: _more,
                  icon: Icon(Icons.more_horiz_rounded, color: muted),
                ),
              ],
            ),
          ),

          // Hero: the record sleeve (or a photo for photo posts).
          GestureDetector(
            onDoubleTap: _doubleTapLike,
            onTap: track == null ? null : () => player.toggle(track),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (post.photoUrl != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                    child: AspectRatio(
                      aspectRatio: 4 / 5,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CoverArt(url: post.photoUrl, radius: VyntRadii.md, seed: post.id, size: w),
                          if (track != null)
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: _TrackChip(post: post, playing: playing),
                            ),
                        ],
                      ),
                    ),
                  )
                else if (track != null)
                  Padding(
                    padding: const EdgeInsets.only(left: VyntSpace.page),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: VinylSleeve(track: track, size: w * 0.6, playing: playing),
                    ),
                  ),
                IgnorePointer(child: _HeartBurst(animation: _burst)),
              ],
            ),
          ),

          // Track + caption
          Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.lg, VyntSpace.page, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (track != null && post.photoUrl == null) ...[
                  Row(
                    children: [
                      if (playing) ...[const EqualizerBars(size: 14), const SizedBox(width: 8)],
                      Expanded(
                        child: Text(track.title, style: t.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(track.artist, style: t.bodyMedium?.copyWith(color: muted)),
                ],
                if (post.caption.isNotEmpty) ...[
                  const SizedBox(height: VyntSpace.sm),
                  Text(post.caption, style: t.bodyLarge),
                ],
              ],
            ),
          ),

          // Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(VyntSpace.page - 10, VyntSpace.sm, VyntSpace.page - 10, 0),
            child: Row(
              children: [
                _Action(
                  icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: liked ? VyntColors.magenta : null,
                  count: post.likeCount,
                  label: liked ? 'Unlike' : 'Like',
                  onTap: () => context.read<FeedController>().toggleLike(post),
                  bounce: liked,
                ),
                _Action(
                  icon: Icons.mode_comment_outlined,
                  count: post.commentCount,
                  label: 'Comments',
                  onTap: () => sheet(context, CommentsSheet(post: post)),
                ),
                if (track != null)
                  _Action(icon: Icons.send_rounded, label: 'Send', onTap: () => sendToFriend(context, track)),
                const Spacer(),
                if (track != null)
                  _Action(icon: Icons.headphones_rounded, label: 'Listen together', onTap: () => startRoomWith(context, track)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackChip extends StatelessWidget {
  const _TrackChip({required this.post, required this.playing});
  final Post post;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final track = post.track!;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(VyntRadii.md),
      ),
      child: Row(
        children: [
          VinylRecord(size: 40, labelUrl: track.thumb, spinning: playing, seed: track.title),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall?.copyWith(color: Colors.white)),
                Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: Colors.white70)),
              ],
            ),
          ),
          Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap, this.count, this.color, this.bounce = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? count;
  final Color? color;
  final bool bounce;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      scale: 0.85,
      semanticLabel: count == null ? label : '$label, $count',
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            TweenAnimationBuilder<double>(
              key: ValueKey(bounce),
              tween: Tween(begin: bounce ? 1.35 : 1, end: 1),
              duration: VyntMotion.of(context, VyntMotion.slow),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Icon(icon, size: 25, color: color),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 6),
              Text(compactCount(count!), style: t.labelMedium),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeartBurst extends StatelessWidget {
  const _HeartBurst({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final v = animation.value;
        if (v == 0 || v == 1) return const SizedBox.shrink();
        final scale = Curves.elasticOut.transform((v * 1.6).clamp(0, 1)) * 1.1;
        final opacity = v < 0.7 ? 1.0 : (1 - (v - 0.7) / 0.3);
        return Opacity(
          opacity: opacity.clamp(0, 1),
          child: Transform.scale(
            scale: scale,
            child: ShaderMask(
              shaderCallback: (r) => VyntColors.brandGradient.createShader(r),
              child: const Icon(Icons.favorite_rounded, size: 110, color: Colors.white),
            ),
          ),
        );
      },
    );
  }
}

class PostSkeleton extends StatelessWidget {
  const PostSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.fromLTRB(VyntSpace.page, VyntSpace.sm, VyntSpace.page, VyntSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [Skeleton(width: 36, height: 36, circle: true), SizedBox(width: 10), Skeleton(width: 120)]),
          const SizedBox(height: VyntSpace.md),
          Skeleton(width: w * 0.6, height: w * 0.6, radius: VyntRadii.sm),
          const SizedBox(height: VyntSpace.lg),
          Skeleton(width: w * 0.5, height: 18),
          const SizedBox(height: 8),
          Skeleton(width: w * 0.3),
        ],
      ),
    );
  }
}

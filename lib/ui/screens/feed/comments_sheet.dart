import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/posts_repo.dart';
import '../../../state/feed_controller.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../profile/profile_screen.dart';

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({super.key, required this.post});
  final Post post;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    final me = context.read<Session>().me;
    if (text.isEmpty || me == null || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<PostsRepo>().addComment(widget.post.id, me, text);
      if (!mounted) return;
      context.read<FeedController>().bumpComments(widget.post, 1);
      _text.clear();
    } catch (_) {
      if (mounted) showToast(context, 'Comment didn’t send. Try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    final uid = context.read<Session>().uid;
    final repo = context.read<PostsRepo>();
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Text('Comments', style: t.headlineSmall),
            const SizedBox(height: VyntSpace.md),
            Expanded(
              child: StreamBuilder<List<Comment>>(
                stream: repo.comments(widget.post.id),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return const EmptyState(
                      compact: true,
                      icon: Icons.mode_comment_outlined,
                      title: 'No comments yet',
                      message: 'Say what this track means to you.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final c = list[i];
                      final canDelete = c.authorId == uid || widget.post.authorId == uid;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: () => push(context, ProfileScreen(uid: c.authorId)),
                              child: Avatar(
                                user: AppUser(uid: c.authorId, username: c.authorName, name: c.authorName, photoUrl: c.authorPhotoUrl),
                                size: 34,
                              ),
                            ),
                            const SizedBox(width: VyntSpace.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(TextSpan(children: [
                                    TextSpan(text: '${c.authorName}  ', style: t.titleSmall),
                                    TextSpan(text: timeAgo(c.createdAt), style: t.labelSmall),
                                  ])),
                                  const SizedBox(height: 2),
                                  Text(c.text, style: t.bodyMedium),
                                ],
                              ),
                            ),
                            if (canDelete)
                              IconButton(
                                tooltip: 'Delete comment',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.close_rounded, size: 18, color: muted),
                                onPressed: () async {
                                  await repo.deleteComment(widget.post.id, c.id);
                                  if (context.mounted) context.read<FeedController>().bumpComments(widget.post, -1);
                                },
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(VyntSpace.lg, VyntSpace.sm, VyntSpace.sm, VyntSpace.sm),
                child: Row(
                  children: [
                    Avatar(user: context.read<Session>().me, size: 34),
                    const SizedBox(width: VyntSpace.md),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        maxLength: 1000,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(hintText: 'Add a comment', counterText: '', isDense: true),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Post comment',
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.arrow_upward_rounded, color: VyntColors.magenta),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

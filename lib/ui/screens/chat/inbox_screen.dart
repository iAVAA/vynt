import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/users_repo.dart';
import '../../../state/session.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import 'chat_screen.dart';
import 'new_chat_sheet.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.read<Session>().uid!;
    final t = Theme.of(context).textTheme;
    final muted = VyntPalette.of(context).textMuted;
    return Scaffold(
      appBar: AppBar(
        title: Text('Messages', style: t.headlineMedium),
        actions: [
          IconButton(
            tooltip: 'New message',
            onPressed: () => sheet(context, const NewChatSheet()),
            icon: const Icon(Icons.edit_square),
          ),
        ],
      ),
      body: StreamBuilder<List<ChatThread>>(
        stream: context.read<ChatsRepo>().threads(me),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final threads = snap.data!.where((c) => c.lastText != null).toList();
          if (threads.isEmpty) {
            return EmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'No messages yet',
              message: 'Send a song to a friend and start talking music.',
              actionLabel: 'New message',
              onAction: () => sheet(context, const NewChatSheet()),
            );
          }
          return FutureBuilder<Map<String, AppUser>>(
            future: context.read<UsersRepo>().getMany(threads.map((c) => c.otherUser(me))),
            builder: (context, users) => ListView.builder(
              itemCount: threads.length,
              itemBuilder: (context, i) {
                final c = threads[i];
                final other = users.data?[c.otherUser(me)];
                final unread = c.unreadFor(me);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: 4),
                  leading: Avatar(user: other, size: 52, showLive: true),
                  title: Text(other?.displayName ?? '…', style: t.titleMedium),
                  subtitle: Text(
                    '${c.lastAuthorId == me ? 'You: ' : ''}${c.lastText ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(
                      color: unread ? null : muted,
                      fontWeight: unread ? FontWeight.w600 : null,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(timeAgo(c.updatedAt), style: t.labelSmall),
                      const SizedBox(height: 6),
                      AnimatedOpacity(
                        opacity: unread ? 1 : 0,
                        duration: VyntMotion.fast,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(color: VyntColors.magenta, shape: BoxShape.circle),
                        ),
                      ),
                    ],
                  ),
                  onTap: other == null ? null : () => push(context, ChatScreen(chatId: c.id, other: other)),
                );
              },
            ),
          );
        },
      ),
    );
  }
}


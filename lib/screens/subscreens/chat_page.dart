import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:provider/provider.dart';

import 'package:vynt/providers/chat_provider.dart';
import 'package:vynt/widgets/chat/audio_message_widget.dart';
import 'package:vynt/widgets/chat/custom_chat_input.dart';

class ChatPage extends StatefulWidget {
  final String chatId;
  final String otherUserName;
  final String otherUserId;
  final String? otherUserAvatar;

  const ChatPage({
    super.key,
    required this.chatId,
    required this.otherUserName,
    required this.otherUserId,
    this.otherUserAvatar,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  List<types.Message> _messages = [];
  StreamSubscription<List<types.Message>>? _sub;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // StreamSubscription keeps the Chat widget stable (no FocusNode resets)
    // and guarantees messages update on every Firestore snapshot.
    final provider = context.read<ChatProvider>();
    _sub = provider.getMessagesStream(widget.chatId).listen(
      (msgs) {
        if (mounted) {
          setState(() {
            _messages = msgs;
            _loading = false;
          });
        }
      },
      onError: (e) {
        debugPrint('[ChatPage] stream error: $e');
        if (mounted) setState(() => _loading = false);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final scaffold = Theme.of(context).scaffoldBackgroundColor;
    final provider = context.read<ChatProvider>();
    final currentUser = types.User(id: provider.currentUserId ?? 'unknown');

    return Scaffold(
      backgroundColor: scaffold,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: cs.secondary,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: cs.primary,
              backgroundImage: widget.otherUserAvatar != null
                  ? AssetImage(widget.otherUserAvatar!)
                  : null,
              child: widget.otherUserAvatar == null
                  ? Text(
                      widget.otherUserName[0].toUpperCase(),
                      style: const TextStyle(fontSize: 14, color: Colors.white),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Text(
              widget.otherUserName,
              style: TextStyle(
                color: tt.bodyLarge?.color,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ],
        ),
        iconTheme: IconThemeData(color: tt.bodyLarge?.color),
        leading: IconButton(
          icon: const Icon(CupertinoIcons.back),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Chat(
              // Key on messages length ensures flutter_chat_ui re-renders the
              // internal list whenever the count changes (belt-and-suspenders
              // on top of the prop update via didUpdateWidget).
              key: ValueKey('chat_${widget.chatId}_${_messages.length}'),
              messages: _messages,
              user: currentUser,

              // ── Custom input bar (no default input rendered) ─────────────
              customBottomWidget: CustomChatInput(
                onSendText: (text) => provider.sendMessage(widget.chatId, text),
                onSendAudio: (path, ms) =>
                    provider.sendAudioMessage(widget.chatId, path, ms),
                onSendImage: (path) =>
                    provider.sendImageMessage(widget.chatId, path),
                onSendFile: (path, name, mime) =>
                    provider.sendFileMessage(widget.chatId, path, name, mime),
                onSendTrack: (track) =>
                    provider.sendTrackMessage(widget.chatId, track),
              ),
              // Required by flutter_chat_ui even when customBottomWidget is set;
              // actual sending is handled by CustomChatInput above.
              onSendPressed: (_) {},

              // ── Song / track custom renderer ─────────────────────────────
              customMessageBuilder: (msg, {required messageWidth}) {
                final isMe = msg.author.id == currentUser.id;
                final meta = msg.metadata ?? const {};
                final title = meta['title'] as String? ?? 'Unknown Track';
                final artist = meta['artist'] as String? ?? 'Unknown Artist';
                final coverAsset = meta['coverAsset'] as String? ??
                    'assets/test_pictures/cover_art/1.jpeg';
                final duration = meta['duration'] as String? ?? '';

                return Container(
                  width: 230,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          coverAsset,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white
                                    : tt.bodyLarge?.color,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              duration.isNotEmpty
                                  ? '$artist · $duration'
                                  : artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isMe
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : tt.bodySmall?.color,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.music_note_2,
                        size: 18,
                        color: isMe ? Colors.white : cs.tertiary,
                      ),
                    ],
                  ),
                );
              },

              // ── Audio message custom renderer ────────────────────────────
              audioMessageBuilder: (msg, {required messageWidth}) {
                final isMe = msg.author.id == currentUser.id;
                return AudioMessageWidget(
                  message: msg,
                  isCurrentUser: isMe,
                );
              },

              // ── Theme ────────────────────────────────────────────────────
              theme: DefaultChatTheme(
                primaryColor: cs.tertiary,
                backgroundColor: scaffold,
                inputBackgroundColor: cs.secondary,
                inputTextStyle:
                    TextStyle(color: tt.bodyLarge?.color ?? Colors.white),
                inputTextColor: tt.bodyLarge?.color ?? Colors.white,
                sentMessageBodyTextStyle:
                    const TextStyle(color: Colors.white, fontSize: 15),
                receivedMessageBodyTextStyle: TextStyle(
                  color: tt.bodyLarge?.color ?? Colors.white,
                  fontSize: 15,
                ),
                dateDividerTextStyle: TextStyle(
                  color: tt.bodySmall?.color,
                  fontSize: 12,
                ),
                emptyChatPlaceholderTextStyle: TextStyle(
                  color: tt.bodySmall?.color,
                ),
              ),
            ),
    );
  }
}

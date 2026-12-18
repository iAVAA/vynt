import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:vynt/providers/chat_provider.dart';
import 'package:vynt/screens/subscreens/chat_page.dart';
import 'package:vynt/utils/app_routes.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

class MessagePage extends StatefulWidget {
  final PageController pageController;

  const MessagePage({super.key, required this.pageController});

  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showNewChatSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final chatProvider = Provider.of<ChatProvider>(context, listen: false);
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: chatProvider.getUsersStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(
                child: Text(
                  'No users found.',
                  style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
                ),
              );
            }

            final users = snapshot.data!;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    'New Message',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final displayName = user['name'] ?? 'Unknown';
                      final username =
                          user['username'] != null ? '@${user['username']}' : '';
                      final profileImageUrl = user['profileImageUrl'] as String?;
                      return ListTile(
                        leading: SafeNetworkAvatar(
                          imageUrl: profileImageUrl,
                          radius: 22,
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          fallback: Text(
                            displayName.isNotEmpty
                                ? displayName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          displayName,
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: username.isNotEmpty
                            ? Text(
                                username,
                                style: TextStyle(
                                  color: Theme.of(context).textTheme.bodySmall?.color,
                                ),
                              )
                            : null,
                        onTap: () async {
                          Navigator.pop(context);
                          try {
                            final chatId =
                                await chatProvider.getOrCreateChat(user['uid']);
                            if (context.mounted) {
                              Navigator.push(
                                context,
                                roundedPageRoute(
                                  ChatPage(
                                    chatId: chatId,
                                    otherUserName: displayName,
                                    otherUserId: user['uid'],
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            debugPrint('Error creating chat: $e');
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final scaffoldColor = Theme.of(context).scaffoldBackgroundColor;
    final chatProvider = Provider.of<ChatProvider>(context);

    return Scaffold(
      backgroundColor: scaffoldColor,
      appBar: AppBar(
        backgroundColor: colorScheme.secondary,
        elevation: 0,
        leading: IconButton(
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          icon: Icon(CupertinoIcons.back, color: textTheme.bodyLarge?.color),
          onPressed: () {
            widget.pageController.animateToPage(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          },
        ),
        title: Text(
          'Messages',
          style: TextStyle(
            color: textTheme.bodyLarge?.color,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            icon: Icon(
              CupertinoIcons.pencil,
              color: textTheme.bodyLarge?.color,
              size: 23,
            ),
            onPressed: () => _showNewChatSheet(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: CupertinoSearchTextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
              backgroundColor: colorScheme.secondary,
              borderRadius: BorderRadius.circular(12),
              placeholder: 'Search',
              placeholderStyle: TextStyle(
                color: textTheme.bodySmall?.color,
              ),
              itemColor: textTheme.bodyMedium?.color ?? Colors.grey,
              style: TextStyle(color: textTheme.bodyMedium?.color),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: chatProvider.getChatsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  debugPrint('Chat list error: ${snapshot.error}');
                  return Center(
                    child: Text(
                      'Error loading chats.',
                      style: TextStyle(color: textTheme.bodyMedium?.color),
                    ),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Text(
                      'No chats yet.',
                      style: TextStyle(color: textTheme.bodyMedium?.color),
                    ),
                  );
                }

                final chats = snapshot.data!;
                return ListView.builder(
                  itemCount: chats.length,
                  itemBuilder: (context, index) {
                    final chat = chats[index];
                    return _ChatTile(
                      chat: chat,
                      currentUserId: chatProvider.currentUserId!,
                      searchQuery: _searchQuery,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTile extends StatefulWidget {
  final Map<String, dynamic> chat;
  final String currentUserId;
  final String searchQuery;

  const _ChatTile({
    required this.chat,
    required this.currentUserId,
    required this.searchQuery,
  });

  @override
  State<_ChatTile> createState() => _ChatTileState();
}

class _ChatTileState extends State<_ChatTile> {
  Map<String, dynamic>? otherUser;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchOtherUser();
  }

  Future<void> _fetchOtherUser() async {
    final List<dynamic> users = widget.chat['users'] ?? [];
    final String? otherUserId = users.firstWhere(
      (id) => id != widget.currentUserId,
      orElse: () => null,
    );
    if (otherUserId != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(otherUserId)
          .get();
      if (!mounted) return;
      if (doc.exists) {
        setState(() {
          otherUser = doc.data();
        });
      }
    }
    if (!mounted) return;
    setState(() {
      isLoading = false;
    });
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    return 'now';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: SizedBox(
          height: 52,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final name = otherUser?['name'] ?? 'Unknown';
    final username = otherUser?['username'] as String?;
    final profileImageUrl = otherUser?['profileImageUrl'] as String?;
    final lastMessageData = widget.chat['lastMessage'];
    final lastMessageText = lastMessageData?['text'] ?? 'No messages yet';

    if (widget.searchQuery.isNotEmpty) {
      final matches = name.toLowerCase().contains(widget.searchQuery) ||
          (username ?? '').toLowerCase().contains(widget.searchQuery) ||
          lastMessageText.toLowerCase().contains(widget.searchQuery);
      if (!matches) return const SizedBox.shrink();
    }

    Timestamp? timestamp;
    if (lastMessageData != null && lastMessageData['createdAt'] != null) {
      final ms = lastMessageData['createdAt'] as int;
      timestamp = Timestamp.fromMillisecondsSinceEpoch(ms);
    } else {
      timestamp = widget.chat['updatedAt'] as Timestamp?;
    }
    final timeStr = _formatTime(timestamp);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            roundedPageRoute(
              ChatPage(
                chatId: widget.chat['id'],
                otherUserName: name,
                otherUserId: otherUser?['uid'] ?? '',
              ),
            ),
          );
        },
        splashColor: colorScheme.secondary.withValues(alpha: 0.3),
        highlightColor: colorScheme.secondary.withValues(alpha: 0.15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SafeNetworkAvatar(
                imageUrl: profileImageUrl,
                radius: 26,
                backgroundColor: colorScheme.primary,
                fallback: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            color: textTheme.bodyLarge?.color,
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                        if (username != null && username.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            '@$username',
                            style: TextStyle(
                              color: textTheme.bodySmall?.color,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lastMessageText,
                      style: TextStyle(
                        color: textTheme.bodySmall?.color,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                timeStr,
                style: TextStyle(
                  color: textTheme.bodySmall?.color,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:vynt/controllers/scroll_monitor.dart';
import 'package:vynt/providers/chat_provider.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/screens/subscreens/chat_page.dart';
import 'package:vynt/utils/app_routes.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/post_widget.dart';

enum _DiscoverFilter { all, posts, people }

class Discover extends StatefulWidget {
  const Discover({super.key});

  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _DiscoverFilter _filter = _DiscoverFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final scrollMonitor = Provider.of<ScrollMonitor>(context, listen: false);
    final postProvider = context.watch<PostProvider>();
    final chatProvider = context.read<ChatProvider>();

    final trimmedQuery = _query.trim().toLowerCase();
    final filteredPosts = trimmedQuery.isEmpty
        ? postProvider.posts
        : postProvider.posts.where((post) {
            final caption = post.caption.toLowerCase();
            final username = (post.authorUsername ?? '').toLowerCase();
            final track = (post.trackTitle ?? '').toLowerCase();
            final artist = (post.trackArtist ?? '').toLowerCase();
            return caption.contains(trimmedQuery) ||
                username.contains(trimmedQuery) ||
                track.contains(trimmedQuery) ||
                artist.contains(trimmedQuery);
          }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        key: const PageStorageKey('discover'),
        controller: scrollMonitor.getScrollController('discover'),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            backgroundColor: Colors.transparent,
            forceMaterialTransparency: true,
            pinned: true,
            title: Text(
              'Discover',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: textTheme.bodyLarge?.color,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CupertinoSearchTextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    backgroundColor: colorScheme.secondary,
                    borderRadius: BorderRadius.circular(14),
                    placeholder: 'Search people, posts, or tracks...',
                    placeholderStyle: TextStyle(
                      color: textTheme.bodySmall?.color,
                    ),
                    itemColor: textTheme.bodyMedium?.color ?? Colors.grey,
                    style: TextStyle(color: textTheme.bodyMedium?.color),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _FilterChip(
                        label: 'All',
                        selected: _filter == _DiscoverFilter.all,
                        onTap: () =>
                            setState(() => _filter = _DiscoverFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Posts',
                        selected: _filter == _DiscoverFilter.posts,
                        onTap: () =>
                            setState(() => _filter = _DiscoverFilter.posts),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'People',
                        selected: _filter == _DiscoverFilter.people,
                        onTap: () =>
                            setState(() => _filter = _DiscoverFilter.people),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // People section (visible in All when searching, or always in People)
          if (_filter == _DiscoverFilter.people ||
              (_filter == _DiscoverFilter.all && trimmedQuery.isNotEmpty))
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: chatProvider.getUsersStream(),
              builder: (context, snapshot) {
                final users = (snapshot.data ?? []).where((u) {
                  if (trimmedQuery.isEmpty) return true;
                  final name = (u['name'] as String? ?? '').toLowerCase();
                  final username =
                      (u['username'] as String? ?? '').toLowerCase();
                  return name.contains(trimmedQuery) ||
                      username.contains(trimmedQuery);
                }).toList();

                if (users.isEmpty) {
                  if (_filter == _DiscoverFilter.people) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text(
                            'No users found.',
                            style:
                                TextStyle(color: textTheme.bodySmall?.color),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SliverToBoxAdapter(child: SizedBox.shrink());
                }

                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final user = users[index];
                      final displayName = user['name'] as String? ?? 'Unknown';
                      final username = user['username'] as String? ?? '';
                      final profileUrl = user['profileImageUrl'] as String?;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Material(
                          color: colorScheme.secondary.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: SafeNetworkAvatar(
                              imageUrl: profileUrl,
                              radius: 22,
                              backgroundColor: colorScheme.primary,
                              fallback: Text(
                                displayName.isNotEmpty
                                    ? displayName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: colorScheme.onPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              displayName,
                              style: TextStyle(
                                color: textTheme.bodyLarge?.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: username.isNotEmpty
                                ? Text(
                                    '@$username',
                                    style: TextStyle(
                                      color: textTheme.bodySmall?.color,
                                    ),
                                  )
                                : null,
                            trailing: Icon(
                              CupertinoIcons.chat_bubble_text,
                              color: colorScheme.tertiary,
                              size: 20,
                            ),
                            onTap: () async {
                              final chatId = await chatProvider
                                  .getOrCreateChat(user['uid']);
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
                            },
                          ),
                        ),
                      );
                    },
                    childCount: users.length,
                  ),
                );
              },
            ),

          // Posts section
          if (_filter != _DiscoverFilter.people) ...[
            if (postProvider.isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (filteredPosts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      trimmedQuery.isEmpty
                          ? 'No posts to discover yet.'
                          : 'No matching posts found.',
                      style: TextStyle(color: textTheme.bodySmall?.color),
                    ),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    return PostWidget(post: filteredPosts[index]);
                  },
                  childCount: filteredPosts.length,
                ),
              ),
          ],

          const SliverPadding(padding: EdgeInsets.only(bottom: 90)),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? colorScheme.tertiary : colorScheme.secondary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : textTheme.bodyMedium?.color,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

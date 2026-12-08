import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/post_widget.dart';

class Discover extends StatefulWidget {
  const Discover({super.key});

  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final postProvider = context.watch<PostProvider>();

    final trimmedQuery = _query.trim().toLowerCase();
    final filteredPosts = trimmedQuery.isEmpty
        ? postProvider.posts
        : postProvider.posts.where((post) {
            final caption = post.caption.toLowerCase();
            final username = (post.authorUsername ?? '').toLowerCase();
            return caption.contains(trimmedQuery) ||
                username.contains(trimmedQuery);
          }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(
                'Discover',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: textTheme.bodyLarge?.color,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: CupertinoSearchTextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                backgroundColor: colorScheme.secondary,
                borderRadius: BorderRadius.circular(12),
                placeholder: 'Search posts or users...',
                placeholderStyle: TextStyle(
                  color: textTheme.bodySmall?.color,
                ),
                itemColor: textTheme.bodyMedium?.color ?? Colors.grey,
                style: TextStyle(color: textTheme.bodyMedium?.color),
              ),
            ),
            Expanded(
              child: postProvider.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredPosts.isEmpty
                      ? Center(
                          child: Text(
                            trimmedQuery.isEmpty
                                ? 'No posts to discover yet.'
                                : 'No matching posts found.',
                            style: TextStyle(color: textTheme.bodySmall?.color),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 90),
                          itemCount: filteredPosts.length,
                          itemBuilder: (context, index) {
                            return PostWidget(post: filteredPosts[index]);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

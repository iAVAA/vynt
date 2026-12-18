import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:vynt/controllers/scroll_monitor.dart';
import 'package:vynt/providers/auth_provider.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/screens/subscreens/profile_subscreens/settings.dart';
import 'package:vynt/utils/app_routes.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';
import 'edit_profile_page.dart';

class Profile extends StatelessWidget {
  const Profile({super.key});

  @override
  Widget build(BuildContext context) {
    final scrollMonitor = Provider.of<ScrollMonitor>(context, listen: false);
    final authProvider = context.watch<AuthProvider>();
    final postProvider = context.watch<PostProvider>();
    final user = authProvider.currentUserModel;
    final userPosts = user == null
        ? const []
        : postProvider.posts.where((p) => p.authorId == user.uid).toList();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        key: const PageStorageKey('profile'),
        controller: scrollMonitor.getScrollController('profile'),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            backgroundColor: Colors.transparent,
            forceMaterialTransparency: true,
            pinned: true,
            title: Text(
              'Profile',
              style: TextStyle(
                color: textTheme.bodyLarge?.color,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                icon: Icon(
                  CupertinoIcons.settings,
                  color: textTheme.bodyLarge?.color,
                ),
                onPressed: () => Navigator.push(
                  context,
                  roundedPageRoute(const SettingsPage()),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Column(
              children: [
                const SizedBox(height: 16),
                // Avatar with gradient border
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        colorScheme.tertiary,
                        colorScheme.primary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: SafeNetworkAvatar(
                    imageUrl: user?.profileImageUrl,
                    radius: 52,
                    backgroundColor: colorScheme.secondary,
                    fallback: Icon(
                      Icons.person_rounded,
                      color: colorScheme.primary.withValues(alpha: 0.5),
                      size: 56,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  user?.name ?? 'Loading...',
                  style: TextStyle(
                    color: textTheme.bodyLarge?.color,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '@${user?.username ?? 'username'} · ${user?.bio ?? 'Music lover'}',
                  style: TextStyle(
                    color: textTheme.bodySmall?.color,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StatItem(
                        count: '${userPosts.length}',
                        label: 'Posts',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      roundedPageRoute(const EditProfilePage()),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textTheme.bodyLarge?.color,
                      side: BorderSide(color: colorScheme.secondary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      minimumSize: const Size(double.infinity, 38),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text(
                      'Edit Profile',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Divider(
                  color: colorScheme.secondary.withValues(alpha: 0.5),
                  thickness: 0.5,
                ),
              ],
            ),
          ),
          if (userPosts.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    'No posts yet.',
                    style: TextStyle(color: textTheme.bodySmall?.color),
                  ),
                ),
              ),
            )
          else
            SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final post = userPosts[index];
                  return Container(
                    margin: const EdgeInsets.all(1),
                    color: colorScheme.secondary,
                    child: SafeNetworkImage(
                      imageUrl: post.postImageUrl,
                      fit: BoxFit.cover,
                      fallback: Image.asset(
                        'assets/test_pictures/test_post.webp',
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
                childCount: userPosts.length,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 90)),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String count;
  final String label;

  const _StatItem({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count,
          style: TextStyle(
            color: Theme.of(context).textTheme.bodyLarge?.color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).textTheme.bodySmall?.color,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

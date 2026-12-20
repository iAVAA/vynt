import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/users_repo.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import 'profile_screen.dart';

class FollowListScreen extends StatelessWidget {
  const FollowListScreen({super.key, required this.uid, required this.followers});
  final String uid;
  final bool followers;

  Future<List<AppUser>> _load(UsersRepo users) async {
    final ids = followers ? await users.followerIds(uid) : await users.followingIds(uid).first;
    final map = await users.getMany(ids);
    return ids.map((i) => map[i]).whereType<AppUser>().toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(followers ? 'Followers' : 'Following')),
      body: FutureBuilder<List<AppUser>>(
        future: _load(context.read<UsersRepo>()),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.group_outlined,
              title: followers ? 'No followers yet' : 'Not following anyone yet',
              message: followers ? null : 'Find people in Discover.',
            );
          }
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, i) {
              final u = list[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page, vertical: 2),
                leading: Avatar(user: u, size: 48, showLive: true),
                title: Text(u.displayName, style: t.titleMedium),
                subtitle: Text(u.handle, style: t.bodySmall),
                trailing: FollowButton(uid: u.uid, compact: true),
                onTap: () => push(context, ProfileScreen(uid: u.uid)),
              );
            },
          );
        },
      ),
    );
  }
}

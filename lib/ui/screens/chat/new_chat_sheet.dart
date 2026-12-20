import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/chats_repo.dart';
import '../../../data/models.dart';
import '../../../data/users_repo.dart';
import '../../../state/session.dart';
import '../../../theme/tokens.dart';
import '../../nav.dart';
import '../../widgets/avatar.dart';
import 'chat_screen.dart';

class NewChatSheet extends StatefulWidget {
  const NewChatSheet({super.key});

  @override
  State<NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends State<NewChatSheet> {
  final _q = TextEditingController();
  Timer? _debounce;
  late Future<List<AppUser>> _results = _following();

  Future<List<AppUser>> _following() async {
    final users = context.read<UsersRepo>();
    final ids = await users.followingIds(context.read<Session>().uid!).first;
    final map = await users.getMany(ids);
    return ids.map((i) => map[i]).whereType<AppUser>().toList();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _open(AppUser u) async {
    final me = context.read<Session>().uid!;
    final nav = Navigator.of(context);
    final id = await context.read<ChatsRepo>().openWith(me, u.uid);
    nav.pop();
    if (nav.mounted) push(nav.context, ChatScreen(chatId: id, other: u));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final me = context.read<Session>().uid;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
            child: TextField(
              controller: _q,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Search by username', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), () {
                  setState(() => _results = v.trim().isEmpty ? _following() : context.read<UsersRepo>().search(v));
                });
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AppUser>>(
              future: _results,
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data!.where((u) => u.uid != me).toList();
                if (list.isEmpty) {
                  return Center(child: Text('Search for someone by username.', style: t.bodyMedium));
                }
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: VyntSpace.page),
                    leading: Avatar(user: list[i], size: 44),
                    title: Text(list[i].displayName, style: t.titleMedium),
                    subtitle: Text(list[i].handle, style: t.bodySmall),
                    onTap: () => _open(list[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

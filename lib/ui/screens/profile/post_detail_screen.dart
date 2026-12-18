import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/models.dart';
import '../../../data/users_repo.dart';
import '../feed/post_card.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.post});
  final Post post;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.post.author == null) {
      context.read<UsersRepo>().get(widget.post.authorId).then((u) {
        if (mounted) setState(() => widget.post.author = u);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post')),
      body: ListView(children: [PostCard(post: widget.post), const SizedBox(height: 160)]),
    );
  }
}

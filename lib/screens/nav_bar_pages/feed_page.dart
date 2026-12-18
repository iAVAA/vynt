import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:vynt/screens/subscreens/message_page.dart';
import 'package:vynt/widgets/nav_bar_widgets/application_bar.dart';
import 'package:vynt/controllers/scroll_monitor.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/post_widget.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/story_box_widget.dart';
import 'package:vynt/constants/constants.dart' as constants;
import 'package:vynt/providers/post_provider.dart';

class Feed extends StatefulWidget {
  const Feed({super.key});

  @override
  State<Feed> createState() => _FeedState();
}

class _FeedState extends State<Feed> {
  late final PageController _pageController;
  ScrollMonitor? _scrollMonitor;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _pageController.addListener(_onHorizontalScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollMonitor ??= Provider.of<ScrollMonitor>(context, listen: false);
  }

  void _onHorizontalScroll() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page ?? 0.0;
    _scrollMonitor?.setHorizontalPageProgress(page);
  }

  @override
  void dispose() {
    _pageController.removeListener(_onHorizontalScroll);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scrollMonitor = Provider.of<ScrollMonitor>(context, listen: false);

    return Scaffold(
      extendBody: true,
      body: PageView(
        controller: _pageController,
        physics: const PageScrollPhysics().applyTo(
          const ClampingScrollPhysics(),
        ),
        scrollDirection: Axis.horizontal,
        children: [
          _buildFeedContent(context, scrollMonitor),
          MessagePage(pageController: _pageController),
        ],
      ),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    );
  }

  Widget _buildFeedContent(BuildContext context, ScrollMonitor scrollMonitor) {
    final feedScrollController = scrollMonitor.getScrollController('feed');
    final postProvider = context.watch<PostProvider>();
    return RefreshIndicator(
      onRefresh: () => postProvider.fetchPosts(),
      child: CustomScrollView(
        key: const PageStorageKey('feed'),
        controller: feedScrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          ApplicationBar(
            title: constants.appName,
            scrollController: feedScrollController,
            pageController: _pageController,
          ),
          const SliverToBoxAdapter(child: StoryBoxRow()),
          const SliverPadding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
          ),
          postProvider.isLoading
              ? const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              : SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return RepaintBoundary(
                        child: PostWidget(post: postProvider.posts[index]),
                      );
                    },
                    childCount: postProvider.posts.length,
                  ),
                ),
          const SliverPadding(
            padding: EdgeInsets.only(bottom: 90),
          ),
        ],
      ),
    );
  }
}

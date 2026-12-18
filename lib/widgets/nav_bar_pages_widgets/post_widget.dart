import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:vynt/controllers/animation_controller.dart';
import 'package:vynt/models/comment_model.dart';
import 'package:vynt/models/post_model.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';
import 'package:vynt/widgets/nav_bar_pages_widgets/comments_bottom_sheet.dart';

class PostWidget extends StatefulWidget {
  final PostModel post;

  const PostWidget({required this.post, super.key});

  @override
  State<PostWidget> createState() => _PostWidgetState();
}

class _PostWidgetState extends State<PostWidget> {
  void _handleDoubleTapLike() {
    Provider.of<PostProvider>(context, listen: false).likePost(widget.post.id);
  }

  void _handleLikeToggle() {
    Provider.of<PostProvider>(context, listen: false).toggleLike(widget.post.id);
  }

  void _handleShare() {
    final author = widget.post.authorUsername ?? 'Someone';
    final caption = widget.post.caption;
    SharePlus.instance.share(ShareParams(text: '$author on Vynt: $caption', subject: 'Vynt Post'));
  }

  void _openComments() {
    showCommentsBottomSheet(context, widget.post.id);
  }

  String _formatTimestamp(DateTime? createdAt) {
    if (createdAt == null) return 'Just now';
    final diff = DateTime.now().difference(createdAt);
    if (diff.inDays > 7) {
      return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
    }
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PostProvider>(
      builder: (context, postProvider, child) {
        final isLiked = postProvider.isPostLiked(widget.post.id);
        final likeCount = widget.post.likeCount;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserInfoRow(post: widget.post),
              const SizedBox(height: 10),
              PostImage(
                post: widget.post,
                isLiked: isLiked,
                onDoubleTapLike: _handleDoubleTapLike,
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<CommentModel>>(
                stream: postProvider.getCommentsStream(widget.post.id),
                builder: (context, snapshot) {
                  final commentCount = snapshot.data?.length ?? 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PostActions(
                        isLiked: isLiked,
                        likeCount: likeCount,
                        commentCount: commentCount,
                        onLikeToggle: _handleLikeToggle,
                        onCommentTap: _openComments,
                        onShare: _handleShare,
                      ),
                      const SizedBox(height: 4),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${widget.post.authorUsername ?? 'User'} ',
                              style: TextStyle(
                                color: Theme.of(context).textTheme.bodyLarge?.color,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            TextSpan(
                              text: widget.post.caption,
                              style: TextStyle(
                                color: Theme.of(context).textTheme.bodyMedium?.color,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: _openComments,
                        child: Text(
                          commentCount > 0
                              ? 'View all $commentCount ${commentCount == 1 ? 'comment' : 'comments'}'
                              : 'Add a comment...',
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 3),
              Text(
                _formatTimestamp(widget.post.createdAt),
                style: TextStyle(
                  color: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.color
                      ?.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 16),
              Divider(
                color: Theme.of(context)
                    .colorScheme
                    .secondary
                    .withValues(alpha: 0.5),
                thickness: 0.5,
              ),
            ],
          ),
        );
      },
    );
  }
}

class UserInfoRow extends StatelessWidget {
  final PostModel post;

  const UserInfoRow({required this.post, super.key});

  void _showPostOptions(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isOwner = FirebaseAuth.instance.currentUser?.uid == post.authorId;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: colorScheme.secondary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Icon(CupertinoIcons.share, color: textTheme.bodyLarge?.color),
              title: Text(
                'Share',
                style: TextStyle(color: textTheme.bodyLarge?.color),
              ),
              onTap: () {
                Navigator.pop(sheetCtx);
                final author = post.authorUsername ?? 'Someone';
                SharePlus.instance.share(ShareParams(text: '$author on Vynt: ${post.caption}', subject: 'Vynt Post'));
              },
            ),
            ListTile(
              leading: Icon(CupertinoIcons.doc_on_doc, color: textTheme.bodyLarge?.color),
              title: Text(
                'Copy caption',
                style: TextStyle(color: textTheme.bodyLarge?.color),
              ),
              onTap: () {
                Clipboard.setData(ClipboardData(text: post.caption));
                Navigator.pop(sheetCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Caption copied')),
                );
              },
            ),
            if (isOwner)
              ListTile(
                leading: const Icon(CupertinoIcons.trash, color: Colors.red),
                title: const Text(
                  'Delete post',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final confirmed = await showCupertinoDialog<bool>(
                    context: context,
                    builder: (dialogCtx) => CupertinoAlertDialog(
                      title: const Text('Delete Post'),
                      content: const Text('Are you sure you want to delete this post?'),
                      actions: [
                        CupertinoDialogAction(
                          child: const Text('Cancel'),
                          onPressed: () => Navigator.pop(dialogCtx, false),
                        ),
                        CupertinoDialogAction(
                          isDestructiveAction: true,
                          child: const Text('Delete'),
                          onPressed: () => Navigator.pop(dialogCtx, true),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    await context.read<PostProvider>().deletePost(post.id);
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subtitle = (post.trackTitle != null && post.trackTitle!.isNotEmpty)
        ? 'Listening to ${post.trackTitle}'
        : 'Listening now';

    return Row(
      children: [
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
          padding: const EdgeInsets.all(2),
          child: SafeNetworkAvatar(
            imageUrl: post.authorProfileImageUrl,
            radius: 18,
            backgroundColor: colorScheme.secondary,
            fallback: Image.asset(
              'assets/test_pictures/test_post.webp',
              width: 36,
              height: 36,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.authorUsername ?? 'User',
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.more_horiz,
            color: Theme.of(context).iconTheme.color,
          ),
          onPressed: () => _showPostOptions(context),
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
        ),
      ],
    );
  }
}

class PostImage extends StatefulWidget {
  final PostModel post;
  final bool isLiked;
  final VoidCallback onDoubleTapLike;

  const PostImage({
    required this.post,
    required this.onDoubleTapLike,
    required this.isLiked,
    super.key,
  });

  @override
  State<PostImage> createState() => _PostImageState();
}

class _PostImageState extends State<PostImage> with TickerProviderStateMixin {
  late TransformationController _transformationController;
  late AnimationController _zoomAnimationController;
  late AnimationController _heartAnimationController;
  late AnimationController _heartOpacityController;
  late Animation<double> _heartScaleAnimation;
  late Animation<double> _heartOpacityAnimation;
  Animation<Matrix4>? _zoomAnimation;

  bool _showHeartOverlay = false;
  Offset _heartPosition = Offset.zero;

  // Draggable, toggleable & 3D-tiltable vinyl card state (#25, #55)
  bool _showMusicCard = true;
  Offset _cardOffset = Offset.zero;
  double _tiltX = 0.0;
  double _tiltY = 0.0;

  @override
  void initState() {
    super.initState();

    _transformationController = TransformationController();

    _zoomAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(() {
        _transformationController.value = _zoomAnimation!.value;
      });

    _heartAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _heartOpacityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _heartScaleAnimation = TweenSequence([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.3), weight: 30),
      TweenSequenceItem(tween: Tween<double>(begin: 1.3, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.0), weight: 30),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(CurvedAnimation(
      parent: _heartAnimationController,
      curve: Curves.easeOut,
    ))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _showHeartOverlay = false;
          });
        }
      });

    _heartOpacityAnimation = TweenSequence([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.0), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(CurvedAnimation(
      parent: _heartOpacityController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _zoomAnimationController.dispose();
    _heartAnimationController.dispose();
    _heartOpacityController.dispose();
    super.dispose();
  }

  void _onInteractionEnd(ScaleEndDetails details) {
    if (_transformationController.value != Matrix4.identity()) {
      _zoomAnimation = Matrix4Tween(
        begin: _transformationController.value,
        end: Matrix4.identity(),
      ).animate(CurvedAnimation(
        parent: _zoomAnimationController,
        curve: Curves.easeOut,
      ));
      _zoomAnimationController.forward(from: 0);
    }
  }

  void _handleDoubleTap(TapDownDetails details) {
    HapticFeedback.mediumImpact();
    widget.onDoubleTapLike();

    setState(() {
      _showHeartOverlay = true;
      _heartPosition = details.localPosition;
    });

    _heartAnimationController.forward(from: 0.0);
    _heartOpacityController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDx = (constraints.maxWidth - 200) / 2;
        const maxDy = (300.0 - 200.0) / 2;

        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _showMusicCard = !_showMusicCard);
            },
            onDoubleTapDown: _handleDoubleTap,
            onDoubleTap: () {},
            child: Stack(
              children: [
                // Main interactive image
                InteractiveViewer(
                  transformationController: _transformationController,
                  onInteractionEnd: _onInteractionEnd,
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: SizedBox(
                    height: 300,
                    width: double.infinity,
                    child: SafeNetworkImage(
                      imageUrl: widget.post.postImageUrl,
                      height: 300,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      fallback: Image.asset(
                        'assets/test_pictures/test_post.webp',
                        height: 300,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),

                // Draggable, 3D-tiltable & toggleable vinyl music card overlay
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !_showMusicCard,
                    child: Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: _showMusicCard ? 1.0 : 0.0,
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 220),
                          scale: _showMusicCard ? 1.0 : 0.85,
                          child: Transform.translate(
                            offset: _cardOffset,
                            child: MouseRegion(
                              onHover: (event) {
                                final dx = (event.localPosition.dx - 100) / 100;
                                final dy = (event.localPosition.dy - 100) / 100;
                                setState(() {
                                  _tiltY = dx * 0.16;
                                  _tiltX = -dy * 0.16;
                                });
                              },
                              onExit: (_) {
                                setState(() {
                                  _tiltX = 0.0;
                                  _tiltY = 0.0;
                                });
                              },
                              child: GestureDetector(
                                onPanUpdate: (details) {
                                  setState(() {
                                    _cardOffset = Offset(
                                      (_cardOffset.dx + details.delta.dx)
                                          .clamp(-maxDx, maxDx),
                                      (_cardOffset.dy + details.delta.dy)
                                          .clamp(-maxDy, maxDy),
                                    );
                                    _tiltY = (details.delta.dx * 0.025)
                                        .clamp(-0.22, 0.22);
                                    _tiltX = (-details.delta.dy * 0.025)
                                        .clamp(-0.22, 0.22);
                                  });
                                },
                                onPanEnd: (_) {
                                  setState(() {
                                    _tiltX = 0.0;
                                    _tiltY = 0.0;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 120),
                                  transformAlignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.001)
                                    ..rotateX(_tiltX)
                                    ..rotateY(_tiltY),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 10.0,
                                        sigmaY: 10.0,
                                      ),
                                      child: Container(
                                        width: 200,
                                        height: 200,
                                        decoration: BoxDecoration(
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.25),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.18),
                                            width: 1,
                                          ),
                                        ),
                                        child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Image.asset(
                                              'assets/arts/vinyl_art.png',
                                              width: 200,
                                              height: 270,
                                            ),
                                            Positioned(
                                              bottom: 80,
                                              right: 58,
                                              child: ClipOval(
                                                child: SafeNetworkImage(
                                                  imageUrl:
                                                      widget.post.coverArtUrl,
                                                  width: 32,
                                                  height: 32,
                                                  fit: BoxFit.cover,
                                                  fallback: Image.asset(
                                                    'assets/test_pictures/cover_art/1.jpeg',
                                                    width: 32,
                                                    height: 32,
                                                    fit: BoxFit.cover,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Image.asset(
                                              'assets/arts/cover_art.png',
                                              width: 200,
                                              height: 270,
                                            ),
                                            Positioned(
                                              right: 72,
                                              bottom: 50,
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                                child: SafeNetworkImage(
                                                  imageUrl:
                                                      widget.post.coverArtUrl,
                                                  width: 93,
                                                  height: 93,
                                                  fit: BoxFit.cover,
                                                  fallback: Image.asset(
                                                    'assets/test_pictures/cover_art/1.jpeg',
                                                    width: 93,
                                                    height: 93,
                                                    fit: BoxFit.cover,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (widget.post.trackTitle != null)
                                              Positioned(
                                                bottom: 8,
                                                left: 8,
                                                right: 8,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withValues(alpha: 0.55),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    widget.post.trackArtist !=
                                                            null
                                                        ? '${widget.post.trackTitle} · ${widget.post.trackArtist}'
                                                        : widget
                                                            .post.trackTitle!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Subtle hint pill when card is hidden
                if (!_showMusicCard)
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.music_note,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Show track',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Heart overlay animation at tap position
                if (_showHeartOverlay)
                  Positioned(
                    left: _heartPosition.dx - 45,
                    top: _heartPosition.dy - 45,
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _heartAnimationController,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _heartOpacityAnimation.value,
                            child: Transform.scale(
                              scale: _heartScaleAnimation.value,
                              child: Icon(
                                Icons.favorite,
                                color: Colors.white.withValues(alpha: 0.95),
                                size: 90,
                                shadows: [
                                  Shadow(
                                    color: colorScheme.tertiary
                                        .withValues(alpha: 0.8),
                                    blurRadius: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PostActions extends StatefulWidget {
  final bool isLiked;
  final int likeCount;
  final int commentCount;
  final VoidCallback onLikeToggle;
  final VoidCallback onCommentTap;
  final VoidCallback onShare;

  const PostActions({
    required this.isLiked,
    required this.likeCount,
    required this.commentCount,
    required this.onLikeToggle,
    required this.onCommentTap,
    required this.onShare,
    super.key,
  });

  @override
  State<PostActions> createState() => _PostActionsState();
}

class _PostActionsState extends State<PostActions>
    with TickerProviderStateMixin {
  bool _isBookmarked = false;
  late IconAnimationController _iconAnimationController;
  late AnimationController _likeCountController;
  late Animation<Offset> _likeCountAnimation;

  @override
  void initState() {
    super.initState();
    _iconAnimationController = IconAnimationController(vsync: this);
    _iconAnimationController.initLikeAnimation();
    _iconAnimationController.initBookmarkAnimation();

    _likeCountController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _likeCountAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _likeCountController,
      curve: Curves.easeOut,
    ));
    _likeCountController.value = 1.0;
  }

  @override
  void didUpdateWidget(PostActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.likeCount != widget.likeCount) {
      _likeCountController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _iconAnimationController.dispose();
    _likeCountController.dispose();
    super.dispose();
  }

  void _onLikeButtonPressed() {
    HapticFeedback.lightImpact();
    widget.onLikeToggle();
    _iconAnimationController.playLikeAnimation();
  }

  void _onBookmarkButtonPressed() {
    HapticFeedback.lightImpact();
    setState(() {
      _isBookmarked = !_isBookmarked;
    });
    _iconAnimationController.playBookmarkAnimation();
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}M';
    } else if (number >= 10000) {
      return '${(number / 1000).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}K';
    } else if (number >= 1000) {
      final str = number.toString();
      return '${str.substring(0, str.length - 3)}.${str.substring(str.length - 3)}';
    }
    return number.toString();
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = Theme.of(context).iconTheme.color;
    final textStyle = TextStyle(
      color: Theme.of(context).textTheme.bodyMedium?.color,
      fontWeight: FontWeight.w600,
      fontSize: 14,
    );

    return Padding(
      padding: const EdgeInsets.only(left: 4.0, right: 4.0, top: 4.0, bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Like Button
          GestureDetector(
            onTap: _onLikeButtonPressed,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: _iconAnimationController.likeAnimation,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: child,
                      ),
                      child: Icon(
                        widget.isLiked
                            ? Icons.favorite
                            : Icons.favorite_border_outlined,
                        key: ValueKey(widget.isLiked),
                        color: widget.isLiked
                            ? Theme.of(context).colorScheme.tertiary
                            : iconColor,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SlideTransition(
                    position: _likeCountAnimation,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _formatNumber(widget.likeCount),
                        key: ValueKey(widget.likeCount),
                        style: textStyle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Comment Button
          GestureDetector(
            onTap: widget.onCommentTap,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.chat_bubble, color: iconColor, size: 24),
                  const SizedBox(width: 6),
                  Text(_formatNumber(widget.commentCount), style: textStyle),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Share Button
          GestureDetector(
            onTap: widget.onShare,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Icon(CupertinoIcons.paperplane, color: iconColor, size: 24),
            ),
          ),

          const Spacer(),

          // Bookmark Button
          GestureDetector(
            onTap: _onBookmarkButtonPressed,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: ScaleTransition(
                scale: _iconAnimationController.bookmarkAnimation,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: child,
                  ),
                  child: Icon(
                    _isBookmarked
                        ? CupertinoIcons.add_circled_solid
                        : CupertinoIcons.add_circled,
                    key: ValueKey(_isBookmarked),
                    color: _isBookmarked
                        ? Theme.of(context).colorScheme.tertiary
                        : iconColor,
                    size: 26,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

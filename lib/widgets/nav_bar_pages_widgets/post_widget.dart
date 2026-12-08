import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:vynt/controllers/animation_controller.dart';
import 'package:vynt/models/post_model.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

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
    Share.share('$author on Vynt: $caption', subject: 'Vynt Post');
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
              PostActions(
                isLiked: isLiked,
                likeCount: likeCount,
                onLikeToggle: _handleLikeToggle,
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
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
        Column(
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
              'Listening now',
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 11,
              ),
            ),
          ],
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: GestureDetector(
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

            // Music card overlay (centered)
            Positioned.fill(
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.15),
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
                                imageUrl: widget.post.coverArtUrl,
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
                              borderRadius: BorderRadius.circular(2),
                              child: SafeNetworkImage(
                                imageUrl: widget.post.coverArtUrl,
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
                        ],
                      ),
                    ),
                  ),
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
                                color: Theme.of(context)
                                    .colorScheme
                                    .tertiary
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
  }
}

class PostActions extends StatefulWidget {
  final bool isLiked;
  final int likeCount;
  final VoidCallback onLikeToggle;
  final VoidCallback onShare;

  const PostActions({
    required this.isLiked,
    required this.likeCount,
    required this.onLikeToggle,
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

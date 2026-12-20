import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

/// Album art with a soft placeholder and memory-friendly decoding: the image
/// is decoded at the size it's shown, not at its full 1000px.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.url,
    this.size,
    this.radius = VyntRadii.sm,
    this.seed = '',
    this.circle = false,
  });

  final String? url;
  final double? size;
  final double radius;
  final String seed;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(seed: seed);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget img = (url == null || url!.isEmpty)
        ? placeholder
        : CachedNetworkImage(
            imageUrl: url!,
            fit: BoxFit.cover,
            memCacheWidth: size == null ? null : (size! * dpr).round(),
            fadeInDuration: const Duration(milliseconds: 180),
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          );
    img = SizedBox(width: size, height: size, child: img);
    return circle
        ? ClipOval(child: img)
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.seed});
  final String seed;

  @override
  Widget build(BuildContext context) {
    // Stay inside the brand's violet → magenta range.
    final hue = 262 + (seed.hashCode % 70).abs().toDouble();
    final a = HSLColor.fromAHSL(1, hue, 0.5, 0.34).toColor();
    final b = HSLColor.fromAHSL(1, (hue + 24) % 360, 0.6, 0.16).toColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [a, b], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Center(
        child: Icon(Icons.album_rounded, color: VyntColors.haze.withValues(alpha: 0.35)),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Returns null if [url] is null, empty, or points to the broken placeholder bucket.
String? sanitizeImageUrl(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty || trimmed.contains('vynt-placeholder')) {
    return null;
  }
  return trimmed;
}

/// Network image with built-in URL sanitization and error fallback so failed
/// network/CORS/404 loads never throw uncaught ImageCodecException errors.
class SafeNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget fallback;

  const SafeNetworkImage({
    super.key,
    required this.imageUrl,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final validUrl = sanitizeImageUrl(imageUrl);
    if (validUrl == null) return fallback;

    if (validUrl.startsWith('asset:')) {
      final assetPath = validUrl.substring('asset:'.length);
      return Image.asset(
        assetPath,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return CachedNetworkImage(
      imageUrl: validUrl,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

/// Circular avatar that safely loads a network image or displays a fallback.
class SafeNetworkAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Widget fallback;

  const SafeNetworkAvatar({
    super.key,
    required this.imageUrl,
    required this.radius,
    required this.fallback,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? Theme.of(context).colorScheme.secondary,
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeNetworkImage(
        imageUrl: imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        fallback: Center(child: fallback),
      ),
    );
  }
}

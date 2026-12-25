import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Cached network image with a neutral placeholder and an icon fallback.
class NetImage extends StatelessWidget {
  /// Tests set this to true so no image is fetched (the cache manager needs
  /// platform plugins that are not available under `flutter test`).
  static bool disableNetwork = false;

  const NetImage({
    super.key,
    required this.url,
    required this.size,
    this.circle = false,
    this.radius = 6,
    this.fallbackIcon = Icons.shield_outlined,
    this.fit = BoxFit.contain,
  });

  final String? url;
  final double size;
  final bool circle;
  final double radius;
  final IconData fallbackIcon;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
      child: Icon(fallbackIcon, size: size * 0.6, color: scheme.onSurfaceVariant),
    );
    final u = url;
    if (u == null || u.isEmpty || disableNetwork) return fallback;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final image = CachedNetworkImage(
      imageUrl: u,
      width: size,
      height: size,
      fit: fit,
      memCacheWidth: (size * dpr).round().clamp(16, 600),
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => SizedBox(width: size, height: size),
      errorWidget: (_, _, _) => fallback,
    );
    if (circle) return ClipOval(child: image);
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}

/// Club crest (or flag for national teams).
class TeamBadge extends StatelessWidget {
  const TeamBadge({super.key, required this.url, this.size = 24});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) => NetImage(url: url, size: size, radius: 3, fallbackIcon: Icons.shield_outlined);
}

/// Round player photo.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.url, this.size = 40});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) =>
      NetImage(url: url, size: size, circle: true, fit: BoxFit.cover, fallbackIcon: Icons.person);
}

/// Small rectangular country flag.
class FlagImage extends StatelessWidget {
  const FlagImage({super.key, required this.url, this.width = 20});

  final String? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (NetImage.disableNetwork) return SizedBox(width: width, height: width * 0.7);
    if (url == null) {
      return Icon(Icons.public, size: width * 0.9, color: Theme.of(context).colorScheme.onSurfaceVariant);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: width,
        height: width * 0.7,
        fit: BoxFit.cover,
        memCacheWidth: (width * 3).round(),
        errorWidget: (_, _, _) => SizedBox(width: width, height: width * 0.7),
        placeholder: (_, _) => SizedBox(width: width, height: width * 0.7),
      ),
    );
  }
}

import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/prism_theme.dart';

/// Media type used to determine the semantic fallback icon and styling.
enum ArtworkType { song, album, artist, playlist }

/// Artwork thumbnail with a quiet fallback. The only image widget pages
/// should use directly.
class PrismArtwork extends StatelessWidget {
  const PrismArtwork({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.type = ArtworkType.song,
    this.isCircular = false,
    this.onLoadError,
  });

  final String url;
  final double? width;
  final double? height;
  final double? borderRadius;
  final BoxFit fit;
  final ArtworkType type;
  final bool isCircular;
  final VoidCallback? onLoadError;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (isCircular ? 999.0 : PrismRadius.sm);
    final fallback = _ArtworkFallback(
      type: type,
      borderRadius: radius,
      isCircular: isCircular,
    );

    final Widget fallbackWidget = SizedBox(
      width: width,
      height: height,
      child: fallback,
    );

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheW = (width != null && width!.isFinite && width! > 0)
        ? (width! * dpr).round()
        : null;
    final cacheH = (height != null && height!.isFinite && height! > 0)
        ? (height! * dpr).round()
        : null;

    final Widget image;
    if (url.isEmpty) {
      image = fallbackWidget;
    } else if (_isLocalArtwork(url)) {
      final file = _resolveLocalFile(url);
      image = file == null
          ? fallbackWidget
          : Image.file(
              file,
              fit: fit,
              width: width,
              height: height,
              cacheWidth: cacheW,
              cacheHeight: cacheH,
              errorBuilder: (_, __, ___) => fallbackWidget,
            );
    } else {
      image = CachedNetworkImage(
        imageUrl: url,
        errorListener: onLoadError == null ? null : (_) => onLoadError!(),
        fit: fit,
        width: width,
        height: height,
        memCacheWidth: cacheW,
        memCacheHeight: cacheH,
        placeholder: (_, __) => fallbackWidget,
        errorWidget: (_, __, ___) => fallbackWidget,
      );
    }

    if (isCircular) {
      return ClipOval(child: image);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }

  static bool _isLocalArtwork(String raw) {
    if (kIsWeb) return false;
    final trimmed = raw.trim();
    if (trimmed.startsWith('file://')) return true;
    return trimmed.startsWith('/') ||
        RegExp(r'^[A-Za-z]:[\\/]').hasMatch(trimmed);
  }

  static File? _resolveLocalFile(String raw) {
    try {
      final trimmed = raw.trim();
      if (trimmed.startsWith('file://')) {
        return File.fromUri(Uri.parse(trimmed));
      }
      return File(trimmed);
    } catch (_) {
      return null;
    }
  }
}

class _ArtworkFallback extends StatelessWidget {
  const _ArtworkFallback({
    required this.type,
    required this.borderRadius,
    this.isCircular = false,
  });

  final ArtworkType type;
  final double borderRadius;
  final bool isCircular;

  IconData get _icon {
    switch (type) {
      case ArtworkType.artist:
        return Icons.person_rounded;
      case ArtworkType.album:
        return Icons.album_rounded;
      case ArtworkType.playlist:
        return Icons.queue_music_rounded;
      case ArtworkType.song:
        return Icons.music_note_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.prismSpec;
    // A hairline-tinted surface keeps artwork slots quiet: the grid reads
    // as texture, not as a wall of loud fallback tiles.
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: spec.skeletonBase,
        border: Border.all(color: spec.hairline, width: 1),
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Icon(
        _icon,
        size: PrismIconSize.lg,
        color: Theme.of(
          context,
        ).colorScheme.onSurfaceVariant.withValues(alpha: .5),
      ),
    );
  }
}

/// The spectrum logo mark — the one place gradients are allowed.
class PrismLogoMark extends StatelessWidget {
  const PrismLogoMark({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PrismMarkPainter(Theme.of(context).colorScheme.primary),
    );
  }
}

class _PrismMarkPainter extends CustomPainter {
  const _PrismMarkPainter(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final top = Offset(size.width * .5, size.height * .06);
    final left = Offset(size.width * .05, size.height * .90);
    final right = Offset(size.width * .95, size.height * .90);
    final center = Offset(size.width * .5, size.height * .62);
    final faces = [
      ([top, left, center], accent),
      ([top, center, right], Color.lerp(accent, PrismColors.ink, .35)!),
      ([left, right, center], Color.lerp(accent, PrismColors.paper, .24)!),
    ];
    for (final (points, color) in faces) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _PrismMarkPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

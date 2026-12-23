import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/prism_theme.dart';

/// Spatial frosted glass container with subtle top specular sheen,
/// soft neutral drop shadow, and opaque high-contrast fallback.
///
/// Use only where real scrolling content passes behind the surface
/// (floating dock, mini-player, pinned search header, modal sheets).
class PrismGlassSurface extends StatelessWidget {
  const PrismGlassSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding,
    this.fillOpacity,
    this.enableBlur = true,
    this.showShadow = true,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? fillOpacity;
  final bool enableBlur;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final spec = context.prismSpec;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(PrismRadius.xl);
    final sigma = (enableBlur && !PrismMotion.isReducedMotion(context))
        ? spec.blurSigma
        : 0.0;
    final fillColor = fillOpacity != null
        ? spec.glassFill.withValues(alpha: fillOpacity!)
        : spec.glassFill;

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
        border: Border.all(
          color: spec.glassHighlight,
          width: 0.75,
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            spec.glassHighlight.withValues(alpha: isDark ? 0.08 : 0.30),
            Colors.transparent,
          ],
          stops: const [0.0, 0.35],
        ),
      ),
      child: child,
    );

    final content = sigma <= 0.0
        ? ClipRRect(borderRadius: radius, child: inner)
        : ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: inner,
            ),
          );

    if (!showShadow) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: PrismColors.scrim.withValues(alpha: isDark ? 0.42 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: content,
    );
  }
}

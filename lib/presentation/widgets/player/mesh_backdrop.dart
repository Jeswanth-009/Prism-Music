import 'dart:math' as math;

import 'package:flutter/material.dart';

/// GPU-friendly animated 3-orb radial mesh gradient backdrop driven by
/// artwork accent colours. Automatically pauses its ticker when playback is
/// paused or when platform reduced-motion is enabled.
class MeshBackdrop extends StatefulWidget {
  const MeshBackdrop({
    super.key,
    required this.dominantColor,
    this.isPlaying = false,
  });

  final Color? dominantColor;
  final bool isPlaying;

  @override
  State<MeshBackdrop> createState() => _MeshBackdropState();
}

class _MeshBackdropState extends State<MeshBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isPlaying) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant MeshBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying ||
        widget.dominantColor != oldWidget.dominantColor) {
      if (widget.isPlaying) {
        _controller.forward(from: 0);
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final primary = widget.dominantColor ?? theme.colorScheme.primary;
    final secondary = HSLColor.fromColor(primary)
        .withHue((HSLColor.fromColor(primary).hue + 48) % 360)
        .toColor();
    final tertiary = theme.colorScheme.tertiary;

    return RepaintBoundary(
      child: TickerMode(
        enabled: widget.isPlaying && !reduceMotion,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value * 2 * math.pi;
            final dx1 = 0.25 + 0.14 * math.cos(t);
            final dy1 = 0.22 + 0.12 * math.sin(t);
            final dx2 = 0.78 + 0.12 * math.sin(t * 0.8);
            final dy2 = 0.38 + 0.15 * math.cos(t * 0.8);
            final dx3 = 0.45 + 0.16 * math.cos(t * 0.6 + 1.4);
            final dy3 = 0.78 + 0.10 * math.sin(t * 0.6 + 1.4);

            return Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: theme.colorScheme.surface),
                _OrbLayer(
                  center: Alignment(dx1 * 2 - 1, dy1 * 2 - 1),
                  color: primary.withValues(alpha: isDark ? 0.34 : 0.18),
                  radius: 1.05,
                ),
                _OrbLayer(
                  center: Alignment(dx2 * 2 - 1, dy2 * 2 - 1),
                  color: secondary.withValues(alpha: isDark ? 0.24 : 0.14),
                  radius: 0.95,
                ),
                _OrbLayer(
                  center: Alignment(dx3 * 2 - 1, dy3 * 2 - 1),
                  color: tertiary.withValues(alpha: isDark ? 0.18 : 0.10),
                  radius: 0.90,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OrbLayer extends StatelessWidget {
  const _OrbLayer({
    required this.center,
    required this.color,
    required this.radius,
  });

  final Alignment center;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: radius,
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

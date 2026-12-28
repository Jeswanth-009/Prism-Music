import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/prism_theme.dart';

/// Titling shared by the three discovery destinations. The illustration is
/// decorative and doesn't take space from accessible, reflowing labels.
class DiscoveryHeader extends StatelessWidget {
  const DiscoveryHeader({
    super.key,
    required this.title,
    required this.action,
    this.variant = 0,
  });
  final String title;
  final Widget action;
  final int variant;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(.55, -.4),
                  radius: 2.4,
                  colors: [
                    theme.colorScheme.primary.withValues(alpha: .23),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PrismSpacing.gutter,
              PrismSpacing.xs,
              PrismSpacing.md,
              PrismSpacing.xs,
            ),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        MediaQuery.sizeOf(context).width *
                        (variant == 2 ? .35 : .6),
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFamily: 'serif',
                        letterSpacing: -.8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: PrismSpacing.sm),
                Expanded(
                  flex: 4,
                  child: SizedBox(
                    height: 44,
                    child: CustomPaint(
                      painter: SoundLines(theme.colorScheme.primary, variant),
                    ),
                  ),
                ),
                action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Phase-shifted sine traces for search, stacked sleeves for library and
/// equalizer bars for charts. No animation or network work during scrolling.
class SoundLines extends CustomPainter {
  const SoundLines(this.color, this.variant);
  final Color color;
  final int variant;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final width = size.width;
    final height = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (int i = 0; i < 16; i++) {
      final t = i / 16;
      pen.color = color.withValues(alpha: .12 + .54 * t);
      if (variant % 3 == 0) {
        final path = Path()..moveTo(0, height * .5);
        for (int j = 1; j <= 64; j++) {
          final x = j / 64;
          path.lineTo(
            x * width,
            height *
                (.5 +
                    .34 *
                        math.sin(math.pi * x) *
                        math.sin(x * 7 + t * 4 + variant)),
          );
        }
        canvas.drawPath(path, pen);
      } else if (variant % 3 == 1) {
        canvas.save();
        canvas.translate(width * (.18 + t * .59), height * .5);
        canvas.rotate(-.5 + t * .85);
        final side = math.min(height * .58, width * .32);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: side, height: side),
            const Radius.circular(PrismRadius.xs),
          ),
          pen,
        );
        canvas.restore();
      } else {
        final x = width * (.06 + .92 * t);
        final y =
            height *
            (.08 +
                .31 *
                    math.sin(math.pi * t) *
                    math.sin(i * .76 + variant).abs());
        pen.strokeWidth = width * .031;
        canvas.drawLine(
          Offset(x, height * .5 - y),
          Offset(x, height * .5 + y),
          pen,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SoundLines oldDelegate) =>
      color != oldDelegate.color || variant != oldDelegate.variant;
}

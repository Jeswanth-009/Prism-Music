import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/prism_theme.dart';

/// Offline sleeve illustrations. A stable seed keeps each collection's identity
/// across rebuilds, with the active accent blended into the sky.
class RecordLandscape extends StatelessWidget {
  const RecordLandscape({super.key, required this.seed, required this.hue});
  final int seed;
  final Color hue;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _Landscape(seed, hue, Theme.of(context).colorScheme.primary),
      child: const SizedBox.expand(),
    ),
  );
}

class _Landscape extends CustomPainter {
  const _Landscape(this.seed, this.hue, this.accent);
  final int seed;
  final Color hue, accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final random = math.Random(seed);
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final paint = Paint();
    const night = PrismColors.ink;
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    final sky = mix(hue, accent, .16);
    final warm = mix(PrismColors.dataAmber, PrismColors.onScrim, .43);
    final sun = Offset(
      w * (.54 + random.nextDouble() * .29),
      h * (.24 + random.nextDouble() * .16),
    );
    canvas.save();
    canvas.clipRect(rect);
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        mix(sky, night, .54),
        sky,
        mix(sky, warm, .81),
        mix(sky, night, .64),
      ],
      stops: const [0, .35, .61, 1],
    ).createShader(rect);
    canvas.drawRect(rect, paint);
    paint.shader = RadialGradient(
      colors: [warm.withValues(alpha: .8), warm.withValues(alpha: 0)],
    ).createShader(Rect.fromCircle(center: sun, radius: h * .84));
    canvas.drawRect(rect, paint);
    paint.shader = null;
    paint.color = PrismColors.onScrim.withValues(alpha: .68);
    for (var i = 0; i < 36; i++) {
      canvas.drawCircle(
        Offset(w * random.nextDouble(), h * .35 * random.nextDouble()),
        random.nextDouble() * .85,
        paint,
      );
    }
    paint.color = mix(warm, PrismColors.onScrim, .64);
    canvas.drawCircle(sun, h * .114, paint);
    for (var layer = 0; layer < 4; layer++) {
      paint.color = mix(sky, night, .29 + layer * .21);
      final path = Path()..moveTo(0, h);
      final phase = random.nextDouble() * 6;
      for (var i = 0; i <= 84; i++) {
        final x = i / 84;
        final y =
            h *
            (.39 +
                .082 * layer +
                .11 * math.sin(x * 6 + phase) +
                .047 * math.sin(x * 17 + phase) +
                .04 * random.nextDouble());
        path.lineTo(w * x, y);
        if (seed % 4 == 1 && layer == 2 && i % 2 == 0) {
          final roof = y - h * random.nextDouble() * .27;
          path
            ..lineTo(w * x, roof)
            ..lineTo(w * (x + .023), roof)
            ..lineTo(w * (x + .023), y);
        } else if (seed % 4 == 2 && layer == 3) {
          final tip = y - h * random.nextDouble() * .23;
          path
            ..lineTo(w * x, tip)
            ..lineTo(w * (x + .017), y);
        }
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, paint);
    }
    final water = Rect.fromLTWH(0, h * .71, w, h * .29);
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [mix(sky, night, .38), night],
    ).createShader(water);
    canvas.drawRect(water, paint);
    paint.shader = null;
    for (var i = 0; i < 72; i++) {
      final t = random.nextDouble();
      final x = sun.dx + (random.nextDouble() - .5) * w * (.08 + t * .34);
      final y = h * (.71 + t * .29);
      paint.color = warm.withValues(alpha: (1 - t) * .58);
      canvas.drawLine(
        Offset(x, y),
        Offset(x + random.nextDouble() * w * .09, y),
        paint..strokeWidth = .8,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Landscape old) =>
      old.seed != seed || old.hue != hue || old.accent != accent;
}

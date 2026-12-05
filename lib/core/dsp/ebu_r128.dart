import 'dart:math' as math;
import 'dart:typed_data';

/// Implements ITU-R BS.1770-4 / EBU R128 loudness measurement in pure Dart.
///
/// Computes:
/// - Integrated Loudness (LUFS) with dual gating (-70 LUFS absolute and -10 LU relative).
/// - True Peak estimation (dBFS).
class EbuR128LoudnessMeter {
  final int sampleRate;

  // Biquad coefficients for K-weighting Stage 1 (High shelf, ~1.5 kHz)
  late final double _b0Hs, _b1Hs, _b2Hs, _a1Hs, _a2Hs;

  // Biquad coefficients for K-weighting Stage 2 (High pass RLB, ~38 Hz)
  late final double _b0Hp, _b1Hp, _b2Hp, _a1Hp, _a2Hp;

  EbuR128LoudnessMeter({this.sampleRate = 44100}) {
    if (sampleRate < 8000) {
      throw ArgumentError.value(sampleRate, 'sampleRate', 'must be >= 8000');
    }
    _initFilters();
  }

  void _initFilters() {
    final fs = sampleRate.toDouble();

    // Stage 1: High shelf filter (~4.0 dB boost at 1.5 kHz)
    final f0Hs = 1681.9744509555319;
    final gHs = 3.99984385397;
    final qHs = 0.7071752369554193;

    final kHs = math.tan(math.pi * f0Hs / fs);
    final vh = math.pow(10.0, gHs / 20.0).toDouble();
    final vb = math.pow(vh, 0.499666774155).toDouble();

    final a0Hs = 1.0 + kHs / qHs + kHs * kHs;
    _b0Hs = (vh + vb * kHs / qHs + kHs * kHs) / a0Hs;
    _b1Hs = 2.0 * (kHs * kHs - vh) / a0Hs;
    _b2Hs = (vh - vb * kHs / qHs + kHs * kHs) / a0Hs;
    _a1Hs = 2.0 * (kHs * kHs - 1.0) / a0Hs;
    _a2Hs = (1.0 - kHs / qHs + kHs * kHs) / a0Hs;

    // Stage 2: High pass filter (RLB, ~38 Hz)
    final f0Hp = 38.13547087613982;
    final qHp = 0.5003270373253953;
    final kHp = math.tan(math.pi * f0Hp / fs);

    final a0Hp = 1.0 + kHp / qHp + kHp * kHp;
    _b0Hp = 1.0 / a0Hp;
    _b1Hp = -2.0 / a0Hp;
    _b2Hp = 1.0 / a0Hp;
    _a1Hp = 2.0 * (kHp * kHp - 1.0) / a0Hp;
    _a2Hp = (1.0 - kHp / qHp + kHp * kHp) / a0Hp;
  }

  /// Computes integrated loudness in LUFS according to ITU-R BS.1770-4
  /// using a fused single-pass streaming K-weighting filter and 100ms sub-block
  /// energy accumulators (O(1) sample memory).
  /// Returns -70.0 LUFS if audio is completely silent or empty.
  double calculateIntegratedLufs(Float32List samples) {
    if (samples.isEmpty) return -70.0;

    // 400ms rectangular window with 75% overlap (100ms sub-block hop)
    final subSize = (0.100 * sampleRate).round().clamp(1, 1 << 20);
    final blockSize = subSize * 4;

    double hsS1 = 0.0, hsS2 = 0.0;
    double hpS1 = 0.0, hpS2 = 0.0;

    if (samples.length < blockSize) {
      // For very short buffers, calculate un-gated loudness in a single pass
      double sumSquares = 0.0;
      for (int i = 0; i < samples.length; i++) {
        final raw = samples[i];
        final x = raw.isFinite ? raw.toDouble() : 0.0;

        final y1 = _b0Hs * x + hsS1;
        hsS1 = _b1Hs * x - _a1Hs * y1 + hsS2;
        hsS2 = _b2Hs * x - _a2Hs * y1;

        final y2 = _b0Hp * y1 + hpS1;
        hpS1 = _b1Hp * y1 - _a1Hp * y2 + hpS2;
        hpS2 = _b2Hp * y1 - _a2Hp * y2;

        if (!hsS1.isFinite || !hsS2.isFinite || !hpS1.isFinite || !hpS2.isFinite || !y2.isFinite) {
          hsS1 = hsS2 = hpS1 = hpS2 = 0.0;
          continue;
        }
        sumSquares += y2 * y2;
      }
      final meanSquare = sumSquares / samples.length;
      if (meanSquare <= 1e-12) return -70.0;
      final lufs = -0.691 + 10.0 * (math.log(meanSquare) / math.ln10);
      return (lufs * 10).roundToDouble() / 10.0;
    }

    final subBlockCount = samples.length ~/ subSize;
    final subBlockSums = Float64List(subBlockCount);
    double subSumSq = 0.0;
    int subIdx = 0;
    int countInSub = 0;

    for (int i = 0; i < samples.length; i++) {
      final raw = samples[i];
      final x = raw.isFinite ? raw.toDouble() : 0.0;

      final y1 = _b0Hs * x + hsS1;
      hsS1 = _b1Hs * x - _a1Hs * y1 + hsS2;
      hsS2 = _b2Hs * x - _a2Hs * y1;

      final y2 = _b0Hp * y1 + hpS1;
      hpS1 = _b1Hp * y1 - _a1Hp * y2 + hpS2;
      hpS2 = _b2Hp * y1 - _a2Hp * y2;

      if (!hsS1.isFinite || !hsS2.isFinite || !hpS1.isFinite || !hpS2.isFinite || !y2.isFinite) {
        hsS1 = hsS2 = hpS1 = hpS2 = 0.0;
      } else {
        subSumSq += y2 * y2;
      }

      countInSub++;
      if (countInSub == subSize) {
        if (subIdx < subBlockCount) {
          subBlockSums[subIdx++] = subSumSq;
        }
        subSumSq = 0.0;
        countInSub = 0;
      }
    }

    final numBlocks = subBlockCount - 3;
    if (numBlocks <= 0) return -70.0;

    final invBlockSize = 1.0 / blockSize;
    final blockPowers = Float64List(numBlocks);
    for (int i = 0; i < numBlocks; i++) {
      blockPowers[i] =
          (subBlockSums[i] + subBlockSums[i + 1] + subBlockSums[i + 2] + subBlockSums[i + 3]) *
          invBlockSize;
    }

    // Step 1: Absolute threshold gating at -70 LUFS
    final absoluteThreshold = math.pow(10.0, (-70.0 + 0.691) / 10.0).toDouble();
    double sumAboveAbs = 0.0;
    int countAboveAbs = 0;
    for (int i = 0; i < numBlocks; i++) {
      final z = blockPowers[i];
      if (z > absoluteThreshold) {
        sumAboveAbs += z;
        countAboveAbs++;
      }
    }

    if (countAboveAbs == 0) return -70.0;

    // Mean power of blocks above absolute threshold
    final meanAboveAbs = sumAboveAbs / countAboveAbs;

    // Step 2: Relative threshold gating at 10 LU below the absolute-gated loudness
    final relativeThreshold = meanAboveAbs * 0.1;
    double sumAboveRel = 0.0;
    int countAboveRel = 0;
    for (int i = 0; i < numBlocks; i++) {
      final z = blockPowers[i];
      if (z > absoluteThreshold && z > relativeThreshold) {
        sumAboveRel += z;
        countAboveRel++;
      }
    }

    if (countAboveRel == 0) return -70.0;

    final finalMean = sumAboveRel / countAboveRel;
    if (finalMean <= 1e-12) return -70.0;

    final lufs = -0.691 + 10.0 * (math.log(finalMean) / math.ln10);
    return (lufs * 10).roundToDouble() / 10.0;
  }

  /// Calculates true peak in dBFS.
  double calculateTruePeakDbfs(Float32List samples) {
    if (samples.isEmpty) return -100.0;

    double maxSample = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final raw = samples[i];
      if (!raw.isFinite) continue;
      final abs = raw.abs();
      if (abs > maxSample) {
        maxSample = abs;
      }
    }

    if (maxSample <= 1e-6) return -100.0;
    final dbfs = 20.0 * (math.log(maxSample) / math.ln10);
    return (dbfs * 10).roundToDouble() / 10.0;
  }
}

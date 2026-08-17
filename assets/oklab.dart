import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Perceptual colour blending in Oklab — the Dart equivalent of CSS
/// `color-mix(in oklch, …)`.
///
/// Drop this next to your palette. Use it anywhere the design mixes colours:
/// tinted chips, hover surfaces, intensity ramps, disabled fills. `Color.lerp`
/// blends in sRGB, which dips through desaturated mid-tones — most visible when
/// mixing a saturated accent into a dark surface, i.e. the single most common
/// operation in a dark UI.
///
///   p.accent.pct(0.16)              // color-mix(in oklch, accent 16%, transparent)
///   p.accent.mixOk(p.surface, 0.30) // color-mix(in oklch, accent 30%, surface)
extension OkMix on Color {
  /// `color-mix(in oklch, this <percent>%, transparent)`.
  ///
  /// CSS resolves a transparent mix to a straight alpha reduction, so no
  /// Oklab round-trip is needed (or wanted — it would shift the hue).
  Color pct(double percent) => withValues(alpha: a * percent.clamp(0, 1));

  /// `color-mix(in oklch, this <amount>%, other)`.
  Color mixOk(Color other, double amount) {
    final t = amount.clamp(0.0, 1.0);
    final x = _Oklab.fromColor(this);
    final y = _Oklab.fromColor(other);
    return _Oklab(
      x.l * t + y.l * (1 - t),
      x.a * t + y.a * (1 - t),
      x.b * t + y.b * (1 - t),
      x.alpha * t + y.alpha * (1 - t),
    ).toColor();
  }
}

class _Oklab {
  const _Oklab(this.l, this.a, this.b, this.alpha);

  final double l, a, b, alpha;

  static _Oklab fromColor(Color c) {
    final r = _toLinear(c.r);
    final g = _toLinear(c.g);
    final bl = _toLinear(c.b);
    final lc = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * bl;
    final mc = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * bl;
    final sc = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * bl;
    final l_ = _cbrt(lc), m_ = _cbrt(mc), s_ = _cbrt(sc);
    return _Oklab(
      0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
      1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
      0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
      c.a,
    );
  }

  Color toColor() {
    final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
    final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
    final s_ = l - 0.0894841775 * a - 1.2914855480 * b;
    final lc = l_ * l_ * l_, mc = m_ * m_ * m_, sc = s_ * s_ * s_;
    return Color.from(
      alpha: alpha,
      red: _fromLinear(4.0767416621 * lc - 3.3077115913 * mc + 0.2309699292 * sc),
      green: _fromLinear(-1.2684380046 * lc + 2.6097574011 * mc - 0.3413193965 * sc),
      blue: _fromLinear(-0.0041960863 * lc - 0.7034186147 * mc + 1.7076147010 * sc),
    );
  }

  static double _cbrt(double x) =>
      x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

  static double _toLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double _fromLinear(double c) {
    final v = c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
    return v.clamp(0.0, 1.0).toDouble();
  }
}

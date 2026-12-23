import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Generative sleeve art. Each style paints a far and a near layer that slide
/// at different speeds as the sleeve moves on the wheel.
abstract class CoverPainter extends CustomPainter {
  CoverPainter(this.colors, this.offset, this.depth) : super(repaint: offset);

  /// Background first, then three inks.
  final List<Color> colors;

  /// The sleeve's distance from the centre, in cards.
  final ValueListenable<double> offset;

  /// Parallax strength; 0 holds the art still.
  final double depth;

  /// [s] is the side of the square sleeve.
  void paintFar(Canvas canvas, double s);
  void paintNear(Canvas canvas, double s);

  /// Height of the paper strip that carries the sleeve lettering.
  static const strip = 28.0;

  Paint fill(int i) => Paint()..color = colors[i];

  Paint line(int i, double width) => Paint()
    ..color = colors[i]
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final shift = offset.value.clamp(-2.0, 2.0) * depth * s;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      // Paper under everything, so the antialiased seam below the strip cannot
      // let the record behind show through.
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF6F3EE))
      // The art starts below the strip.
      ..clipRect(Rect.fromLTRB(0, strip, s, size.height))
      ..drawRect(Offset.zero & size, fill(0))
      ..translate(0, strip)
      ..save()
      ..translate(shift * 0.05, 0);
    paintFar(canvas, s);
    canvas
      ..restore()
      ..translate(shift * 0.16, 0);
    paintNear(canvas, s);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CoverPainter old) =>
      old.runtimeType != runtimeType || old.offset != offset || old.depth != depth;
}

/// Concentric quarter arcs.
class ArcsCover extends CoverPainter {
  ArcsCover(super.colors, super.offset, super.depth);

  @override
  void paintFar(Canvas canvas, double s) {
    for (var i = 6; i > 0; i--) {
      canvas.drawCircle(Offset(-s * 0.05, s * 1.05), s * 0.2 * i, fill(i.isEven ? 1 : 2));
    }
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawCircle(Offset(s * 0.7, s * 0.3), s * 0.14, fill(3))
      ..drawCircle(Offset(s * 0.7, s * 0.3), s * 0.21, line(3, s * 0.008));
  }
}

/// A sun over banded land.
class HorizonCover extends CoverPainter {
  HorizonCover(super.colors, super.offset, super.depth);

  @override
  void paintFar(Canvas canvas, double s) {
    canvas.drawCircle(Offset(s * 0.5, s * 0.5), s * 0.29, fill(1));
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(Rect.fromLTWH(-s, s * (0.34 + i * 0.075), s * 3, s * 0.008 * i), fill(0));
    }
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawRect(Rect.fromLTWH(-s, s * 0.62, s * 3, s), fill(2))
      ..drawRect(Rect.fromLTWH(-s, s * 0.74, s * 3, s), fill(3))
      ..drawRect(Rect.fromLTWH(-s, s * 0.88, s * 3, s), fill(2));
  }
}

/// A staggered grid of dots.
class DotsCover extends CoverPainter {
  DotsCover(super.colors, super.offset, super.depth);

  @override
  void paintFar(Canvas canvas, double s) {
    for (var row = 0; row < 9; row++) {
      for (var col = -3; col < 12; col++) {
        final centre = Offset(s * (col * 0.12 + (row.isOdd ? 0.06 : 0)), s * (0.08 + row * 0.11));
        canvas.drawCircle(centre, s * (0.012 + row * 0.0035), fill(1));
      }
    }
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawCircle(Offset(s * 0.63, s * 0.4), s * 0.24, fill(2))
      ..drawRect(Rect.fromLTWH(s * 0.14, s * 0.55, s * 0.34, s * 0.2), fill(3));
  }
}

/// Stacked waves under a small moon.
class WavesCover extends CoverPainter {
  WavesCover(super.colors, super.offset, super.depth);

  Path _wave(double s, double top, double phase) {
    final path = Path()..moveTo(-s, s * 2);
    for (var x = -1.0; x <= 2.0; x += 0.025) {
      path.lineTo(s * x, s * (top + 0.045 * math.sin(x * 9 + phase)));
    }
    return path
      ..lineTo(s * 2, s * 2)
      ..close();
  }

  @override
  void paintFar(Canvas canvas, double s) {
    canvas
      ..drawCircle(Offset(s * 0.72, s * 0.24), s * 0.11, fill(3))
      ..drawPath(_wave(s, 0.44, 0), fill(1))
      ..drawPath(_wave(s, 0.56, 1.8), fill(2));
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawPath(_wave(s, 0.69, 3.6), fill(1))
      ..drawPath(_wave(s, 0.83, 5.2), fill(2));
  }
}

/// Torn diagonal blocks.
class TornCover extends CoverPainter {
  TornCover(super.colors, super.offset, super.depth);

  /// A ragged diagonal edge, filled downwards.
  Path _tear(double s, double left, double right) {
    final path = Path()..moveTo(-s, s * 2);
    for (var i = 0; i <= 60; i++) {
      final x = -1.0 + i * 0.05;
      final jag = ((i * 37) % 11 - 5) * 0.006;
      path.lineTo(s * x, s * (left + (right - left) * x + jag));
    }
    return path
      ..lineTo(s * 2, s * 2)
      ..close();
  }

  @override
  void paintFar(Canvas canvas, double s) {
    canvas
      ..drawPath(_tear(s, 0.42, 0.12), fill(1))
      ..drawPath(_tear(s, 0.62, 0.34), fill(2));
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawPath(_tear(s, 0.9, 0.56), fill(3))
      ..drawPath(_tear(s, 1.02, 0.7), fill(0));
  }
}

/// Planets on tilted rings.
class OrbitsCover extends CoverPainter {
  OrbitsCover(super.colors, super.offset, super.depth);

  Offset _at(double s, double radius, double angle) =>
      Offset(s * (0.5 + radius * math.cos(angle)), s * (0.5 + radius * math.sin(angle)));

  @override
  void paintFar(Canvas canvas, double s) {
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset(s / 2, s / 2), s * 0.11 * i, line(1, s * 0.006));
    }
    canvas.drawCircle(Offset(s / 2, s / 2), s * 0.07, fill(2));
  }

  @override
  void paintNear(Canvas canvas, double s) {
    canvas
      ..drawCircle(_at(s, 0.22, 3.9), s * 0.045, fill(3))
      ..drawCircle(_at(s, 0.33, 0.7), s * 0.075, fill(2))
      ..drawCircle(_at(s, 0.44, 5.4), s * 0.035, fill(1));
  }
}

/// Columns of colour with arches.
class ColumnsCover extends CoverPainter {
  ColumnsCover(super.colors, super.offset, super.depth);

  @override
  void paintFar(Canvas canvas, double s) {
    for (var i = -2; i < 8; i++) {
      canvas.drawRect(Rect.fromLTWH(s * i * 0.2, 0, s * 0.2, s), fill(1 + (i + 3) % 3));
    }
  }

  @override
  void paintNear(Canvas canvas, double s) {
    for (var i = 0; i < 3; i++) {
      final arch = RRect.fromRectAndCorners(
        Rect.fromLTWH(s * (0.1 + i * 0.29), s * (0.62 - i * 0.14), s * 0.22, s),
        topLeft: Radius.circular(s * 0.11),
        topRight: Radius.circular(s * 0.11),
      );
      canvas.drawRRect(arch, fill(0));
    }
  }
}

/// The record that peeks out of the sleeve: grooves and a coloured label.
class VinylPainter extends CustomPainter {
  const VinylPainter(this.label);

  final Color label;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(centre, r, Paint()..color = const Color(0xFF151413));
    final groove = Paint()
      ..color = const Color(0x33FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var f = 0.95; f > 0.45; f -= 0.07) {
      canvas.drawCircle(centre, r * f, groove);
    }
    canvas
      ..drawCircle(centre, r * 0.36, Paint()..color = label)
      ..drawCircle(centre, r * 0.04, Paint()..color = const Color(0xFF151413));
  }

  @override
  bool shouldRepaint(VinylPainter old) => old.label != label;
}

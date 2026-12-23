import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// flutter/material.dart is deprecated since Flutter 3.47; kept on purpose so the
// example needs no extra dependency.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

/// Colours, type and motion shared by every demo: a quiet listening room, so
/// the wheel is the only thing that moves.
abstract final class Tokens {
  static const paper = Color(0xFFF6F3EE);
  static const ink = Color(0xFF1B1A17);
  static const night = Color(0xFF131211);
  static const chalk = Color(0xFFF2EEE6);
  static const coral = Color(0xFFD97757);

  /// Coral dark enough for text on [paper] (contrast above 4.5).
  static const coralDeep = Color(0xFFA2482A);

  static const gutter = 20.0;
  static const radius = 20.0;
  static const minTarget = 44.0;

  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 200);
  static const ease = Curves.easeOutCubic;

  static const tabular = [FontFeature.tabularFigures()];

  /// [d], or nothing when the platform asks for reduced motion.
  static Duration motion(BuildContext context, [Duration d = medium]) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

ThemeData exampleTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final ink = light ? Tokens.ink : Tokens.chalk;
  final paper = light ? Tokens.paper : Tokens.night;
  final accent = light ? Tokens.coralDeep : Tokens.coral;
  final raised = light ? const Color(0xFFFDFBF8) : const Color(0xFF221F1D);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: accent,
    onPrimary: light ? Colors.white : Tokens.night,
    secondary: ink,
    onSecondary: paper,
    error: const Color(0xFFB3261E),
    onError: Colors.white,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: ink.withValues(alpha: 0.68),
    surfaceContainer: raised,
    outline: ink.withValues(alpha: 0.4),
    outlineVariant: ink.withValues(alpha: light ? 0.12 : 0.16),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  // Restyle the platform styles rather than replace them, to keep the system font.
  TextStyle style(
    TextStyle? from,
    double size,
    FontWeight weight, {
    double spacing = 0,
    Color? color,
  }) => from!.copyWith(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    color: color ?? ink,
  );
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: text.copyWith(
      headlineMedium: style(text.headlineMedium, 30, FontWeight.w700, spacing: -0.5),
      titleMedium: style(text.titleMedium, 17, FontWeight.w600, spacing: -0.2),
      bodyMedium: style(text.bodyMedium, 15, FontWeight.w400),
      labelLarge: style(text.labelLarge, 14, FontWeight.w600),
      labelSmall: style(text.labelSmall, 12, FontWeight.w500, color: scheme.onSurfaceVariant),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      trackHeight: 3,
      activeTrackColor: ink,
      inactiveTrackColor: scheme.outlineVariant,
      thumbColor: ink,
      overlayColor: ink.withValues(alpha: 0.08),
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? paper : scheme.outline,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? ink : Colors.transparent,
      ),
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      color: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? ink : raised,
      ),
      labelStyle: style(text.labelLarge, 14, FontWeight.w600).copyWith(
        fontFeatures: Tokens.tabular,
        color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? paper : ink),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size.square(Tokens.minTarget),
      ),
    ),
  );
}

/// The raised surface: rounded, hairline border, soft shadow in light and a
/// lighter fill in dark.
BoxDecoration surfaceDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: scheme.surfaceContainer,
    borderRadius: BorderRadius.circular(Tokens.radius),
    border: Border.all(color: scheme.outlineVariant),
    boxShadow: scheme.brightness == Brightness.light
        ? const [BoxShadow(color: Color(0x1A1B1A17), blurRadius: 18, offset: Offset(0, 8))]
        : null,
  );
}

/// Card colours from the record sleeves, light to dark.
const ramp = [
  Color(0xFFEFE3CC),
  Color(0xFFF2B950),
  Color(0xFFD97757),
  Color(0xFF9DC3A0),
  Color(0xFF8E3B2F),
  Color(0xFF6B2D5C),
  Color(0xFF1F2A44),
];

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

/// Ink or chalk, whichever reads better on [fill]; pure black or white for the
/// mid tones where neither reaches 4.5.
Color onColor(Color fill) {
  final soft = _contrast(fill, Tokens.ink) > _contrast(fill, Tokens.chalk)
      ? Tokens.ink
      : Tokens.chalk;
  if (_contrast(fill, soft) >= 4.5) return soft;
  return _contrast(fill, Colors.black) > _contrast(fill, Colors.white)
      ? Colors.black
      : Colors.white;
}

/// A wheel card of its own colour. Selection reads from elevation.
class ColorCard extends StatelessWidget {
  const ColorCard({
    super.key,
    required this.color,
    required this.selected,
    required this.width,
    required this.height,
    required this.child,
    this.shape = BoxShape.rectangle,
  });

  final Color color;
  final bool selected;
  final double width;
  final double height;
  final BoxShape shape;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = shape == BoxShape.circle ? null : BorderRadius.circular(Tokens.radius);
    return Center(
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color,
          shape: shape,
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, selected ? 0.26 : 0.12),
              blurRadius: selected ? 28 : 10,
              offset: Offset(0, selected ? 14 : 4),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          shape: shape,
          borderRadius: radius,
          border: Border.all(color: onColor(color).withValues(alpha: 0.14)),
        ),
        child: child,
      ),
    );
  }
}

/// How much of the page colour covers a card [distance] cards from the centre.
double depthAt(double distance) {
  final d = distance.abs();
  if (d <= 1) return 0.15 * d;
  return math.min(0.65, 0.15 + 0.25 * (d - 1));
}

/// Depth without transparency: washes [child] with the page colour as its card
/// leaves the centre, so cards never show through each other.
class DepthVeil extends StatelessWidget {
  const DepthVeil({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.radius = Tokens.radius,
    this.color,
    this.repaint,
    this.goneAt,
  });

  /// The size of the card, centred in the space the veil is given.
  final double width;
  final double height;
  final double radius;

  /// The page colour, if it is not the theme's surface; read on every paint.
  final Color Function()? color;

  /// Notifies when [color] changes.
  final Listenable? repaint;

  /// Distance at which the card is gone, so the outermost ones, which the arc
  /// can leave on screen, never sit there half faded.
  final double? goneAt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final offset = FlywheelItemOffset.of(context);
    final surface = Theme.of(context).colorScheme.surface;
    final veiled = CustomPaint(
      foregroundPainter: _VeilPainter(
        offset,
        color ?? () => surface,
        Size(width, height),
        radius,
        Listenable.merge([offset, repaint]),
      ),
      child: child,
    );
    final gone = goneAt;
    if (gone == null) return veiled;
    return ValueListenableBuilder<double>(
      valueListenable: offset,
      builder: (context, t, child) =>
          Opacity(opacity: ((gone - t.abs()) * 2).clamp(0, 1), child: child),
      child: veiled,
    );
  }
}

class _VeilPainter extends CustomPainter {
  _VeilPainter(this.offset, this.color, this.card, this.radius, Listenable repaint)
    : super(repaint: repaint);

  final ValueListenable<double> offset;
  final Color Function() color;
  final Size card;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: card.width,
      height: card.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color().withValues(alpha: depthAt(offset.value)),
    );
  }

  @override
  bool shouldRepaint(_VeilPainter old) => true;
}

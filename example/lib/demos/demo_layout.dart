import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';

/// Keeps its [child] (and so its state) alive while its tab is off-screen.
class KeepAliveTab extends StatefulWidget {
  const KeepAliveTab({super.key, required this.child});

  final Widget child;

  @override
  State<KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<KeepAliveTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// How much to scale a wheel for the space it has.
double wheelScale(BoxConstraints area) {
  if (area.maxWidth > 900 && area.maxHeight > 560) {
    return (area.maxHeight / 500).clamp(1.4, 1.6);
  }
  return (area.maxHeight / 680).clamp(0.85, 1.1);
}

/// Sizes of the portrait-card wheel shared by the simple demos.
class CardWheelSize {
  CardWheelSize(double scale, this.areaWidth, {double width = 132, double height = 190})
    : cardWidth = width * scale,
      cardHeight = height * scale,
      radius = 260 * scale * width / 132;

  final double areaWidth;
  final double cardWidth;
  final double cardHeight;
  final double radius;

  /// Leaves room for the neighbours to drop away along the arc.
  double get height => cardHeight * (areaWidth > 900 ? 1.35 : 1.5);

  /// One page is one card, so a drag and a tap match what is on screen.
  double get viewportFraction => math.min(0.9, (cardWidth + 8) / areaWidth);

  /// Two cards a side show; the third is the spare that enters and leaves.
  int get visibleSlots => 3;

  /// Where the arc would leave the spare on screen, half faded; see
  /// [DepthVeil.goneAt].
  double get goneAt => 3;
}

/// A scrolling column that puts the selected card a little above the middle, so
/// a demo fills tall screens and stays usable in landscape and at large text.
class WheelStage extends StatelessWidget {
  const WheelStage({super.key, required this.anchor, required this.builder});

  /// Where the selected card's centre is, from the top of the first child.
  /// [area], here and in [builder], is the space clear of the screen's insets.
  final double Function(BoxConstraints area) anchor;
  final List<Widget> Function(BuildContext context, BoxConstraints area) builder;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, full) {
        final area = full.deflate(inset);
        final top = math.max(16.0, area.maxHeight * 0.44 - anchor(area));
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(inset.left, top, inset.right, 16 + inset.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: builder(context, area),
          ),
        );
      },
    );
  }
}

/// The text under a wheel: a name, a supporting line and "1 / 5". It fades and
/// rises in when the item changes.
class Caption extends StatelessWidget {
  const Caption({
    super.key,
    required this.title,
    required this.line,
    required this.index,
    required this.count,
    this.align = CrossAxisAlignment.center,
  });

  final String title;

  /// The supporting line, usually a [Text] in [lineStyle].
  final Widget line;
  final int index;
  final int count;
  final CrossAxisAlignment align;

  static TextStyle? lineStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final textAlign = align == CrossAxisAlignment.start ? TextAlign.start : TextAlign.center;
    return AnimatedSwitcher(
      duration: Tokens.motion(context),
      // The outgoing text leaves at once, so only one copy is ever settled.
      reverseDuration: Duration.zero,
      switchInCurve: Tokens.ease,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) =>
              Transform.translate(offset: Offset(0, 6 * (1 - animation.value)), child: child),
          child: child,
        ),
      ),
      child: Padding(
        key: ValueKey(index),
        padding: EdgeInsets.symmetric(
          horizontal: align == CrossAxisAlignment.start ? 0 : Tokens.gutter,
        ),
        child: Column(
          crossAxisAlignment: align,
          children: [
            Text(title, textAlign: textAlign, style: text.headlineMedium),
            const SizedBox(height: 4),
            line,
            const SizedBox(height: 12),
            Text(
              '${index + 1} / $count',
              style: text.labelSmall?.copyWith(fontFeatures: Tokens.tabular),
            ),
          ],
        ),
      ),
    );
  }
}

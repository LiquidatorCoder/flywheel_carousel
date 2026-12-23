import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Internal: the page the cards are drawn at. `PageController.page` stops at
/// the scroll extents; this adds the rubber-band distance past either end.
double visualPageOf(PageController controller, double fallbackPage) {
  if (!controller.hasClients) return fallbackPage;
  final position = controller.position;
  if (!position.hasPixels || !position.hasContentDimensions) return fallbackPage;
  final page = controller.page ?? fallbackPage;
  final extent = position.viewportDimension * controller.viewportFraction;
  if (!(extent > 0)) return page;
  final pixels = position.pixels;
  final inRange = clampDouble(pixels, position.minScrollExtent, position.maxScrollExtent);
  return page + (pixels - inRange) / extent;
}

/// Tells a card's content where it is on the wheel, so it can animate
/// (parallax, scale, colour) without the carousel rebuilding.
///
/// The value is the signed distance in cards from the centre: 0 when centred,
/// +1 for one item later, -1 for one item earlier. It changes every frame
/// while the wheel moves.
///
/// ```dart
/// itemBuilder: (context, item, isSelected) {
///   final offset = FlywheelItemOffset.of(context);
///   return ValueListenableBuilder<double>(
///     valueListenable: offset,
///     builder: (context, t, child) =>
///         Transform.translate(offset: Offset(t * 20, 0), child: child),
///     child: Text(item),
///   );
/// }
/// ```
abstract final class FlywheelItemOffset {
  /// The offset of the card that [context] belongs to. [context] must be the
  /// one given to `itemBuilder`, or below it.
  static ValueListenable<double> of(BuildContext context) {
    final offset = maybeOf(context);
    assert(offset != null, 'FlywheelItemOffset.of() called outside a FlywheelCarousel card');
    return offset!;
  }

  /// Like [of], but null when [context] is not inside a carousel card.
  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlywheelItemOffsetScope>()?.offset;
}

/// Internal: provides one card's offset.
class FlywheelItemOffsetScope extends InheritedWidget {
  /// Creates the scope around one card.
  const FlywheelItemOffsetScope({super.key, required this.offset, required super.child});

  /// The card's signed distance from the centre.
  final ValueListenable<double> offset;

  @override
  bool updateShouldNotify(FlywheelItemOffsetScope oldWidget) => oldWidget.offset != offset;
}

/// Internal: the offset of virtual page [rawPage], read off [controller].
class FlywheelCardOffset implements ValueListenable<double> {
  /// Creates the offset of the card at [rawPage].
  FlywheelCardOffset(this.controller, this.rawPage, this.fallbackPage);

  /// The wheel's controller.
  final PageController controller;

  /// The card's virtual page.
  final int rawPage;

  /// The page to use while [controller] has no position yet.
  final double fallbackPage;

  @override
  double get value => rawPage - visualPageOf(controller, fallbackPage);

  @override
  void addListener(VoidCallback listener) => controller.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => controller.removeListener(listener);
}

// flutter/material.dart is deprecated since Flutter 3.47 (use package:material_ui). Kept on
// purpose: material_ui would add a dependency and raise the Flutter floor for consumers.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Opinionated card layout for [FlywheelCarousel]. Stacks a leading widget
/// (typically an avatar or icon), a title, an optional subtitle, and a small
/// indicator pill that flips color when [selected] is true.
///
/// Bring your own colors and text styles via the optional parameters; sensible
/// defaults come from [Theme.of].
class FlywheelItemCard extends StatelessWidget {
  /// Creates a card from a [leading] widget and a [title].
  const FlywheelItemCard({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.selected = false,
    this.activeIndicatorColor,
    this.inactiveIndicatorColor,
    this.titleStyle,
    this.subtitleStyle,
    this.spacing = 10,
    this.indicatorSpacing = 20,
    this.indicatorWidth = 4,
    this.indicatorHeight = 12,
  });

  /// Shown above the title, typically an avatar or icon.
  final Widget leading;

  /// One line of text, ellipsized.
  final String title;

  /// Optional second line.
  final String? subtitle;

  /// Colours the indicator with [activeIndicatorColor].
  final bool selected;

  /// Indicator colour when [selected]; defaults to the primary colour.
  final Color? activeIndicatorColor;

  /// Indicator colour otherwise; defaults to the outline variant colour.
  final Color? inactiveIndicatorColor;

  /// Title style; defaults to `titleMedium`.
  final TextStyle? titleStyle;

  /// Subtitle style; defaults to `labelSmall`.
  final TextStyle? subtitleStyle;

  /// Gap between [leading] and the title.
  final double spacing;

  /// Gap above the indicator.
  final double indicatorSpacing;

  /// Width of the indicator pill.
  final double indicatorWidth;

  /// Height of the indicator pill.
  final double indicatorHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final activeColor = activeIndicatorColor ?? theme.colorScheme.primary;
    final inactiveColor = inactiveIndicatorColor ?? theme.colorScheme.outlineVariant;

    // A flex leading needs the column's height, which scaling leaves unbounded.
    if (leading is Flexible || leading is Spacer) {
      return _column(theme, activeColor, inactiveColor, reduceMotion);
    }

    // Keep the width bounded (so the title still ellipsizes) but let the height
    // run free and scale the whole stack down only when it would overflow the
    // card, e.g. at large text scales.
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          child: _column(theme, activeColor, inactiveColor, reduceMotion),
        ),
      ),
    );
  }

  Widget _column(ThemeData theme, Color activeColor, Color inactiveColor, bool reduceMotion) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        leading,
        SizedBox(height: spacing),
        Text(
          title,
          style: titleStyle ?? theme.textTheme.titleMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: subtitleStyle ?? theme.textTheme.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
        SizedBox(height: indicatorSpacing),
        AnimatedContainer(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: indicatorWidth,
          height: indicatorHeight,
          decoration: BoxDecoration(
            color: selected ? activeColor : inactiveColor,
            borderRadius: BorderRadius.circular(indicatorWidth / 2),
          ),
        ),
      ],
    );
  }
}

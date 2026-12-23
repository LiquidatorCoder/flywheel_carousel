// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../theme.dart';
import 'demo_layout.dart';

/// A fully custom `itemBuilder` (no `FlywheelItemCard`) and a tighter wheel.
class IconsDemo extends StatefulWidget {
  const IconsDemo({super.key});

  @override
  State<IconsDemo> createState() => _IconsDemoState();
}

class _IconsDemoState extends State<IconsDemo> {
  static const _icons = <(IconData, String, String)>[
    (Icons.bolt, 'Bolt', 'Quick start'),
    (Icons.coffee, 'Coffee', 'Short break'),
    (Icons.spa, 'Leaf', 'Slow down'),
    (Icons.travel_explore, 'Globe', 'Look around'),
    (Icons.rocket_launch, 'Rocket', 'Lift off'),
  ];

  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    CardWheelSize size(BoxConstraints area) =>
        CardWheelSize(wheelScale(area), area.maxWidth, width: 144, height: 144);
    return WheelStage(
      anchor: (area) => size(area).cardHeight / 2,
      builder: (context, area) {
        final wheel = size(area);
        final (_, name, note) = _icons[_selected];
        return [
          FlywheelCarousel<(IconData, String, String)>(
            items: _icons,
            height: wheel.height + 24,
            cardHeight: wheel.cardHeight,
            viewportFraction: wheel.viewportFraction,
            wheelRadius: wheel.radius,
            angularStep: 0.5,
            visibleSlots: wheel.visibleSlots,
            sideOpacity: 1,
            onIndexChanged: (i) => setState(() => _selected = i),
            onTick: HapticFeedback.selectionClick,
            semanticLabel: 'Icons',
            itemBuilder: (context, item, isSelected) {
              final color = isSelected ? Tokens.coral : scheme.surfaceContainer;
              return DepthVeil(
                goneAt: wheel.goneAt,
                width: wheel.cardWidth,
                height: wheel.cardHeight,
                radius: wheel.cardWidth / 2,
                child: ColorCard(
                  color: color,
                  selected: isSelected,
                  width: wheel.cardWidth,
                  height: wheel.cardHeight,
                  shape: BoxShape.circle,
                  child: Icon(item.$1, size: wheel.cardWidth * 0.36, color: onColor(color)),
                ),
              );
            },
          ),
          const SizedBox(height: 56),
          Caption(
            title: name,
            line: Text(note, style: Caption.lineStyle(context)),
            index: _selected,
            count: _icons.length,
          ),
        ];
      },
    );
  }
}

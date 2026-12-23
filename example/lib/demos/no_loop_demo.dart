// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../theme.dart';
import 'demo_layout.dart';

/// `loop: false`: the wheel stops at the first and last item.
class NoLoopDemo extends StatefulWidget {
  const NoLoopDemo({super.key});

  @override
  State<NoLoopDemo> createState() => _NoLoopDemoState();
}

class _NoLoopDemoState extends State<NoLoopDemo> {
  static const _names = ['One', 'Two', 'Three', 'Four', 'Five'];
  static const _colors = [0, 1, 2, 5, 6];

  int _selected = 2;

  @override
  Widget build(BuildContext context) {
    CardWheelSize size(BoxConstraints area) => CardWheelSize(wheelScale(area), area.maxWidth);
    return WheelStage(
      anchor: (area) => size(area).cardHeight / 2,
      builder: (context, area) {
        final wheel = size(area);
        return [
          FlywheelCarousel<String>(
            items: _names,
            loop: false,
            initialIndex: _selected,
            height: wheel.height,
            cardHeight: wheel.cardHeight,
            viewportFraction: wheel.viewportFraction,
            wheelRadius: wheel.radius,
            angularStep: 0.5,
            visibleSlots: wheel.visibleSlots,
            sideOpacity: 1,
            onIndexChanged: (i) => setState(() => _selected = i),
            itemBuilder: (context, name, isSelected) {
              final color = ramp[_colors[_names.indexOf(name)]];
              final on = onColor(color);
              return DepthVeil(
                goneAt: wheel.goneAt,
                width: wheel.cardWidth,
                height: wheel.cardHeight,
                child: ColorCard(
                  color: color,
                  selected: isSelected,
                  width: wheel.cardWidth,
                  height: wheel.cardHeight,
                  child: FlywheelItemCard(
                    leading: CircleAvatar(
                      radius: 26,
                      backgroundColor: on,
                      foregroundColor: color,
                      child: Text(name[0]),
                    ),
                    title: name,
                    selected: isSelected,
                    titleStyle: Theme.of(context).textTheme.titleMedium?.copyWith(color: on),
                    activeIndicatorColor: on,
                    inactiveIndicatorColor: Colors.transparent,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 40),
          Caption(
            title: _names[_selected],
            line: Text('Stops at both ends', style: Caption.lineStyle(context)),
            index: _selected,
            count: _names.length,
          ),
        ];
      },
    );
  }
}

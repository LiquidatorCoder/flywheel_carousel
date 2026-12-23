// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../theme.dart';
import 'demo_layout.dart';

/// `FlywheelItemCard` inside a looping carousel.
class CardsDemo extends StatefulWidget {
  const CardsDemo({super.key});

  @override
  State<CardsDemo> createState() => _CardsDemoState();
}

class _CardsDemoState extends State<CardsDemo> {
  static const _swatches = <_Swatch>[
    _Swatch('Coral', Color(0xFFD97757)),
    _Swatch('Sage', Color(0xFF8AAE92)),
    _Swatch('Cream', Color(0xFFFAF9F5)),
    _Swatch('Ink', Color(0xFF111111)),
    _Swatch('Sky', Color(0xFF7BAEDC)),
  ];

  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    CardWheelSize size(BoxConstraints area) => CardWheelSize(wheelScale(area), area.maxWidth);
    return WheelStage(
      anchor: (area) => size(area).cardHeight / 2,
      builder: (context, area) {
        final wheel = size(area);
        final swatch = _swatches[_selected];
        return [
          FlywheelCarousel<_Swatch>(
            items: _swatches,
            height: wheel.height,
            cardHeight: wheel.cardHeight,
            viewportFraction: wheel.viewportFraction,
            wheelRadius: wheel.radius,
            angularStep: 0.5,
            visibleSlots: wheel.visibleSlots,
            sideOpacity: 1,
            onIndexChanged: (i) => setState(() => _selected = i),
            onTick: HapticFeedback.selectionClick,
            semanticLabel: 'Colours',
            itemBuilder: (context, item, isSelected) {
              final on = onColor(item.color);
              return DepthVeil(
                goneAt: wheel.goneAt,
                width: wheel.cardWidth,
                height: wheel.cardHeight,
                child: ColorCard(
                  color: item.color,
                  selected: isSelected,
                  width: wheel.cardWidth,
                  height: wheel.cardHeight,
                  child: FlywheelItemCard(
                    leading: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: on, width: 2),
                      ),
                    ),
                    title: item.name,
                    subtitle: item.hex,
                    selected: isSelected,
                    titleStyle: Theme.of(context).textTheme.titleMedium?.copyWith(color: on),
                    // Kept in the layout, so the card does not shift on selection.
                    subtitleStyle: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: isSelected ? on : Colors.transparent),
                    activeIndicatorColor: on,
                    inactiveIndicatorColor: Colors.transparent,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 40),
          Caption(
            title: swatch.name,
            line: Text(swatch.hex, style: Caption.lineStyle(context)),
            index: _selected,
            count: _swatches.length,
          ),
        ];
      },
    );
  }
}

class _Swatch {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  String get hex =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

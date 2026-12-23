<h1 align="center">Flywheel Carousel 🎡</h1>

<p align="center">A free-spinning, arc-shaped carousel for Flutter. 🛞</p>

<p align="center">
Cards ride the rim of a large invisible wheel — flicks coast under friction and snap to the nearest card. Builder-driven and theme-agnostic, so you bring the cards and the wheel handles the motion.
</p>

<p align="center">
  <img src="https://img.shields.io/pub/v/flywheel_carousel.svg?label=pub&color=blue" alt="pub" />
  <img src="https://img.shields.io/badge/Platform-Flutter-blue?logo=flutter" alt="Platform" />
  <img src="https://img.shields.io/badge/license-BSD--3-orange" alt="license" />
</p>

<p align="center">
  <img src="demo/records.gif" alt="Record sleeves turning on the wheel while the page colour follows" width="30%" />
  <img src="demo/dial.gif" alt="A minute dial flicked to sixty and back" width="30%" />
  <img src="demo/cards.gif" alt="Coloured cards coasting and snapping to the centre" width="30%" />
</p>

---

```yaml
dependencies:
  flywheel_carousel: ^0.2.0
```

```dart
import 'package:flywheel_carousel/flywheel_carousel.dart';

FlywheelCarousel<MyItem>(
  items: items,
  initialIndex: 0,
  onIndexChanged: (i) => setState(() => selected = items[i]),
  onTick: HapticFeedback.selectionClick,
  itemBuilder: (context, item, isSelected) => FlywheelItemCard(
    leading: Icon(item.icon, size: 32),
    title: item.title,
    subtitle: item.subtitle,
    selected: isSelected,
  ),
);
```

## 🎮 Controlling the wheel

```dart
final controller = FlywheelCarouselController();

FlywheelCarousel<String>(
  items: items,
  controller: controller,
  semanticLabel: 'Colours',
  itemBuilder: (context, item, isSelected) => FlywheelItemCard(/* ... */),
);

// Later, e.g. from buttons (after the first frame):
controller.next();
controller.previous();
controller.animateToItem(4); // shortest way round when looping
controller.jumpToItem(0);
controller.addListener(() => print(controller.index));
```

Dispose the controller yourself. With reduced motion enabled
(`MediaQuery.disableAnimations`) moves jump instead of animating.

`onIndexChanged` fires for every card the wheel passes. For work that should wait until the wheel
stops, such as loading details, use `onSettled`.

## ✨ Animating with the wheel

`sideScale` and `sideOpacity` shape how cards recede. For anything richer, read the card's live
distance from the centre: `0` when centred, `1` when it is one card later. It updates every frame
without rebuilding the carousel.

```dart
itemBuilder: (context, album, isSelected) {
  final offset = FlywheelItemOffset.of(context);
  return ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: AnimatedBuilder(
      animation: offset,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(offset.value * -0.15, 0), // parallax
        child: child,
      ),
      child: album.cover,
    ),
  );
}
```

## ⌨️ Desktop, web and accessibility

- **Mouse and trackpad:** drag, scroll sideways, or hold Shift and scroll.
- **Keyboard:** left and right arrows move one card, Home and End jump to the ends. A focus ring appears only
  for keyboard users; restyle it with `focusDecoration`, or turn keys off with `keyboardNavigation: false`.
- **Screen readers:** one adjustable control that reads its position. Translate it with
  `semanticPositionLabel: (index, count) => '${index + 1} sur $count'`.
- **Right-to-left:** the wheel mirrors itself.

Cards are painted by a layer that ignores pointers, so buttons inside a card do not receive taps. Use
`onItemTap` instead.

## 📦 What's inside

- 🧩 **Widgets:** `FlywheelCarousel<T>`, `FlywheelItemCard`, `FlywheelCarouselController`, `FlywheelItemOffset`.
- ⚙️ **Physics:** `FreewheelPhysics` — exported for advanced consumers who want to wrap or tune the scroll behavior.
- 🎛️ **Tunables:** wheel radius, angular step, viewport fraction, drag coefficient, visible slots, loop vs. clamp.
- 🪶 **Theme-agnostic:** no opinions on colors or fonts — `itemBuilder` owns the look.

## 🎚️ API

`FlywheelCarousel<T>` parameters:

| Parameter          | Default    | Notes                                                     |
| ------------------ | ---------- | --------------------------------------------------------- |
| `items`            | required   | List of any type. May be empty.                           |
| `itemBuilder`      | required   | `(context, item, isSelected) -> Widget`.                  |
| `initialIndex`     | `0`        | Starting item.                                            |
| `onIndexChanged`   | `null`     | Fires each time a new item reaches the centre, also mid-spin. |
| `onSettled`        | `null`     | Fires once when the wheel comes to rest on a new item.    |
| `onTick`           | `null`     | Fires once per integer page crossing — wire haptics here. |
| `height`           | `230`      | Total carousel height.                                    |
| `cardHeight`       | `200`      | Each item's height.                                       |
| `viewportFraction` | `0.65`     | Card width as a fraction of the parent's width.           |
| `angularStep`      | `0.42` rad | ~24° between cards on the arc.                            |
| `wheelRadius`      | `320`      | Wheel radius in logical pixels.                           |
| `visibleSlots`     | `2`        | Half-window — cards rendered on each side of center.      |
| `dragCoefficient`  | `0.35`     | Coast. Higher = longer spin (0–1, exclusive).             |
| `sideScale`        | `1.0`      | Scale of cards 1.5 slots or more from the centre.         |
| `sideOpacity`      | `0.15`     | Opacity of cards 1.5 slots or more from the centre.       |
| `loop`             | `true`     | Infinite loop or clamped at edges.                        |
| `controller`       | `null`     | `FlywheelCarouselController` to move the wheel from code. |
| `onItemTap`        | `null`     | Fires with the item index when a card is tapped.          |
| `selectOnTap`      | `true`     | Tapping a side card turns the wheel to it.                |
| `semanticLabel`    | `null`     | Screen-reader label; the position ("2 of 5") is added.    |
| `semanticPositionLabel` | `null` | `(index, count) -> String`; translates "2 of 5".        |
| `keyboardNavigation` | `true`   | Arrow, Home and End keys while focused.                   |
| `focusNode`        | `null`     | Your own `FocusNode`; you dispose it.                     |
| `autofocus`        | `false`    | Take keyboard focus on first build.                       |
| `focusDecoration`  | `null`     | Keyboard focus ring around the centre card.               |

`FlywheelItemCard` is an opinionated layout (`leading + title + subtitle + indicator pill`) you can use or skip. For a totally custom shape, build your own widget inside `itemBuilder`.

## 🚀 Example

A runnable demo app lives in [`example/`](example/), with a light and a dark theme (it follows the system):

```bash
cd example
flutter run
```

| Tab | Shows |
| --- | --- |
| **Records** | Custom cards with parallax and a background that blends with the wheel (`FlywheelItemOffset`, `sideScale`, `onSettled`). |
| **Dial** | A 0 to 60 minute timer: many narrow cards, `loop: false`, haptics on every minute. |
| **Playground** | Every parameter on a slider, with a button that copies the code. |
| **Cards** | `FlywheelItemCard` in a looping wheel, haptics on tick, an animated caption. |
| **Icons** | A fully custom `itemBuilder` and a tighter `wheelRadius`. |
| **No loop** | `loop: false` — the wheel stops at the first and last item. |
| **Controls** | `FlywheelCarouselController` (previous / next / jump to a chip), `onItemTap` and `semanticLabel`. |

## ⚡ Performance

A page crossing builds only the cards that change, and every frame in between only repaints, so a long
coast does not rebuild your `itemBuilder` every frame. Frame timing, settle latency and builder calls
per frame are measured on a simulator; the numbers live in [`example/README.md`](example/README.md).

## 🧪 Testing

```bash
flutter test   # unit and widget tests
```

The on-simulator end-to-end suite (flings, tab switching, landscape, tap-to-select, controller) is run
with the `flutter drive` command in [`example/README.md`](example/README.md).

## 📄 License

BSD 3-Clause. See [LICENSE](LICENSE).

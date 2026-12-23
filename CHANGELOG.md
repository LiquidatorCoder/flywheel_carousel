# Changelog

## 0.2.0

**Upgrade notes**

- Tapping a side card now turns the wheel to it, so the carousel takes the tap. If you wrapped it in your own `GestureDetector`, use `onItemTap`, or pass `selectOnTap: false` to get the tap back.
- The carousel is now a keyboard tab stop. Pass `keyboardNavigation: false` to opt out.
- With `loop: false`, the cards now rubber-band at both ends, on every platform. Before, they stopped dead.
- A looping carousel with a single item shows it once instead of repeating it around the wheel.
- When a short looping list repeats inside the window, only the centre card gets `isSelected: true`.

**Motion**

- Added: `FlywheelItemOffset.of(context)`, a live distance from the centre for each card, so card content can animate with the wheel (parallax, scale, colour) without rebuilding the carousel.
- Added: `sideScale` and `sideOpacity` to shape how cards recede. The defaults look the same as before.
- Added: repeated flicks build up momentum on every platform.
- Added: `FlywheelItemCard`'s indicator fades between colours instead of switching.
- Added: reduced motion. With `MediaQuery.disableAnimations` set, controller moves and taps jump instead of animating.
- Changed: snapping to a card is now a short fixed-duration ease (about 0.3 to 0.5 s) with no overshoot and no tail.
- Fixed: slow flicks no longer crawl for seconds toward the next card; the wheel settles promptly.
- Fixed: hard flings no longer leave a long, barely-moving tail; a 3000 px/s fling is idle in about 3 s instead of 6 s or more.
- Fixed: in non-loop mode a hard fling no longer coasts far past the last or first card before springing back.
- Fixed: cards fade out over the last visible slot instead of popping in and out at 15% opacity.

**Input and control**

- Added: `FlywheelCarouselController` (`index`, `isAttached`, `animateToItem`, `jumpToItem`, `next`, `previous`), passed as `FlywheelCarousel.controller`. In loop mode `animateToItem` takes the shortest path; the default duration is 280 ms plus 70 ms per page, capped at 600 ms. Quick repeated `next()` calls add up.
- Added: `onSettled`, called once when the wheel comes to rest on a new item. `onIndexChanged` still fires for every item passed.
- Added: `onItemTap` and `selectOnTap` (default `true`). Tapping a card reports it, and tapping a side card turns the wheel to it. A tap that lands on a spinning wheel only stops it.
- Added: mouse dragging, horizontal mouse wheel (or Shift + wheel) and web trackpad scrolling.
- Added: keyboard support. Left and right arrows move one card, Home and End go to the first and last. New `keyboardNavigation`, `focusNode`, `autofocus` and `focusDecoration`.
- Fixed: in right-to-left layouts cards moved against the finger; the wheel is now mirrored.

**Accessibility**

- Added: screen-reader support. The carousel is one adjustable control announcing "2 of 5" (swipe up or down to change it) and `semanticLabel`; only the centre card is exposed, and the gesture layer no longer appears as an empty scrollable.
- Added: `semanticPositionLabel` to translate the "2 of 5" announcement.
- Added: with `onItemTap` set, screen readers can activate the centre card.

**Robustness**

- Changed: an empty `items` list is allowed and renders an empty carousel; it used to assert in debug and throw in release.
- Fixed: `FreewheelPhysics` no longer throws (debug) or leaves the wheel stuck between cards (release) on a gentle swipe.
- Fixed: `FreewheelPhysics` no longer throws in a zero-width viewport.
- Fixed: loop mode no longer floods debug builds with a sliver precision assertion at common phone widths.
- Fixed: changing `items` (including editing the same list in place), `loop`, `viewportFraction` or `dragCoefficient` after the first build takes effect and keeps a valid selection.
- Fixed: a carousel under a `PageStorageKey` no longer restores an old position that disagrees with its selection.
- Fixed: stateful item widgets keep their `State` as the wheel turns (cards are keyed by page).
- Fixed: card width follows the carousel's own width instead of the screen width.
- Fixed: `visibleSlots` above 2 no longer stacks the outer cards on top of each other.
- Fixed: `onTick` fires once per crossed page, also when several pages pass in one frame. A jump ticks once.
- Fixed: `FlywheelItemCard` ellipsizes long subtitles, and scales down instead of overflowing at large text sizes.

**Performance**

- `itemBuilder` runs only for the cards that change at a page crossing (at most 3, however many are visible) instead of for every visible card on every frame. Per-frame work is paint-only.

**Docs**

- `dragCoefficient` was documented backwards; higher means a longer spin.
- New example app with a record browser, a timer dial and a playground that writes the code for you.

## 0.1.0

- Initial release.
- `FlywheelCarousel<T>` — arc-shaped, free-spinning carousel with friction-based coast and snap-to-nearest.
- `FlywheelItemCard` — opinionated `leading + title + subtitle + indicator` layout.
- `FreewheelPhysics` — exported for custom scroll tuning.
- Tunables: `wheelRadius`, `angularStep`, `viewportFraction`, `dragCoefficient`, `visibleSlots`, `loop`, plus `onIndexChanged` and `onTick` callbacks.

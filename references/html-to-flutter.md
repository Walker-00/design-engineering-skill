# HTML/CSS → Flutter porting playbook

Mapping table plus the traps. Everything here was paid for with a failed render at least once.

## Mapping table

| CSS | Flutter |
| --- | --- |
| `background: <color>` + `border-radius` + `border` | `Container(decoration: BoxDecoration(color:, borderRadius:, border: Border.all()))` |
| `background: radial-gradient(...), var(--bg)` | one `BoxDecoration.gradient` whose **last stops are the opaque bg** (see traps) |
| `display:flex; justify-content:space-between` | `Row(mainAxisAlignment: spaceBetween)` |
| `align-items: baseline` | `crossAxisAlignment: baseline` + `textBaseline: TextBaseline.alphabetic` |
| `margin-top: auto` (push to bottom) | `Spacer()`, or the widget after `Expanded` |
| `position: absolute` inside a card | `Stack` + `Positioned` |
| `overflow-y: auto` region | `Expanded(child: ListView/CustomScrollView)` |
| `grid-template-columns: 1fr 1fr` | `SliverGrid`/`GridView` with `crossAxisCount: 2` |
| grid child with `grid-column: 1/-1` | pull it out of the grid: `SliverToBoxAdapter` under the `SliverGrid` |
| `aspect-ratio: 1` | `AspectRatio` |
| `letter-spacing: 0.14em` | `letterSpacing: 0.14 * fontSize` |
| `text-transform: uppercase` | `text.toUpperCase()` (no style flag exists) |
| `font-variant-numeric: tabular-nums` | `fontFeatures: [FontFeature.tabularFigures()]` |
| `transition: transform .06s` on `:active` | `AnimatedScale` in a shared `Pressable` widget |
| `conic-gradient` ring | `CustomPainter` + `drawArc(useCenter: true)`, then punch the hole with a filled circle in the card colour |
| `stroke-dasharray/offset` draw-on | `Path.computeMetrics().extractPath(0, len * t)` |
| dashed border | `CustomPainter` walking `computeMetrics()` (Flutter `Border` has no dash) |
| inline SVG icon | `flutter_svg` `SvgPicture.string` + `ColorFilter.mode(color, srcIn)` |
| `:focus-visible` outline | `Focus` + `Semantics`; keep a visible focus ring, do not delete it |
| `localStorage` | `shared_preferences` |
| `@media (prefers-reduced-motion)` | `MediaQuery.disableAnimationsOf(context)` |

## Traps

**`BoxDecoration` ignores `color` when `gradient` is set.** A CSS layered background
(`radial-gradient(...accent 7%...), var(--app-bg)`) ports to a gradient whose colour stops are
*opaque mixes*, not a fade to transparent:

```dart
gradient: RadialGradient(
  center: const Alignment(0, -1.08), radius: 0.95,
  colors: [accent.mixOk(appBg, 0.07), appBg, appBg],
  stops: const [0, 0.62, 1],
)
```

Fading to `transparent` composites against whatever is behind the widget — usually white —
and you get a washed-out screen that is easy to miss until you look at a screenshot.

**No `Material` ancestor.** `TextField`, `Tooltip`, ink effects and several Material widgets
assert on a `Material` ancestor. A custom screen root with no `Scaffold` throws only when the
first such widget mounts — often on a screen you have not opened yet. Wrap each screen root:

```dart
Material(type: MaterialType.transparency, child: ...)
```

**Unbounded constraints.** `Row(crossAxisAlignment: stretch)` inside a `ListView` throws
"BoxConstraints forces an infinite height". Wrap in `IntrinsicHeight` when you want equal-height
cards in a scroll view.

**Text overflow is not optional.** Any `Row` with two `Text` children will overflow at some
text scale or locale. Default to `Flexible` + `maxLines` + `TextOverflow.ellipsis` on the one
that can give ground. Fixed-height tiles want `Expanded` around the flexible part rather than
`Spacer`, so the text shrinks instead of the tile overflowing.

**Fixed-extent grids beat measured ones.** `SliverGridDelegateWithFixedCrossAxisCount(
mainAxisExtent: N)` skips per-child height measurement. Size `N` for the two-line case, not the
one-line case.

**Icons: use the design's paths.** Material icons have different stroke weights and optical
sizes; a UI drawn around 1.7px strokes looks wrong with them. Keep the SVG path data as
constants, render through `flutter_svg`, recolour with a `ColorFilter`. Parsing is cached per
unique string+tint.

**Charts: write a `CustomPainter`.** For anything with a bespoke look (radar, sparkline with a
projection stub, ring), a painter driven by `super(repaint: controller)` is less code than
configuring a chart package into submission, has no dependency, and animates without rebuilding
widgets. Wrap in `RepaintBoundary`.

**Press feedback belongs in one widget.** Build a `Pressable` with `AnimatedScale` +
`HapticFeedback` and use it for every tappable thing. Disable ink splashes in the theme
(`splashFactory: NoSplash.splashFactory`, transparent highlight) if the design does not use them.

**Do not port prototype chrome.** Fake `9:41` status bars, drawn home indicators, device
bezels, and the "N screens side by side" stage are presentation scaffolding. Use `SafeArea` /
`MediaQuery.paddingOf` and let the OS draw its own.

**Prototype JS is the interaction spec.** Toast copy, hold durations, shake-on-locked, reveal
timings, "deck loaded · 0% bandwidth" confirmations — all of it is in the `<script>` block.
Port the behaviour, not just the pixels.

## Structure that holds up

```
lib/
  theme/      palette.dart, palettes.dart (generated), typography.dart,
              motion.dart, app_theme.dart (ThemeExtension), theme_controller.dart
  models/     immutable data
  data/       repository — the seam where a real DB replaces seed content
  state/      ChangeNotifiers split by lifetime
  screens/    one file per screen + a shell
  widgets/    design-system primitives + painters
  utils/
tools/        generators (tokens, fonts) — in-repo, runnable
```

Expose tokens through a `ThemeExtension` and a `BuildContext` getter:

```dart
extension PaletteAccess on BuildContext {
  AppPalette get palette => Theme.of(this).extension<EngramTokens>()!.palette;
}
```

State split by lifetime, with `provider`:

- theme controller — the only thing that rebuilds `MaterialApp`
- app state — cross-screen data
- per-flow controller (a quiz session, a checkout) — created and disposed with its screen, so
  its high-frequency notifications never touch other screens

## Other stacks, same shape

- **React/Tailwind**: generated tokens → CSS custom properties on `:root` and `[data-theme]`;
  Tailwind reads them via `theme.extend.colors` with `var(--token)`. Oklab mixing at runtime is
  native (`color-mix(in oklch, …)`) — no helper needed.
- **SwiftUI**: generated tokens → an `enum Palette` of `Color`; `Environment` for the active
  preset; `Canvas` for painter-equivalents; `matchedGeometryEffect` for shared-element reveals.
- **React Native**: same token file as TS; `react-native-svg` for icons; `Reanimated` for the
  feedback/reveal split.

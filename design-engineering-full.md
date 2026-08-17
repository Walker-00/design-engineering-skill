# Design engineering — full reference (single file)

> Turn a design (HTML/CSS prototype, Figma export, screenshot, written brief) into
> production UI in Flutter, React/Tailwind, SwiftUI, or plain HTML — token extraction,
> component-state coverage, and a screenshot-based verification loop. Originally written
> as a Claude Code skill (`SKILL.md` + `references/` + `assets/`, lazy-loaded on demand);
> this file inlines everything into one document for tools/chats that only take a single
> system prompt or instructions file. Prefer the multi-file version if your agent can read
> files on demand — it's the same content, just not all loaded at once.

---


# Design engineering

Building UI that matches a design is a **measurement problem, not a taste problem**. Taste
decides what to build; measurement decides whether you built it. Most bad ports fail because
nobody ever looked at the result.

Two rules above all others:

1. **Extract tokens, do not eyeball values.** If a design exists as CSS/JSON/Figma, parse it
   and generate the token file. Hand-typed hexes drift and cannot be regenerated.
2. **Look at your output.** Render it, screenshot it, open the image, crop and zoom the areas
   you are unsure about. Iterate until it matches. Untested UI is broken UI — every single
   session, the screenshots find something.

## Workflow

### 1. Read the whole design before writing code

Read the entire source, not the top of it. Inventory:

- every screen and every state (empty, loading, error, locked, selected, disabled, resolved)
- the token set (colours, type, spacing, radii, shadows, motion durations/curves)
- the interaction script — what happens on tap, on invalid tap, on completion
- anything that is *prototype chrome* rather than product: fake status bars, device frames,
  "8 screens side by side" staging. That chrome does not ship.

If the design is an HTML prototype, its `<script>` block is the interaction spec. Read it.
It tells you the exact copy of a toast, the hold duration before advancing, the shake on a
locked tile.

### 2. Resolve the conflict between brief and design, out loud

Briefs and designs disagree constantly (different palette, different screen count, different
product entirely). Do not silently pick one. State the conflict in one or two sentences,
choose the artefact the user pointed at as the visual source of truth, apply the brief's
engineering requirements, and say so. Then build the whole thing.

### 3. Generate the token layer

`references/design-tokens.md` — colour science, type ramp, spacing, motion.
`assets/gen_tokens.py` — parses `oklch()`/hex CSS custom properties out of any file and emits
Dart or TypeScript tokens. Point it at the design, commit the generated file, note in a header
comment that it is generated and how to regenerate.

Never mix colours in sRGB when the design mixed in oklch. `Color.lerp` / `mix()` in sRGB
muddies mid-tones; use the Oklab helper. This one detail is the difference between "looks
like the design" and "looks like a cheap copy of the design".

### 4. Build the primitive layer before the screens

Chip, icon button, card, progress track, toggle, tab bar, press feedback, count-up text,
entrance animation. Screens then read as composition, and every screen inherits the same feel.
Press feedback in particular should be **one widget/component used everywhere**.

### 5. Build the screens, wire real state

Real navigation, real state, real interactions. A port that renders static pixels is a
screenshot with extra steps. Split state by lifetime — app-wide vs per-session vs per-widget
— so a tap in a hot loop cannot rebuild the world.

### 6. Verify visually — the part everyone skips

`references/visual-verification.md`. In short: render every screen to a PNG, open every PNG,
crop and zoom anything suspicious, fix, re-render. Also render at least one screen in a
*light* theme and one in a *high-contrast/neon* theme; token bugs hide in the default theme
and scream in the others.

### 7. Ship the checks

Static analysis clean, tests pass, a real build for the target platform succeeds. Report
honestly which of those you actually ran. If a build failed for an environment reason, say
which and why — do not claim it passed.

## Design judgement (the taste half)

`references/ui-checklists.md` has the full list. The parts that matter most:

- **Hierarchy is subtraction.** One primary action per screen. If two things shout, neither
  is heard. The CTA gets the accent fill; everything else earns attention by contrast alone.
- **Motion is either feedback or reveal.** Feedback tracks the finger (60–200ms). Reveal
  draws data in once (700ms–1.6s). Nothing in between, nothing decorative, nothing looping
  unless it carries meaning (a live/offline dot, the "you are here" marker).
- **Empty and locked states are features.** A locked tile that does nothing on tap is a bug;
  it should shake and say what unlocks it. An empty search should name the fix.
- **Numbers are typography.** Tabular figures for anything that changes, a display face for
  metrics, monospace for micro-labels. This is most of what makes an "instrument panel" UI
  feel expensive.
- **Contrast survives the theme switch.** Every colour pair must work in the lightest and
  darkest preset the product ships.
- **Respect the platform.** Do not draw a fake status bar or home indicator. Do not clamp
  text scaling to 1.0 — clamp to a range you have tested (0.9–1.3) and make tiles degrade
  with `Expanded`/`ellipsis` instead of overflowing.

## References

| File | Use it for |
| --- | --- |
| `references/design-tokens.md` | colour maths (oklch/oklab), type ramps, spacing, radii, motion constants |
| `references/html-to-flutter.md` | CSS → Flutter mapping table and the traps that bite every time |
| `references/visual-verification.md` | golden/screenshot loop, test-harness gotchas, image inspection |
| `references/tooling.md` | CLIs, packages, plugins, font pipeline, what to install and why |
| `references/ui-checklists.md` | pre-ship review checklist: states, a11y, responsive, perf |
| `references/case-study-engram.md` | a full worked port (8 screens, 32 presets) and the bugs it hit |

## Assets

| File | Use it for |
| --- | --- |
| `assets/gen_tokens.py` | parse `oklch()`/hex CSS variables → Dart or TS token file |
| `assets/fetch_fonts.sh` | download Google Fonts as static TTFs for bundling (offline-safe) |
| `assets/oklab.dart` | drop-in Oklab colour mixing for Flutter (CSS `color-mix` parity) |
| `assets/golden_harness.dart` | reusable Flutter golden-test scaffold with font loading |

---

# Appendix: reference files (inlined)


## `references/case-study-engram.md`

# Case study: ENGRAM (HTML prototype → Flutter, 8 screens)

A real port, end to end, with the mistakes. Use it as a shape to copy.

**Input**: a 2,137-line single-file HTML prototype — 8 phone screens rendered side by side,
32 oklch colour presets, three Google Fonts, bespoke SVG icons, SVG charts with
`stroke-dasharray` reveal animations, and a `<script>` block holding the interaction script.
Plus a written brief for a *different* product (an SAT app, 5 screens, neon palette).

**Output**: a Flutter app — 44 Dart files, all 8 screens, real navigation and state, all 32
presets, 16 passing tests including a golden per screen, clean analyzer, web + Android builds.

## What was done, in order

1. **Read all 2,137 lines** — tokens, every screen's markup, every CSS component block, and
   the JS. The JS is where the toast copy, the 1.5s answer hold, the locked-tile shake and
   the "Deck loaded · 0% bandwidth" confirmation live.

2. **Named the brief/design conflict in two sentences** and picked the artefact the user
   pointed at (the HTML) as the visual source of truth, while applying the brief's engineering
   requirements (Provider, offline-first, no network, dispose everything, 60fps). Said so in
   the summary rather than silently choosing.

3. **Generated the token layer.** A ~150-line Python script parsed `:root` plus every
   `[data-theme]` block, resolved `oklch()` to sRGB with the browser transform, and emitted
   32 `AppPalette` const instances. Derived tokens (`accent-bright` = 58% mix toward white)
   were computed in the generator.

4. **Bundled the fonts** (Space Grotesk / Inter / IBM Plex Mono) as static TTFs via a shell
   script, rather than `google_fonts`, because the product is offline-first and goldens need
   the real faces.

5. **Built the primitive layer first**: `Pressable`, `SurfaceCard`, `AppChip`, `Eyebrow`,
   `CircleIconButton`, `ProgressTrack`, `TopBar`, `CountUpText`, `RiseIn`, `EngramSwitch`,
   `ToastHost`, `AppIcon` (SVG paths + `flutter_svg`), then the two `CustomPainter` charts
   (radar, 30-day trend) and the small ones (goal ring, streak calendar).

6. **Built the 8 screens and the shell**, wired real state (`ThemeController` / `AppState` /
   `GameController`), then real interactions: locked node shakes and toasts how many gates
   remain, answers resolve then auto-advance, the deck ends in results, the target choice
   writes back to the dashboard metric.

7. **Rendered every screen as a golden and looked at all of them.** Then cropped and zoomed
   the header and the radar interior. Then rendered the dashboard in `volt` (neon) and
   `paper` (light).

8. **Ran the checks and reported honestly**: analyzer clean, 16 tests, web build green,
   Android build initially red for an environment reason (Gradle ignored the shell proxy) —
   reported as unverified, fixed with `GRADLE_OPTS`, then reported green.

## The bugs the screenshots caught

None of these would have failed a test. All of them were obvious in an image.

| Symptom in the PNG | Cause |
| --- | --- |
| Top of a dark screen washed out white | `BoxDecoration` ignores `color` when `gradient` is set; the gradient faded to transparent and composited against white |
| Rectangular red smudge on the score card | same bug inside a card's radial wash |
| Radar drew rings and axes but no data polygon | golden pumped once for 3s; the controller baselines on its first tick, so `t` was still 0 |
| Answer reveal showed no accent fill after a tap | same one-pump problem, this time for `AnimatedContainer` |
| "Growth Scientist · LV" wrapping to a second line | no `maxLines`/`ellipsis` in a tight header row |
| Yellow-black overflow stripes on path tiles | grid `mainAxisExtent` sized for a one-line title |
| Three horizontal overflows | `Row`s with two `Text` children and no `Flexible` |
| Text fields throwing on mount | screen roots had no `Material` ancestor |

## Decisions worth reusing

- **Charts as painters, not a chart package.** Bespoke visuals, no dependency, animates with
  zero widget rebuilds, `RepaintBoundary` isolates the repaint.
- **One controller per chart, staged by sub-windows** instead of nine controllers for nine
  elements.
- **State split by lifetime.** The session controller is created and disposed with the quiz
  screen, so an answer tap — the hottest loop in the app — cannot rebuild the dashboard.
- **Prototype chrome dropped.** No fake `9:41` bar, no drawn home indicator; `SafeArea` and
  the real OS chrome instead.
- **Text scaling clamped to 0.9–1.3**, with `Expanded` + `ellipsis` in fixed-height tiles, so
  large-text users get a degraded-but-correct layout rather than overflow stripes.
- **A screen-map table in the README** — prototype screen → Dart file → how it is reached.
  It is the first thing the next person needs.

## Time sinks to avoid next time

- Not pumping twice in goldens (cost two full regenerate cycles).
- Guessing at an overflow's source instead of reading the `RenderFlex` dump, which names the
  creating widget and file:line.
- Assuming a build passed because the shell reported exit 0 — a piped `tail` masks the real
  exit code. Check the build output for the artefact path.


## `references/design-tokens.md`

# Design tokens

The token layer is the contract between the design and the code. Everything else in the UI
is composition. Get this right and screens fall out almost for free; get it wrong and every
screen is wrong in the same way.

## Colour: work in oklch/Oklab, not sRGB

Modern CSS designs author colour in `oklch(L C H)` and blend with
`color-mix(in oklch, A n%, B)`. Oklab is perceptually uniform: a 50% mix looks 50% of the way
there. sRGB interpolation does not — it dips through muddy, desaturated mid-tones, most
visibly when mixing a saturated accent with a dark surface, which is exactly what every dark
UI does for its tinted chips and badges.

Consequences for a port:

- **Resolve base tokens once, offline.** Parse the design's `oklch()` values and convert to
  sRGB hex with the same transform the browser uses (`assets/gen_tokens.py`). Commit the
  generated file.
- **Do runtime blends in Oklab.** `Color.lerp` (Flutter), `mix()` (sRGB in most CSS
  preprocessors) and `chroma.mix(a, b)` default to the wrong space. Use `assets/oklab.dart`
  or `chroma.mix(a, b, t, 'oklab')`.
- **`color-mix(in oklch, X 20%, transparent)` is just alpha.** CSS resolves a transparent mix
  to X at 20% alpha. Do not run it through the Oklab path.
- **Mixing with `white` keeps the source hue.** White has undefined hue; the polar
  interpolation carries the chromatic colour's hue and only moves L and C. Common idiom:
  `--accent-bright: color-mix(in oklch, var(--accent) 58%, white)` — a light stroke colour
  derived from a dark brand fill.

Reference oklch → sRGB (the maths, condensed):

```
oklch(L,C,H) → oklab: a = C·cos(H), b = C·sin(H)
oklab → LMS':  l' = L + 0.3963377774a + 0.2158037573b
               m' = L - 0.1055613458a - 0.0638541728b
               s' = L - 0.0894841775a - 1.2914855480b
LMS = (l'³, m'³, s'³)
linear RGB   r = +4.0767416621l -3.3077115913m +0.2309699292s
             g = -1.2684380046l +2.6097574011m -0.3413193965s
             b = -0.0041960863l -0.7034186147m +1.7076147010s
→ sRGB gamma, clamp
```

### The token set that covers ~every dark/light product UI

```
surfaces   app-bg, surface, surface-2, surface-3
text       fg, muted, dim
strokes    border, border-strong
brand      accent, accent-bright, accent-2, on-accent
data hues  6-ish categorical hues, tuned to sit beside the brand
semantic   ok, warn, error (often aliases of the above)
```

`on-accent` matters more than it looks: it is the ink placed on an accent fill, and it flips
between near-black and near-white depending on the preset. A neon-lime accent needs dark ink;
a deep-red accent needs light ink. Store it per preset, never compute it at the call site.

### Multi-theme is a structure, not a feature

If the design ships N presets, model a `Palette` value type with one field per token and a
list of instances. Then:

- theme switch = swap one object, no interpolation between presets (they are discrete)
- light presets carry an `isLight` flag that drives system-bar brightness and shadow strength
- every screen reads tokens through one accessor (`context.palette.accent`), never a constant

Test at least the default, one light preset and one high-chroma preset. Token bugs
(hard-coded greys, transparent-over-nothing gradients) are invisible in the default and
obvious in the outliers.

## Type

Copy the ramp from the design; do not invent one. Practical rules from real ports:

- **Three families max**: display (headings + numerics), body (prose), mono (micro-labels).
  The mono uppercase micro-label is what makes technical UIs feel like instruments.
- **CSS `letter-spacing` is in `em`; Flutter/RN want logical pixels.** Multiply: `px = em ×
  fontSize`. Forgetting this is the single most common reason ported text "feels off".
- **`font-variant-numeric: tabular-nums` → `FontFeature.tabularFigures()`.** Mandatory for
  any number that animates or updates, otherwise the layout jitters.
- **CSS `line-height: 1.45` → Flutter `height: 1.45`** (same ratio semantics), but note
  Flutter adds leading differently; expect ±1px and do not chase it.
- **Bundle fonts, don't fetch them.** `google_fonts` downloads on first paint — fine for a
  demo, wrong for an offline-first product and wrong for a golden test. Use
  `assets/fetch_fonts.sh`.

Ramp shape that works (sizes from a real 376pt-wide phone design):

| Role | Family | Size | Weight | Tracking |
| --- | --- | --- | --- | --- |
| hero metric | display | 46 | 700 | -0.02em |
| screen title | display | 18 | 700 | -0.01em |
| card title | display | 13.5 | 600 | 0 |
| metric | display | 17–18 | 700 | -0.01em, tabular |
| question / lede | body | 16.5 | 500 | -0.005em, 1.45 |
| body | body | 12–13.5 | 500 | 0, 1.4 |
| chip / eyebrow | mono | 8–9.5 | 500 | 0.1–0.2em, uppercase |

## Spacing, radii, shadows

- One gutter constant (16 is the usual answer for phones) and stick to it.
- Radii are a small closed set — card 24, tile 20, small 18, control 14–16, pill 999. Name
  them; never type a raw radius in a screen file.
- Shadows in dark UIs read as *glow*, not drop shadow: colour = accent at 20–40% alpha, large
  blur, small offset. Reuse the same two or three recipes.

## Motion

Two speeds, no more:

```
feedback  60–200ms   press scale, colour swap, toggle       tracks the finger
reveal    700ms–1.6s chart draw-in, count-up, entrance      plays once
```

Curves worth copying from CSS:

| CSS | Flutter |
| --- | --- |
| `cubic-bezier(0.2, 0.8, 0.2, 1)` (entrance) | `Cubic(0.2, 0.8, 0.2, 1)` |
| `cubic-bezier(0.4, 0, 0.2, 1)` (standard) | `Cubic(0.4, 0.0, 0.2, 1.0)` |
| `ease-out` count-up (`1-(1-p)³`) | `Curves.easeOutCubic` |

Rules:

- **Ambient loops need a reason.** A breathing "offline" dot earns it; a pulsing decorative
  border does not. Budget: two or three loops per screen, each on a small subtree.
- **Honour reduce-motion.** CSS `@media (prefers-reduced-motion: reduce)` → Flutter
  `MediaQuery.disableAnimationsOf(context)`. Reveals jump to their end state; feedback can
  stay (it is not vestibular).
- **Stage multi-part reveals inside one controller** by mapping global progress onto
  sub-windows, instead of spawning a controller per element:

```dart
double window(double t, double start, double end) =>
    ((t - start) / (end - start)).clamp(0.0, 1.0);
```

## Generated-file hygiene

Every generated token file starts with:

```
// GENERATED — do not edit by hand.
// Source: <path to design>. Regenerate: python3 tools/gen_tokens.py
```

and the generator lives in the repo, not in your scratchpad. The next person to change a
colour must be able to re-run it.


## `references/html-to-flutter.md`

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


## `references/tooling.md`

# Tooling

What to reach for, and why. Bias: few dependencies, generators in-repo, everything runnable
offline after first setup.

## Flutter

| Need | Choice | Why |
| --- | --- | --- |
| state | `provider` + `ChangeNotifier` | enough for app + per-flow state; split by lifetime, not by feature |
| persistence (prefs) | `shared_preferences` | the `localStorage` equivalent |
| icons from a design | `flutter_svg` + the design's own path data | Material glyphs have different stroke weights; caching is per string+tint |
| charts | hand-written `CustomPainter` | bespoke look, zero deps, animates without rebuilding widgets |
| fonts | bundled TTFs in `assets/fonts` | `google_fonts` fetches at runtime — breaks offline-first and goldens |
| formatting | hand-rolled thousands separator | `intl` is a large dep for one fixed en-US format; add `intl` the moment real localisation appears |
| tests | `flutter_test` goldens | full-screen renderer with no device |

Commands:

```bash
flutter create --org com.example --project-name app --platforms=android,ios,web app_dir
flutter pub get
flutter analyze
flutter test
flutter test --update-goldens
flutter build web --release
flutter build apk --debug
flutter run --profile          # + performance overlay, on real hardware
dart format --line-length 100 lib test
```

Environment gotchas seen in sandboxes:

- **Loopback HTTP blocked by a proxy** breaks `flutter test` with
  `HttpException: Connection closed before full header was received, uri = http://127.0.0.1:PORT`.
  Fix: `NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost flutter test`.
- **Gradle ignores shell proxy vars** →
  `[!] Gradle threw an error while downloading artifacts from the network`.
  Fix: `GRADLE_OPTS="-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=PORT -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=PORT" flutter build apk`.
  First Android build downloads a lot — run it in the background and keep working.

## Fonts

`assets/fetch_fonts.sh` downloads static TTFs from Google Fonts. The trick: the CSS API serves
woff2 to modern user agents (Flutter cannot load woff2) and EOT to an IE6 UA. An **old-Android
UA gets plain TTF**:

```
Mozilla/5.0 (Linux; U; Android 4.0.3; en-us) AppleWebKit/534.30 (KHTML, like Gecko) Version/4.0 Mobile Safari/534.30
```

Always verify the magic bytes after download (`00010000`, `true`, or `OTTO`) — a silently
wrong format shows up much later as a fallback face in your goldens.

## Token generation

`assets/gen_tokens.py` — parses `oklch()`/hex custom properties out of a CSS/HTML file and
emits Dart or TypeScript. Notes:

- Select **palette blocks only**. A selector like `[data-theme="x"]` also matches decorative
  rules (`.swatch[data-theme="x"]`); filter to blocks that contain a required token or you
  will overwrite real palettes with empty ones.
- Handle derived tokens (`color-mix(... , white)`) in the generator, not by hand.
- Emit a `GENERATED — do not edit` header naming the source and the regenerate command.

## Image inspection

Pillow, for cropping and upscaling screenshots before reading them:

```bash
python3 -c "from PIL import Image; im=Image.open('a.png'); im.crop((0,0,376,64)).resize((1128,192), Image.LANCZOS).save('/tmp/c.png')"
```

## Browser / running-app screenshots

Whatever screenshot capability your agent/environment has — a browser-automation tool, a
Playwright/Puppeteer CLI script, or a plain `flutter build` + emulator screenshot — use it. The
point is not the tool, it is that you actually render the screen and look at the PNG (see
`visual-verification.md`). If nothing is available, ask the user for one screenshot per screen
rather than skipping verification.

## Adjacent guidance worth having, if your setup has it

Not part of this skill, but genuinely useful alongside it if your agent has an equivalent:
broader style/palette/font-pairing menus and per-stack component guidance; chart/dashboard
design guidance (read before writing any chart code); web-specific performance guidance.

## Repo hygiene for a design port

```
tools/gen_tokens.py      committed and runnable
tools/fetch_fonts.sh     committed and runnable
docs/PERFORMANCE.md      what the frame budget goes on, what is still unmeasured
README.md                screen map (prototype → file → how it is reached), design system,
                         state model, test gotchas
test/goldens/*.png       the visual contract
```

The screen map table is the highest-value thing in the README: it tells the next person which
file to open for the screen they are looking at.


## `references/ui-checklists.md`

# UI/UX checklists

Run these before calling a screen done.

## Every component ships its state matrix

For each interactive component, decide and build:

- idle
- pressed (feedback within 100ms, always)
- selected / active
- disabled or locked — and what it *says* when tapped anyway
- loading (if it can be slow)
- error / invalid
- resolved (post-action state, e.g. correct/wrong/reveal on an answer)

A locked control that silently ignores taps is the most common UX bug in ported designs. Shake
it, toast it, tell the user what unlocks it.

## Every list ships its edge states

- empty by default ("nothing here yet" + the action that fills it)
- empty by filter ("no matches" + how to widen — different copy from the above)
- one item (does the layout still make sense?)
- very many items (lazy build, fixed extents where possible)
- longest realistic string in each cell

## Hierarchy

- One primary action per screen, one accent fill.
- Secondary actions: outline or ghost, never a second filled accent.
- Destructive actions: distinct colour, and a confirmation for anything irreversible.
- Read the screen at arm's length: the first thing you notice should be the thing the screen
  is for.

## Copy

- Micro-labels uppercase mono, sentence case for prose. Do not mix arbitrarily.
- Numbers formatted consistently (thousands separators, units attached, tabular figures).
- Say what happened, not that something happened: "Target raised to 12,000. Harder questions
  queued for tomorrow." beats "Updated."
- Error text names the fix.

## Accessibility

- Touch targets ≥ 44×44 logical px, including icon buttons.
- Every icon-only control has a semantic label.
- Live regions for text that changes without interaction (search result counts, status).
- Colour is never the only signal — pair with an icon, label or position.
- Contrast: body text ≥ 4.5:1, large text ≥ 3:1, in **every** theme preset.
- Focus is visible for keyboard/switch users; do not delete the focus ring.
- Text scaling: honour a tested range (e.g. 0.9–1.3) and make tiles degrade with
  `Expanded`/`ellipsis`. Clamping to 1.0 is a bug, not a design decision.
- Reduce-motion honoured: reveals jump to end state.

## Layout robustness

- No `Row` of two texts without a `Flexible`/`Expanded` on one of them.
- Fixed-height tiles sized for the two-line case.
- Bottom bars sit above the gesture inset (`MediaQuery.paddingOf(context).bottom`).
- Nothing depends on the fake status bar or a device frame.
- Check the narrowest phone you support and one tablet width.

## Performance

- Long lists lazy (`ListView.builder`/slivers), fixed extents where the design allows.
- Charts and heavy custom paint under `RepaintBoundary`, driven by `repaint:` rather than
  `setState`.
- Animations that only transform (scale/translate/opacity) rather than triggering layout.
- State scoped by lifetime so a hot-loop notifier cannot rebuild unrelated screens.
- `const` constructors wherever the subtree is static.
- Dispose every controller.
- Expensive colour maths (Oklab, gradients) computed in `build`, not inside `paint` loops.

## Theming

- Every colour comes from a token accessor; grep for raw hex in screen files and remove them.
- Test the default, one light and one high-chroma preset visually.
- `on-accent` ink readable on every accent fill.
- System bars follow the theme (status bar icon brightness, nav bar colour).

## Before reporting done

- Static analysis clean.
- Tests pass — and say how many and what they cover.
- A real build for each target platform attempted; name any that failed and why.
- Every screen looked at as an image, at least once, at final state.
- README screen map updated.


## `references/visual-verification.md`

# Visual verification

You cannot review UI you have not looked at. This is the loop that turns "compiles" into
"matches the design".

## The loop

1. Render every screen to a PNG.
2. **Open every PNG** with the image-reading tool. Not a subset.
3. Crop and zoom anything suspicious (headers, dense rows, chart interiors, tight two-column
   rows) — a full phone screenshot at 376pt wide hides 8pt text problems.
4. Fix, re-render, re-open.
5. Repeat until nothing looks wrong. Then check one light preset and one high-chroma preset.

Real bugs this loop caught in one session, none of which any test would have failed on:
screen background painting transparent (gradient overrode `color`), the same bug again in a
card's radial wash, a chart whose value polygon never drew, header text wrapping to two lines,
three horizontal overflows, and a tile height that clipped its second title line.

## Flutter: goldens as the renderer

Goldens are the cheapest full-screen renderer available — no device, no emulator, no browser.

```bash
flutter test --update-goldens   # write PNGs
flutter test                    # assert they have not changed
```

Scaffold in `assets/golden_harness.dart`. Four things it gets right that a naive golden test
gets wrong:

**Load the real fonts.** The test binding substitutes a fallback face for families it does not
know, so text measures and paints wrong. Register the bundled TTFs with `FontLoader` in
`setUpAll`.

**Pump twice.** An `AnimationController` baselines on its *first* tick, so a single
`pump(Duration(seconds: 3))` leaves it at t=0 — charts render empty and implicit animations
never move. Always:

```dart
await tester.pump();                          // start tickers
await tester.pump(const Duration(seconds: 3)); // advance past every reveal
```

The same applies after a tap that triggers `AnimatedContainer` colour changes.

**Set a phone-sized surface.** The default 800×600 test window pushes below-the-fold content
out of a lazy list, so it never builds and never appears:

```dart
tester.view.physicalSize = const Size(1128, 2412);
tester.view.devicePixelRatio = 3;
```

**Drain the timers.** A `Future.delayed` still pending at test end fails the test
("Pending timers"). Pump past holds you triggered.

Do not use `pumpAndSettle` on a screen with an infinite animation — it times out. Pump fixed
durations instead.

## Inspecting images

Crop and upscale, then read the crop:

```bash
python3 -c "
from PIL import Image
im = Image.open('test/goldens/01_dashboard.png')
im.crop((0, 0, 376, 64)).resize((1128, 192), Image.LANCZOS).save('/tmp/crop_header.png')
"
```

Then open `/tmp/crop_header.png`. 3× upscale makes tracking, alignment and washed-out contrast
obvious.

## Non-Flutter renderers

- **Web**: whatever browser-automation you have (Playwright/Puppeteer script, a built-in
  browser tool) → screenshot, then look at the PNG. Same loop.
- **Any stack, running app**: launch it the way the project normally runs, screenshot it.
- **Static HTML**: open the file in a browser, screenshot at a few widths (390, 768, 1440).

## What to check in each screenshot

- Backgrounds actually painted (no white bleed at the top of a dark screen)
- Every text run inside its box, no ellipsis where the design has none
- Charts and painters drew their data layer, not only their grid
- Icon strokes match weight across the set
- Accent used exactly once per screen as a fill
- Baselines align in rows that mix display and mono type
- Light preset: shadows still read, borders still visible
- High-chroma preset: ink on accent fills is readable (this is what `on-accent` exists for)

## Report honestly

Say which checks ran: analyzer, tests, and a real build for each target. If a build failed for
environment reasons (no SDK, blocked network, proxy), name the failure and what it means — an
unverified target is unverified, not "should work".

---

# Appendix: asset scripts (inlined)


## `assets/fetch_fonts.sh`

```bash
#!/usr/bin/env bash
# Download Google Fonts as static TTFs for bundling.
#
# Why not `google_fonts` (Flutter) or a <link> (web): both fetch at runtime. That breaks
# offline-first apps, adds a first-paint stall, and makes golden tests render a fallback face.
#
# Usage:
#   ./fetch_fonts.sh OUT_DIR "Inter:400,500,600,700" "Space Grotesk:500,700"
#
# Output file names: Family-Weight.ttf (e.g. Inter-500.ttf).
set -euo pipefail

OUT="${1:?usage: fetch_fonts.sh OUT_DIR "Family:weights" ...}"
shift
mkdir -p "$OUT"

# The CSS API serves woff2 to modern UAs (unusable in Flutter) and EOT to IE-era UAs.
# This old-Android UA is the one that still gets plain TTF.
UA="Mozilla/5.0 (Linux; U; Android 4.0.3; en-us) AppleWebKit/534.30 (KHTML, like Gecko) Version/4.0 Mobile Safari/534.30"

fetch() { # family weight
  local family="$1" weight="$2"
  local query="${family// /+}"
  local file="$OUT/${family// /}-${weight}.ttf"
  local url
  url=$(curl -fsS -H "User-Agent: $UA" \
    "https://fonts.googleapis.com/css2?family=${query}:wght@${weight}&display=swap" \
    | grep -o 'https://[^)]*' | head -1)
  [ -n "$url" ] || { echo "!! no source for $family $weight"; exit 1; }
  curl -fsS -o "$file" "$url"
  # Verify the container: 00010000 (TrueType), 'true', or 'OTTO' (CFF). A silently wrong
  # format shows up much later as a fallback face in your screenshots.
  head -c4 "$file" | xxd -p | grep -qE '^(00010000|74727565|4f54544f)' \
    || { echo "!! $file is not a TTF/OTF"; exit 1; }
  printf '  %-32s %8s bytes\n' "$(basename "$file")" "$(stat -c%s "$file")"
}

for spec in "$@"; do
  family="${spec%%:*}"
  weights="${spec#*:}"
  IFS=',' read -ra list <<< "$weights"
  for w in "${list[@]}"; do fetch "$family" "$w"; done
done

echo "fonts ok → $OUT"
echo
echo "Flutter: declare them in pubspec.yaml, e.g."
echo "  fonts:"
echo "    - family: Inter"
echo "      fonts:"
echo "        - asset: assets/fonts/Inter-400.ttf"
echo "          weight: 400"
```


## `assets/gen_tokens.py`

```python
#!/usr/bin/env python3
"""Extract CSS design tokens (oklch / hex / rgb) and emit Dart or TypeScript.

Reads any file containing CSS custom properties — an HTML prototype, a stylesheet, a Figma
CSS export — and resolves every colour token to sRGB with the same transform a browser uses,
so an oklch-authored design ports without eyeballing values.

Usage:
    python3 gen_tokens.py DESIGN.html --out lib/theme/palettes.dart --lang dart
    python3 gen_tokens.py styles.css   --out src/tokens.ts          --lang ts
    python3 gen_tokens.py DESIGN.html --list          # show what it found, write nothing

Multi-theme designs: pass --theme-selector to pick the preset blocks (default
`[data-theme="..."]`). Blocks that do not contain --require-token are skipped, which keeps
decorative rules using the same selector (e.g. `.swatch[data-theme="x"]`) from clobbering a
real palette.
"""

import argparse
import math
import re
import sys

# ── oklch → sRGB ─────────────────────────────────────────────────────────────


def _srgb_from_linear(c):
    c = max(0.0, min(1.0, c))
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1 / 2.4)) - 0.055


def _rgb_hex(r, g, b):
    return "#%02X%02X%02X" % tuple(
        int(round(_srgb_from_linear(c) * 255)) for c in (r, g, b)
    )


def oklab_to_hex(L, a, b):
    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_**3, m_**3, s_**3
    return _rgb_hex(
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    )


def oklch_to_hex(L, C, H):
    h = math.radians(H)
    return oklab_to_hex(L, C * math.cos(h), C * math.sin(h))


def mix_toward_white(L, C, H, weight):
    """color-mix(in oklch, <color> weight%, white) — polar interpolation.

    White has no hue, so the chromatic colour's hue carries; only L and C move.
    """
    L2 = L * weight + 1.0 * (1 - weight)
    C2 = C * weight
    h = math.radians(H)
    return oklab_to_hex(L2, C2 * math.cos(h), C2 * math.sin(h))


# ── parsing ──────────────────────────────────────────────────────────────────

OKLCH = re.compile(r"oklch\(\s*([\d.]+)%\s+([\d.]+)\s+([\d.-]+)\s*\)", re.I)
HEX = re.compile(r"#([0-9a-f]{3}|[0-9a-f]{6})\b", re.I)
RGB = re.compile(r"rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)", re.I)
DECL = re.compile(r"--([a-z0-9-]+)\s*:\s*([^;]+);", re.I)
MIX_WHITE = re.compile(
    r"color-mix\(\s*in\s+oklch\s*,\s*var\(--([a-z0-9-]+)\)\s*([\d.]+)%\s*,\s*white\s*\)", re.I
)


def resolve_colour(value, block):
    """Resolve one declaration value to #RRGGBB, or None if it is not a colour."""
    value = value.strip()

    m = OKLCH.search(value)
    if m:
        return oklch_to_hex(float(m.group(1)) / 100, float(m.group(2)), float(m.group(3)))

    m = MIX_WHITE.search(value)
    if m:
        base = block.get(m.group(1), "")
        b = OKLCH.search(base)
        if b:
            return mix_toward_white(
                float(b.group(1)) / 100,
                float(b.group(2)),
                float(b.group(3)),
                float(m.group(2)) / 100,
            )

    m = HEX.search(value)
    if m:
        h = m.group(1)
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        return "#" + h.upper()

    m = RGB.search(value)
    if m:
        return "#%02X%02X%02X" % tuple(int(m.group(i)) for i in (1, 2, 3))

    if value.startswith("var("):
        ref = re.match(r"var\(--([a-z0-9-]+)\)", value)
        if ref and ref.group(1) in block:
            return resolve_colour(block[ref.group(1)], block)

    return None


def parse_blocks(css, theme_selector, require_token):
    """Return {theme_name: {token: raw_value}} — ':root' plus every preset block."""
    blocks = {}

    root = re.search(r":root\s*\{(.*?)\n\s*\}", css, re.S)
    if root:
        blocks["root"] = dict(DECL.findall(root.group(1)))

    pattern = theme_selector.replace("...", r'([a-z0-9_-]+)')
    for name, body in re.findall(re.escape("[") + pattern[1:] + r"\s*\{(.*?)\}", css, re.S | re.I):
        toks = dict(DECL.findall(body))
        if require_token and require_token not in toks:
            continue  # decorative rule sharing the selector, not a palette
        blocks[name] = toks

    return blocks


# ── emitters ─────────────────────────────────────────────────────────────────


def camel(token):
    head, *rest = token.split("-")
    return head + "".join(w.capitalize() for w in rest)


def emit_dart(blocks, source, class_name="AppPalette"):
    names = sorted({t for b in blocks.values() for t, v in b.items() if resolve_colour(v, b)})
    out = [
        "// GENERATED — do not edit by hand.",
        f"// Source: {source}. Regenerate: python3 tools/gen_tokens.py",
        "",
        "import 'package:flutter/material.dart';",
        "",
        f"class {class_name} {{",
        f"  const {class_name}({{required this.id,",
        *[f"    required this.{camel(n)}," for n in names],
        "  });",
        "",
        "  final String id;",
        *[f"  final Color {camel(n)};" for n in names],
        "}",
        "",
        f"const List<{class_name}> kPalettes = <{class_name}>[",
    ]
    for theme, block in blocks.items():
        out.append(f"  {class_name}(")
        out.append(f"    id: '{theme}',")
        for n in names:
            hexv = resolve_colour(block.get(n, ""), block) if n in block else None
            if hexv is None:
                base = blocks.get("root", {})
                hexv = resolve_colour(base.get(n, ""), base) or "#000000"
            out.append(f"    {camel(n)}: Color(0xFF{hexv[1:]}),")
        out.append("  ),")
    out.append("];")
    return "\n".join(out) + "\n"


def emit_ts(blocks, source):
    out = [
        "// GENERATED — do not edit by hand.",
        f"// Source: {source}. Regenerate: python3 tools/gen_tokens.py",
        "",
        "export const palettes = {",
    ]
    for theme, block in blocks.items():
        out.append(f"  '{theme}': {{")
        for token, value in block.items():
            hexv = resolve_colour(value, block)
            if hexv:
                out.append(f"    '{token}': '{hexv}',")
        out.append("  },")
    out.append("} as const;")
    out.append("")
    out.append("export type PaletteName = keyof typeof palettes;")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source")
    ap.add_argument("--out")
    ap.add_argument("--lang", choices=["dart", "ts"], default="dart")
    ap.add_argument("--theme-selector", default='[data-theme="..."]')
    ap.add_argument("--require-token", default=None,
                    help="skip blocks lacking this token, e.g. app-bg")
    ap.add_argument("--list", action="store_true", help="print what was found and exit")
    args = ap.parse_args()

    css = open(args.source, encoding="utf-8").read().split("</style>")[0]
    blocks = parse_blocks(css, args.theme_selector, args.require_token)
    if not blocks:
        sys.exit("no token blocks found — check --theme-selector")

    if args.list:
        for theme, block in blocks.items():
            colours = {t: resolve_colour(v, block) for t, v in block.items()}
            colours = {t: c for t, c in colours.items() if c}
            print(f"{theme}: {len(colours)} colour tokens")
            for t, c in colours.items():
                print(f"  --{t}: {c}")
        return

    text = emit_dart(blocks, args.source) if args.lang == "dart" else emit_ts(blocks, args.source)
    if args.out:
        open(args.out, "w", encoding="utf-8").write(text)
        print(f"wrote {args.out} ({len(blocks)} palettes)")
    else:
        print(text)


if __name__ == "__main__":
    main()
```


## `assets/golden_harness.dart`

```dart
// Reusable golden-test scaffold: renders every screen to a PNG you can open and review.
//
// Copy into test/, adjust the imports and the screen list. Run:
//   flutter test --update-goldens   # write PNGs to test/goldens/
//   flutter test                    # assert nothing moved
//
// Four details this gets right, each of which silently ruins goldens when missed:
//   1. Bundled fonts are registered — otherwise the test renderer substitutes a fallback
//      face and every measurement is wrong.
//   2. Two pumps. An AnimationController baselines on its FIRST tick, so a single long pump
//      leaves it at t=0: charts render empty, implicit animations never move.
//   3. A phone-sized surface. The default 800x600 window pushes below-the-fold content out
//      of a lazy list, so it never builds and never appears in the image.
//   4. Timers are drained. A pending Future.delayed at test end fails with "Pending timers".
//
// Never use pumpAndSettle on a screen with an infinite animation — it times out.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// import your app's theme + screens here.

/// Register the bundled typefaces with the test binding.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  const families = <String, List<String>>{
    // 'Inter': ['assets/fonts/Inter-400.ttf', 'assets/fonts/Inter-700.ttf'],
  };

  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpScreen(WidgetTester tester, Widget screen, {ThemeData? theme}) async {
    final view = tester.view;
    // iPhone-class metrics; pick whatever the design was drawn for.
    view.physicalSize = const Size(1128, 2412);
    view.devicePixelRatio = 3;
    addTearDown(() {
      view.resetPhysicalSize();
      view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: screen,
      ),
    );

    await tester.pump(); // start tickers
    await tester.pump(const Duration(seconds: 3)); // advance past every reveal
  }

  testWidgets('01 home', (tester) async {
    await pumpScreen(tester, const Placeholder());
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01_home.png'));
  });

  // Interaction states are worth a golden too — that is where colour bugs hide.
  testWidgets('01b home, pressed state', (tester) async {
    await pumpScreen(tester, const Placeholder());
    await tester.tap(find.text('Some option'));
    await tester.pump(); // kick the implicit colour animations
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01b_home_pressed.png'));
    await tester.pump(const Duration(seconds: 2)); // drain any hold timer
  });

  // Render the same screen in an outlier preset: token bugs are invisible in the default
  // theme and obvious in a light or high-chroma one.
  testWidgets('01 home, light preset', (tester) async {
    await pumpScreen(tester, const Placeholder() /*, theme: buildTheme(light) */);
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01_home_light.png'));
  });
}
```


## `assets/oklab.dart`

```dart
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Perceptual colour blending in Oklab — the Dart equivalent of CSS
/// `color-mix(in oklch, …)`.
///
/// Drop this next to your palette. Use it anywhere the design mixes colours:
/// tinted chips, hover surfaces, intensity ramps, disabled fills. `Color.lerp`
/// blends in sRGB, which dips through desaturated mid-tones — most visible when
/// mixing a saturated accent into a dark surface, i.e. the single most common
/// operation in a dark UI.
///
///   p.accent.pct(0.16)              // color-mix(in oklch, accent 16%, transparent)
///   p.accent.mixOk(p.surface, 0.30) // color-mix(in oklch, accent 30%, surface)
extension OkMix on Color {
  /// `color-mix(in oklch, this <percent>%, transparent)`.
  ///
  /// CSS resolves a transparent mix to a straight alpha reduction, so no
  /// Oklab round-trip is needed (or wanted — it would shift the hue).
  Color pct(double percent) => withValues(alpha: a * percent.clamp(0, 1));

  /// `color-mix(in oklch, this <amount>%, other)`.
  Color mixOk(Color other, double amount) {
    final t = amount.clamp(0.0, 1.0);
    final x = _Oklab.fromColor(this);
    final y = _Oklab.fromColor(other);
    return _Oklab(
      x.l * t + y.l * (1 - t),
      x.a * t + y.a * (1 - t),
      x.b * t + y.b * (1 - t),
      x.alpha * t + y.alpha * (1 - t),
    ).toColor();
  }
}

class _Oklab {
  const _Oklab(this.l, this.a, this.b, this.alpha);

  final double l, a, b, alpha;

  static _Oklab fromColor(Color c) {
    final r = _toLinear(c.r);
    final g = _toLinear(c.g);
    final bl = _toLinear(c.b);
    final lc = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * bl;
    final mc = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * bl;
    final sc = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * bl;
    final l_ = _cbrt(lc), m_ = _cbrt(mc), s_ = _cbrt(sc);
    return _Oklab(
      0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
      1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
      0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
      c.a,
    );
  }

  Color toColor() {
    final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
    final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
    final s_ = l - 0.0894841775 * a - 1.2914855480 * b;
    final lc = l_ * l_ * l_, mc = m_ * m_ * m_, sc = s_ * s_ * s_;
    return Color.from(
      alpha: alpha,
      red: _fromLinear(4.0767416621 * lc - 3.3077115913 * mc + 0.2309699292 * sc),
      green: _fromLinear(-1.2684380046 * lc + 2.6097574011 * mc - 0.3413193965 * sc),
      blue: _fromLinear(-0.0041960863 * lc - 0.7034186147 * mc + 1.7076147010 * sc),
    );
  }

  static double _cbrt(double x) =>
      x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

  static double _toLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double _fromLinear(double c) {
    final v = c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
    return v.clamp(0.0, 1.0).toDouble();
  }
}
```


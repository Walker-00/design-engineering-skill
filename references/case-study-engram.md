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

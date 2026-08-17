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

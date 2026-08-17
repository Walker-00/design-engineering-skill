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

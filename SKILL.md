---
name: design-engineering
description: >
  Turn a design — an HTML/CSS prototype, a Figma export, a screenshot, or a written brief —
  into production UI that actually looks like the design, in Flutter, React/Tailwind, SwiftUI,
  or plain HTML. Covers design-token extraction (including oklch/oklab colour maths), type
  ramps, motion systems, component state matrices, and a screenshot-based verification loop
  that catches the layout and colour bugs a human reviewer would catch.
  Use when the user says "convert this design", "port this prototype", "make this look good",
  "build the UI for X", "match the mockup", "design system", "improve this UI/UX", or hands
  over an HTML prototype / design file / screenshot and wants real code.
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

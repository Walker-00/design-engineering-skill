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

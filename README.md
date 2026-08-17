# design-engineering

Turns a design — an HTML/CSS prototype, a Figma export, a screenshot, or a written brief —
into production UI that actually looks like the design, in Flutter, React/Tailwind, SwiftUI,
or plain HTML. Two ideas carry most of the value: **extract tokens, don't eyeball them**, and
**look at your output** — render every screen to a PNG and actually open it.

Originally written as a Claude Code skill; this folder works as-is with Claude Code, Codex,
and Gemini CLI, and the single merged file works with anything that only takes one prompt.

## Screenshots

Four completely different UIs, same component markup — only the token values (`--bg`,
`--text`, `--accent`, `--accent2`) changed. This is the skill's whole first principle in one
picture: extract the tokens, and the rest is composition.

| | |
|---|---|
| ![Solar Ledger palette](screenshots/solar.png) | ![Botanical palette](screenshots/botanical.png) |
| ![Signal Red palette](screenshots/signal.png) | ![Nordic Paper palette](screenshots/nordic.png) |

Source for these: [`demo/sampler.html`](demo/sampler.html) — one file, four `data-palette`
values, rendered with headless Chromium. Regenerate after editing it:

```bash
for p in solar botanical signal nordic; do
  chromium --headless --disable-gpu --hide-scrollbars \
    --force-device-scale-factor=2 --window-size=960,660 \
    --screenshot="screenshots/$p.png" "file://$PWD/demo/sampler.html?palette=$p"
done
```

## Install

**Quickest, any agent** — [`npx skills`](https://github.com/vercel-labs/skills) reads
`SKILL.md` off GitHub directly and installs it for whichever agent you tell it:

```bash
npx skills add Walker-00/design-engineering-skill
```

**Claude Code**, by hand — copy the whole folder in as a skill, either for one project or for
every project on the machine:

```bash
# project-scoped
cp -r design-engineering-skill <your-project>/.claude/skills/design-engineering

# every project on this machine
cp -r design-engineering-skill ~/.claude/skills/design-engineering
```

Claude loads `SKILL.md` automatically when a task matches (porting a prototype, matching a
mockup, building/improving a UI), and reads `references/*.md` / runs `assets/*` on demand —
nothing is loaded up front. You can also invoke it directly: `/design-engineering`.

**Codex** — drop `AGENTS.md` (from this folder) at your project root, alongside
`references/` and `assets/`. If you already have an `AGENTS.md`, append this one's content to
it, or add a line pointing at this folder.

**Gemini CLI** — same idea with `GEMINI.md` at your project root.

**Anything else** (ChatGPT, Cursor rules, a different agent, or just pasting into a chat) —
use `design-engineering-full.md`. It's the same content with `references/` and `assets/`
inlined into one file, so there's nothing else to attach.

## What's in here

```
SKILL.md                    Claude Code entry point (has YAML frontmatter)
AGENTS.md                   same content, for Codex
GEMINI.md                   same content, for Gemini CLI
design-engineering-full.md  everything inlined into one file — for anything else
references/
  design-tokens.md           colour maths (oklch/Oklab), type ramps, spacing, motion
  html-to-flutter.md         CSS → Flutter mapping table + the traps
  visual-verification.md     screenshot/golden loop, harness gotchas
  tooling.md                 CLIs, packages, font pipeline
  ui-checklists.md           pre-ship review: states, a11y, layout, perf
  case-study-engram.md       a full worked port, including the bugs
assets/
  gen_tokens.py               CSS oklch/hex → Dart or TS token file
  fetch_fonts.sh              Google Fonts → static TTFs for bundling
  oklab.dart                  drop-in CSS color-mix parity for Flutter
  golden_harness.dart         golden-test scaffold that renders every screen
demo/
  sampler.html                the 4-palette component sampler used for the screenshots above
screenshots/
  solar.png, botanical.png, signal.png, nordic.png   that sampler, rendered + reviewed
```

## Quick use

```bash
# tokens out of an HTML/CSS design
python3 assets/gen_tokens.py DESIGN.html --require-token app-bg --lang dart --out lib/theme/palettes.dart

# bundle the typefaces
bash assets/fetch_fonts.sh assets/fonts "Inter:400,500,600,700" "Space Grotesk:500,600,700"

# render and review
flutter test --update-goldens && open test/goldens/*.png
```

`gen_tokens.py`/`fetch_fonts.sh` are Flutter/Dart-flavored by default (see `--lang` for TS);
the ideas — extract don't eyeball, always look at a render — apply to any stack.

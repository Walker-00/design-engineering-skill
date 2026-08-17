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

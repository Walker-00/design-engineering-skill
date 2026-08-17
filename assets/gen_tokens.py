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

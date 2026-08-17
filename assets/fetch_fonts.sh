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

#!/usr/bin/env bash
# Build app icons from your own art in packaging/local/ (git-ignored):
#   icon_source.(png|jpg)   the image
#   icon_crop.txt           optional "x y size" square crop, in source pixels
# Output: packaging/local/icons/{ios/*.png, mac/GoldenEye.icns}. Without art,
# nothing is written and the builds keep the original reticle icon.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
L="$ROOT/packaging/local"
SRC="$(ls "$L"/icon_source.* 2>/dev/null | head -1 || true)"
[ -n "$SRC" ] || { echo "no packaging/local/icon_source.*: keeping the default icon"; exit 0; }
CROP=""; [ -f "$L/icon_crop.txt" ] && CROP="$(cat "$L/icon_crop.txt")"
rm -rf "$L/icons"
# shellcheck disable=SC2086
swift "$ROOT/packaging/make_icon.swift" "$SRC" "$L/icons" $CROP
IS="$L/icons/mac/GoldenEye.iconset"; mkdir -p "$IS"
for s in 16 32 128 256 512; do
  sips -z $s $s "$L/icons/mac/icon_1024.png" --out "$IS/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2)); sips -z $d $d "$L/icons/mac/icon_1024.png" --out "$IS/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$IS" -o "$L/icons/mac/GoldenEye.icns"
echo "built $L/icons/mac/GoldenEye.icns"

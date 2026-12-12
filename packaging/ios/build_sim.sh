#!/usr/bin/env bash
#
# Build GoldenEye for the iOS Simulator and run it there.
#
# Usage: packaging/ios/build_sim.sh [simulator-udid] [game args...]
#
# Needs: SDL2 for iOS in deps-ios/ (static, built from the SDL2 2.30 source),
# and data/ in the repo root with your own ROM plus the generated sidecars
# (tools_pc/d43_emit.py, d69_emit.py, d88_emit.py --regen). The data is
# copied into the app's Documents folder in the Simulator only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
UDID="${1:-booted}"; shift || true
D="$ROOT/deps-ios/iphonesimulator"
B="$ROOT/build-iossim"
BUNDLE_ID="local.goldeneye-pc-port.ios"

cmake -S "$ROOT" -B "$B" -DROMID=ntsc-final -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphonesimulator \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 -DPORT_ADDR_BASE=0x7000000000 \
  -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
  -DSDL2_INCLUDE_DIR="$D/include/SDL2" "-DSDL2_LIBRARY=$D/lib/libSDL2main.a;$D/lib/libSDL2.a" \
  -DZLIB_INCLUDE_DIR="$(xcrun --sdk iphonesimulator --show-sdk-path)/usr/include" -DZLIB_LIBRARY=z >/dev/null
cmake --build "$B" -j 10
codesign --force --sign - "$B/GoldenEye.app"

xcrun simctl install "$UDID" "$B/GoldenEye.app"
C="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)"
mkdir -p "$C/Documents/data"
for f in ge007.ntsc-final.z64 pcmodels-ntsc-final pccg-ntsc-final; do
  [ -e "$C/Documents/data/$f" ] || cp -R "$ROOT/data/$f" "$C/Documents/data/"
done
xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" "$@"

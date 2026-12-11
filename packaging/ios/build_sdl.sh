#!/usr/bin/env bash
#
# Build static SDL2 2.30.11 for iOS (device and Simulator) into deps-ios/.
#
# Applies packaging/ios/sdl2-2.30.11-ios.patch:
#   - attach SDL's window to the app's UIScene (required by the iOS 27 SDK)
#   - read Nintendo pads' face buttons by their printed letters (A is A)
#
# Usage: packaging/ios/build_sdl.sh [path-to-SDL2-2.30.11-source]
# Without a path the release tarball is downloaded from GitHub.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VER=2.30.11
SRC="$ROOT/deps-ios/SDL2-$VER-src"
WORK="$ROOT/deps-ios/build"

if [ ! -d "$SRC" ]; then
  mkdir -p "$ROOT/deps-ios"
  if [ $# -ge 1 ]; then
    cp -R "$1" "$SRC"
  else
    curl -fsSL "https://github.com/libsdl-org/SDL/releases/download/release-$VER/SDL2-$VER.tar.gz" \
      | tar -xz -C "$ROOT/deps-ios"
    mv "$ROOT/deps-ios/SDL2-$VER" "$SRC"
  fi
  patch -d "$SRC" -p1 < "$ROOT/packaging/ios/sdl2-$VER-ios.patch"
fi

for SDK in iphoneos iphonesimulator; do
  cmake -S "$SRC" -B "$WORK/$SDK" -G Xcode -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=$SDK \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF -DCMAKE_INSTALL_PREFIX="$ROOT/deps-ios/$SDK" >/dev/null
  cmake --build "$WORK/$SDK" --config Release -- -sdk $SDK CODE_SIGNING_ALLOWED=NO >/dev/null
  cmake --install "$WORK/$SDK" --config Release >/dev/null
  echo "built deps-ios/$SDK"
done

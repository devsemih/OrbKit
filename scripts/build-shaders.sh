#!/bin/zsh
# Precompiles Shaders/Orb.metal into one .metallib per platform, shipped as package resources.
# Apps using OrbKit then never need Xcode's Metal Toolchain.
#
#   scripts/build-shaders.sh
#
# Needs the Metal Toolchain once: xcodebuild -downloadComponent MetalToolchain
set -euo pipefail
cd "$(dirname "$0")/.."

SRC=Shaders/Orb.metal
OUT=Sources/OrbKit/Resources
TMP=$(mktemp -d)
mkdir -p "$OUT"

build() {
  local sdk=$1 flag=$2
  xcrun -sdk "$sdk" metal -c "$SRC" -o "$TMP/$sdk.air" "$flag"
  xcrun -sdk "$sdk" metallib "$TMP/$sdk.air" -o "$OUT/OrbKit-$sdk.metallib"
  echo "  $OUT/OrbKit-$sdk.metallib"
}

build macosx          -mmacosx-version-min=14.0
build iphoneos        -mios-version-min=17.0
build iphonesimulator -mios-simulator-version-min=17.0
build xros            -mtargetos=xros1.0
build xrsimulator     -mtargetos=xros1.0-simulator
rm -rf "$TMP"

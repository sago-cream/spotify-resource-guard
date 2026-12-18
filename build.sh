#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
for arch in arm64 x86_64; do
  target="$arch-apple-macos13.0"
  clang -target "$target" -O2 -c Sources/Metrics.c -o "build/$arch.o"
  swiftc -target "$target" -O -import-objc-header Sources/Metrics.h Sources/*.swift Tests/PolicyTests.swift "build/$arch.o" -o "build/$arch" -framework AppKit -framework Carbon
done
lipo -create build/arm64 build/x86_64 -output build/spotify-resource-guard
build/spotify-resource-guard --self-test

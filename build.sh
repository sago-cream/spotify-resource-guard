#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
clang -O2 -c Sources/Metrics.c -o build/Metrics.o
swiftc -O -import-objc-header Sources/Metrics.h Sources/Policy.swift Tests/PolicyTests.swift Sources/main.swift build/Metrics.o -o build/spotify-resource-guard -framework AppKit -framework Carbon
build/spotify-resource-guard --self-test

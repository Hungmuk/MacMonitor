#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
xcrun clang -mmacosx-version-min=14 -fobjc-arc -O2 -c Sources/Hardware.m -o build/TestHardware.o
common=(-target arm64-apple-macosx14.0 -import-objc-header Sources/Hardware.h Sources/Model.swift build/TestHardware.o -framework IOKit -lIOReport)
xcrun swiftc "${common[@]}" Tests/ModelTests.swift -o build/ModelTests
./build/ModelTests
if [[ "${1:-}" == "--preview" ]]; then
    mkdir -p docs/images
    xcrun swiftc "${common[@]}" Sources/Card.swift Tests/Preview.swift -o build/Preview
    ./build/Preview --verify
fi

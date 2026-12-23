#!/bin/zsh
set -eu
cd "${0:A:h}"
app="$PWD/build/桌面监控.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
mkdir -p build/Monitor.iconset
xcrun swift -target arm64-apple-macosx14.0 Icon.swift build/Monitor.iconset "$app/Contents/Resources/Monitor.icns"
xcrun clang -mmacosx-version-min=14 -fobjc-arc -O2 -c Sources/Hardware.m -o build/Hardware.o
xcrun swiftc -O -whole-module-optimization -target arm64-apple-macosx14.0 -import-objc-header Sources/Hardware.h Sources/*.swift build/Hardware.o -framework IOKit -lIOReport -o "$app/Contents/MacOS/MacMonitor"
codesign --force --sign - --identifier org.macmonitor.desktop "$app"
codesign --verify --strict "$app"
echo "$app"

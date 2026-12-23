#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
tool="$PWD/build/dmg-tools/bin/dmgbuild"
if [[ ! -x "$tool" ]]; then
    echo 'Run python3 -m venv build/dmg-tools and build/dmg-tools/bin/python -m pip install -r Packaging/requirements.txt first.' >&2
    exit 1
fi
version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw Info.plist)
work=$(mktemp -d "$PWD/build/package.XXXXXXXX")
name="MacMonitor-${version}-arm64.dmg"
app="$work/桌面监控.app"
./test.sh
MACMONITOR_BUILD_DIR="$work" ./build.sh
xcrun swift -target arm64-apple-macosx14.0 Packaging/Backdrop.swift "$work"
"$tool" -s Packaging/dmg.py -D "app=$app" MacMonitor "$work/$name"
hdiutil verify "$work/$name"
# Validate the bytes users get after a normal copy out of the finished image.
mkdir "$work/volume" "$work/check"
hdiutil attach "$work/$name" -readonly -nobrowse -noautoopen -mountpoint "$work/volume"
trap 'hdiutil detach "$work/volume"' EXIT
test "$(readlink "$work/volume/Applications")" = /Applications
copied="$work/check/桌面监控.app"
ditto "$work/volume/桌面监控.app" "$copied"
codesign --verify --strict --deep --verbose=1 "$copied"
cmp "$app/Contents/MacOS/MacMonitor" "$copied/Contents/MacOS/MacMonitor"
cmp LICENSE "$copied/Contents/Resources/LICENSE.txt"
hdiutil detach "$work/volume"
trap - EXIT
(cd "$work" && shasum -a 256 "$name" > "$name.sha256")
echo "$work/$name"

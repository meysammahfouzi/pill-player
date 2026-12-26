#!/bin/sh
set -e
cd "$(dirname "$0")"
swift build -c release --product MiniPlayer
APP=build/MiniPlayer.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/MiniPlayer" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"
echo "Built $APP"

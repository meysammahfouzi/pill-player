#!/bin/sh
# Builds the player and puts it in the Applications folder.
set -e
cd "$(dirname "$0")"
sh build.sh

DEST=/Applications
if [ ! -w "$DEST" ]; then
    DEST="$HOME/Applications"
    mkdir -p "$DEST"
fi
APP="$DEST/Mini Player.app"

rm -rf "$APP"
ditto build/MiniPlayer.app "$APP"
# One copy only, so that "Open With" doesn't list the player twice.
rm -rf build/MiniPlayer.app
# Tells macOS about the app and the file types it opens.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"

echo "Installed $APP"

#!/bin/bash
set -euo pipefail

APP="Voice Widget.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo ":: cleaning"
rm -rf "$APP"

echo ":: structure"
mkdir -p "$MACOS" "$RESOURCES"

echo ":: compiling"
swiftc VoiceWidget.swift \
    -o "$MACOS/VoiceWidget" \
    -framework Cocoa \
    -framework AVFoundation \
    -O -whole-module-optimization

echo ":: bundling plist"
cp Info.plist "$CONTENTS/"

echo ":: bundling whisper"
WHISPER_BIN="/opt/homebrew/Cellar/whisper-cpp/1.8.4/bin/whisper-cli"
MODEL="$HOME/.local/share/whisper-models/ggml-base.en.bin"

if [ -f "$WHISPER_BIN" ]; then
    cp "$WHISPER_BIN" "$RESOURCES/whisper-cli"
    chmod +x "$RESOURCES/whisper-cli"
else
    echo "   !! whisper-cli not found at $WHISPER_BIN — skipping (will use homebrew at runtime)"
fi

if [ -f "$MODEL" ]; then
    cp "$MODEL" "$RESOURCES/ggml-base.en.bin"
else
    echo "   !! model not found at $MODEL — skipping (will use ~/.local path at runtime)"
fi

echo ":: signing (ad-hoc)"
codesign --force --deep -s - "$APP"

echo ":: done → $APP"
echo "   run: open \"$APP\""
echo "   install: cp -r \"$APP\" ~/Applications/"

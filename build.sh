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

echo ":: bundling icons"
cp lips.png "$RESOURCES/lips.png"
cp x_overlay.png "$RESOURCES/x_overlay.png"
cp ear.png "$RESOURCES/ear.png"

echo ":: whisper model"
MODEL="$HOME/.local/share/whisper-models/ggml-base.en.bin"
# whisper-cli uses homebrew at runtime (bundling breaks @rpath for libwhisper)
if [ -f "$MODEL" ]; then
    cp "$MODEL" "$RESOURCES/ggml-base.en.bin"
else
    echo "   !! model not found at $MODEL — will use ~/.local path at runtime"
fi

echo ":: signing (ad-hoc)"
codesign --force --deep -s - "$APP"

echo ":: packaging"
rm -f VoiceWidget.zip
ditto -c -k --sequesterRsrc --keepParent "$APP" VoiceWidget.zip
ZIP_SIZE=$(du -h VoiceWidget.zip | cut -f1 | xargs)

echo ":: done"
echo "   app:     $APP"
echo "   zip:     VoiceWidget.zip ($ZIP_SIZE)"
echo "   run:     open \"$APP\""
echo "   install: cp -r \"$APP\" ~/Applications/"

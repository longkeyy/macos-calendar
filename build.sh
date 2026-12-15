#!/bin/sh
set -eu
cd "$(dirname "$0")"
plutil -lint Info.plist
xcrun swift build -c release
exe=.build/release/macos-calendar
if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --sign "$SIGN_IDENTITY" "$exe"
  codesign --verify --strict "$exe"
fi
"$exe" --version

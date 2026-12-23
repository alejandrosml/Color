#!/bin/bash
# Two witnesses, to compare Color with: an empty Flutter application, and one
# of Apple's own parts alone. Each writes when it starts and when it is shown.
set -euo pipefail
ici="$(cd "$(dirname "$0")" && pwd)"; apps="$RUNNER_TEMP/temoins"; mkdir -p "$apps"
flutter="$COLOR_LOCAL_BUILD/flutter-toolchain/flutter/bin/flutter"
cd "$RUNNER_TEMP"
"$flutter" create --platforms ios --org fr.aisml --project-name temoin temoin > /dev/null
rm -rf temoin/test; cp "$ici/temoin.dart" temoin/lib/main.dart
(cd temoin && "$flutter" build ios --simulator --debug | tail -3)
cp -R temoin/build/ios/iphonesimulator/Runner.app "$apps/Flutter.app"
mkdir -p "$apps/Natif.app"
xcrun --sdk iphonesimulator swiftc -module-name Natif -target arm64-apple-ios17.0-simulator \
  "$ici/main.swift" -o "$apps/Natif.app/Natif"
cp "$ici/Natif.plist" "$apps/Natif.app/Info.plist"
codesign -s - "$apps/Natif.app"
for a in Flutter Natif; do echo "RESULTAT $a $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$apps/$a.app/Info.plist")"; done

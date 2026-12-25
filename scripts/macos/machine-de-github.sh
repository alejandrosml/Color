#!/bin/bash
# SPDX-License-Identifier: MIT
# Prépare un Mac de GitHub comme celui du projet : le Flutter et le Rust de la
# référence, le cache des dépendances, et un dossier des livraisons qui
# contient ces sources. Les mêmes programmes y construisent et essaient Color,
# sans rien ouvrir sur l'ordinateur de personne (demande du 22 décembre 2026).
#
#   machine-de-github.sh          depuis la racine du dépôt public
set -euo pipefail
version="$(sed -n 's/^version: *//p' prototypes/flutter-rust/pubspec.yaml)"
export COLOR_LOCAL_BUILD="$RUNNER_TEMP/outils"
travail="$RUNNER_TEMP/travail"
rust="$(python3 scripts/rust-reference.py --version)"
rustup toolchain install "$rust" --profile minimal
python3 scripts/rust-reference.py --verify "$(rustup which --toolchain "$rust" rustc)"
{
  echo "COLOR_LOCAL_BUILD=$COLOR_LOCAL_BUILD"
  echo "COLOR_RUST_VERSION=$rust"
  echo "RUSTUP_TOOLCHAIN=$rust"
  echo "TRAVAIL=$travail"
  echo "SOURCES=$travail/Color-$version-sources/Color"
} >> "$GITHUB_ENV"
flutter="$(python3 scripts/flutter-reference.py --version)"
mkdir -p "$COLOR_LOCAL_BUILD/flutter-toolchain" "$travail/Color-$version-sources"
git clone --quiet --depth 1 --branch "$flutter" https://github.com/flutter/flutter.git \
  "$COLOR_LOCAL_BUILD/flutter-toolchain/flutter"
python3 scripts/flutter-reference.py --verify "$COLOR_LOCAL_BUILD/flutter-toolchain/flutter"
git archive HEAD --prefix=Color/ | tar -x -C "$travail/Color-$version-sources"
python3 scripts/macos/mettre-flutter-a-jour.py "$travail"
sw_vers
xcodebuild -version

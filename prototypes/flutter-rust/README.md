# Color — l'application

L'interface de Color, en Dart avec Flutter, et ses lanceurs pour Mac, iPhone, iPad, Android, Windows et Linux. Le dessin lui-même vit dans le cœur en Rust, `../native-swift-rust/core/`, appelé par `lib/rust_document.dart`.

```sh
flutter pub get --enforce-lockfile
flutter analyze
# Avec le vrai cœur : sans cette variable, une grande partie des essais est sautée.
EDUPAINT_CORE_LIBRARY=/chemin/vers/libedupaint_core.so flutter test
```

- La version de Flutter est celle de `../../scripts/flutter-reference.json`.
- `lib/main.dart` lance l’application ; les fichiers `lib/studio_*.dart` qui commencent par « part of » forment l’atelier (voir `../../docs/ARCHITECTURE.md`) ; les autres fichiers portent chacun un sujet, écrit en tête.
- Les phrases sont en français dans le code et passent par `tr()` ; les tables des autres langues sont dans `lib/languages/`.
- Les images de référence de la feuille sont dans `test/`, avec les polices de l'application.

Color est fait par **Alejandro San Martin Lamas** — https://github.com/alejandrosml — sous licence MIT.

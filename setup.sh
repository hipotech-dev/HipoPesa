#!/usr/bin/env bash
# Creates the Flutter project, installs current compatible packages, applies the HipoPesa overlay.
set -euo pipefail
flutter --version
flutter create --org com.hipopesa --project-name hipopesa --platforms web hipopesa
cp -R overlay/. hipopesa/
cd hipopesa
flutter pub add flutter_riverpod go_router shared_preferences intl firebase_core firebase_auth cloud_firestore
flutter pub add flutter_localizations --sdk=flutter
flutter pub add material_ui
rm -f test/widget_test.dart
sed -i 's/^flutter:$/flutter:\n  generate: true/' pubspec.yaml
flutter gen-l10n
flutter analyze
flutter test --reporter expanded
echo "env/dev.json" >> .gitignore
echo "Run: flutter run -d chrome"

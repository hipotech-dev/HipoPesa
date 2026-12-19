#!/usr/bin/env bash
# Creates the Flutter project, installs current compatible packages, applies the HipoPesa overlay.
set -euo pipefail
flutter --version
flutter create --org com.hipopesa --project-name hipopesa --platforms web hipopesa
cp -R overlay/. hipopesa/
cd hipopesa
flutter pub add flutter_riverpod go_router shared_preferences intl firebase_core firebase_auth cloud_firestore cryptography
flutter pub add flutter_localizations --sdk=flutter
flutter pub add material_ui
flutter pub add pdf printing web image_picker
rm -f test/widget_test.dart
# Enable localisation code generation and bundle the Inter typeface.
sed -i 's/^flutter:$/flutter:\n  generate: true\n  fonts:\n    - family: Inter\n      fonts:\n        - asset: assets\/fonts\/Inter-Regular.ttf\n          weight: 400\n        - asset: assets\/fonts\/Inter-Medium.ttf\n          weight: 500\n        - asset: assets\/fonts\/Inter-SemiBold.ttf\n          weight: 600\n        - asset: assets\/fonts\/Inter-Bold.ttf\n          weight: 700\n        - asset: assets\/fonts\/Inter-ExtraBold.ttf\n          weight: 800/' pubspec.yaml
flutter gen-l10n
flutter analyze
flutter test --reporter expanded
echo "env/dev.json" >> .gitignore
echo "Run: flutter run -d chrome"

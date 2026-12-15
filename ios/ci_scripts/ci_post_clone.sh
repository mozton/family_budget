#!/bin/sh
#
# Xcode Cloud ejecuta este script justo después de clonar el repositorio.
#
# Flutter no viene instalado en la máquina de Xcode Cloud y el clone no trae
# nada de lo que Flutter y CocoaPods generan (todo está en .gitignore):
#
#   - ios/Flutter/Generated.xcconfig   (define FLUTTER_ROOT y los valores del build)
#   - ios/Pods/…                        (los xcfilelist de Pods que fallaban)
#   - .env                              (las 8 claves FIREBASE_*, asset de dotenv)
#
# Aquí se instala Flutter (misma versión que Codemagic), se crea el .env desde
# las variables del workflow y se generan esos archivos antes del Archive.
#
set -e

FLUTTER_VERSION="3.38.3"
REPO="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$REPO"

# 1. Flutter fijado a la versión del equipo.
if [ ! -x "$HOME/flutter/bin/flutter" ]; then
  git clone --depth 1 -b "$FLUTTER_VERSION" \
    https://github.com/flutter/flutter.git "$HOME/flutter"
fi
export PATH="$PATH:$HOME/flutter/bin"
flutter --version

# 2. .env: las claves se definen en el workflow de Xcode Cloud
#    (Workflow → Environment → Environment Variables).
missing=""
for key in \
  FIREBASE_IOS_API_KEY \
  FIREBASE_IOS_APP_ID \
  FIREBASE_IOS_BUNDLE_ID \
  FIREBASE_MESSAGING_SENDER_ID \
  FIREBASE_PROJECT_ID \
  FIREBASE_AUTH_DOMAIN \
  FIREBASE_STORAGE_BUCKET \
  FIREBASE_MEASUREMENT_ID; do
  eval "value=\${$key:-}"
  if [ -z "$value" ]; then
    missing="$missing $key"
  fi
done
if [ -n "$missing" ]; then
  echo "ERROR: faltan variables en el workflow de Xcode Cloud:$missing" >&2
  exit 1
fi

cat > "$REPO/.env" <<ENVEOF
FIREBASE_IOS_API_KEY=${FIREBASE_IOS_API_KEY}
FIREBASE_IOS_APP_ID=${FIREBASE_IOS_APP_ID}
FIREBASE_IOS_BUNDLE_ID=${FIREBASE_IOS_BUNDLE_ID}
FIREBASE_MESSAGING_SENDER_ID=${FIREBASE_MESSAGING_SENDER_ID}
FIREBASE_PROJECT_ID=${FIREBASE_PROJECT_ID}
FIREBASE_AUTH_DOMAIN=${FIREBASE_AUTH_DOMAIN}
FIREBASE_STORAGE_BUCKET=${FIREBASE_STORAGE_BUCKET}
FIREBASE_MEASUREMENT_ID=${FIREBASE_MEASUREMENT_ID}
ENVEOF

# 3. Dependencias de Flutter y configuración del proyecto iOS
#    (genera Generated.xcconfig y flutter_export_environment.sh).
flutter precache --ios
flutter pub get

# 4. CocoaPods: Xcode Cloud no siempre lo trae; y hay que instalar los pods.
if ! command -v pod >/dev/null 2>&1; then
  HOMEBREW_NO_AUTO_UPDATE=1 brew install cocoapods
fi
cd "$REPO/ios"
pod install
cd "$REPO"

# 5. Configuración final del proyecto sin compilar (Xcode Cloud hará el Archive).
flutter build ios --config-only --release --no-codesign

echo "Xcode Cloud: Flutter, .env y Pods listos."
exit 0

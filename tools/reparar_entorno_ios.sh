#!/usr/bin/env bash
#
# Diagnostica (y opcionalmente repara) los daños típicos del entorno iOS local.
#
# Uso:
#   tools/reparar_entorno_ios.sh            # solo informa
#   tools/reparar_entorno_ios.sh --apply    # repara lo NO destructivo
#   tools/reparar_entorno_ios.sh --apply --force-cleancache
#                                           # además borra DerivedData
#
# IMPORTANTE: DerivedData es la caché de compilación de los pods
# (Firebase/gRPC). Borrarla obliga a recompilar ~15-20 min, así que solo se
# elimina con el flag explícito --force-cleancache y con Xcode cerrado.
#
# Comprueba:
#   1. Binario del engine de Flutter (se pierde cuando el disco se llena).
#   2. Procesos de build huérfanos y lockfile de flutter tomado.
#   3. DerivedData (corrupto si se borró con Xcode abierto).
#   4. Pods en sincronía con Podfile.lock.
#
set -uo pipefail

APLICAR=false
FORZAR_LIMPIEZA=false
for arg in "$@"; do
  case "$arg" in
    --apply) APLICAR=true ;;
    --force-cleancache) FORZAR_LIMPIEZA=true ;;
  esac
done

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_ROOT="$(cd "$RAIZ" && flutter --version --machine 2>/dev/null | sed -n 's/.*"flutterRoot":"\([^"]*\)".*/\1/p')"
[ -z "${FLUTTER_ROOT:-}" ] && FLUTTER_ROOT="$(dirname "$(dirname "$(command -v flutter)")")"
ENGINE="$FLUTTER_ROOT/bin/cache/artifacts/engine"
DERIVED="$HOME/Library/Developer/Xcode/DerivedData"
LOCKFILE="$FLUTTER_ROOT/bin/cache/lockfile"

problemas=0
ok()      { printf "  ✓ %s\n" "$1"; }
aviso()   { printf "  ! %s\n" "$1"; problemas=$((problemas + 1)); }
fallo()   { printf "  ✗ %s\n" "$1"; problemas=$((problemas + 1)); }

echo "== 1. Engine de Flutter =="
for sdk in "ios/Flutter.xcframework/ios-arm64_x86_64-simulator/Flutter.framework/Flutter" \
           "ios/Flutter.xcframework/ios-arm64/Flutter.framework/Flutter"; do
  if [ -f "$ENGINE/$sdk" ]; then
    ok "$(dirname "$(dirname "$sdk")") ($(du -h "$ENGINE/$sdk" | cut -f1))"
  else
    fallo "falta el binario: $sdk"
  fi
done
if [ "$problemas" -gt 0 ] && $APLICAR; then
  echo "  → re-descargando artefactos iOS"
  rm -rf "$ENGINE/ios" "$ENGINE/ios-profile" "$ENGINE/ios-release"
  rm -f "$ENGINE"/ios*.stamp
  flutter precache --ios >/dev/null 2>&1
fi

echo "== 2. Procesos y lock =="
procesos="$(pgrep -fl 'xcodebuild|flutter_tools' 2>/dev/null | grep -v reparar_entorno || true)"
if [ -n "$procesos" ]; then
  aviso "build en curso (no lances otro en paralelo):"
  echo "$procesos" | sed 's/^/      /' | cut -c1-120
else
  ok "sin builds en curso"
fi

if [ -f "$LOCKFILE" ]; then
  if [ -z "$procesos" ]; then
    aviso "lockfile de flutter presente sin proceso que lo use (bloquea flutter run)"
    if $APLICAR; then rm -f "$LOCKFILE" && echo "      lockfile eliminado"; fi
  else
    ok "lock en uso por un build activo"
  fi
else
  ok "sin lockfile"
fi

echo "== 3. DerivedData =="
if pgrep -x Xcode >/dev/null; then
  aviso "Xcode está ABIERTO: no se puede limpiar DerivedData sin corromper su base de datos"
  echo "      ciérralo (⌘Q) y vuelve a ejecutar con --apply"
elif [ ! -d "$DERIVED" ]; then
  ok "no existe (se recrea en el próximo build)"
else
  tam=$(du -sh "$DERIVED" 2>/dev/null | cut -f1)
  if $FORZAR_LIMPIEZA; then
    aviso "DerivedData ocupa $tam y se va a BORRAR (--force-cleancache)"
    echo "      Se recompilarán los pods: +15-20 min en el próximo build."
    if $APLICAR; then
      rm -rf "$DERIVED"/* && echo "      limpiado"
    fi
  else
    # No es un problema: es la caché que hace rápidos los builds.
    ok "DerivedData ocupa $tam (caché de pods, NO se toca)"
    echo "      Solo bórrala si hay un error de base de datos de build, y con:"
    echo "      $0 --apply --force-cleancache"
  fi
fi

echo "== 4. CocoaPods =="
if [ -f "$RAIZ/ios/Podfile.lock" ] && [ -f "$RAIZ/ios/Pods/Manifest.lock" ]; then
  if cmp -s "$RAIZ/ios/Podfile.lock" "$RAIZ/ios/Pods/Manifest.lock"; then
    ok "Pods en sincronía con Podfile.lock"
  else
    aviso "Pods desincronizados: ejecuta 'cd ios && pod install'"
  fi
else
  aviso "faltan Podfile.lock o Pods/Manifest.lock: ejecuta 'cd ios && pod install'"
fi

echo "== 5. Disco =="
libre_gb=$(df -g /System/Volumes/Data 2>/dev/null | awk 'NR==2{print $4}')
if [ -n "$libre_gb" ]; then
  if [ "$libre_gb" -lt 15 ]; then
    fallo "solo ${libre_gb} GB libres: con menos de 15 GB se corrompen las cachés de Flutter/Xcode"
  else
    ok "${libre_gb} GB libres"
  fi
fi

echo
if [ "$problemas" -eq 0 ]; then
  echo "Entorno correcto."
  exit 0
fi
echo "$problemas problema(s) detectado(s)."
$APLICAR || echo "Ejecuta de nuevo con --apply para reparar lo automático."
exit 1

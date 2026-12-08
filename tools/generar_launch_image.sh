#!/usr/bin/env bash
#
# Regenera la imagen de arranque (launch screen) de iOS a partir del máster de
# marca, en las tres densidades que espera Assets.xcassets.
#
# Uso:
#   tools/generar_launch_image.sh                    # usa docs/branding/app_icon_1024.png
#   tools/generar_launch_image.sh ruta/al/master.png
#
# El tamaño en puntos y el color de fondo viven en
# ios/Runner/Base.lproj/LaunchScreen.storyboard:
#   - ancho/alto: 140 pt (los PNG se generan a 140/280/420 px);
#   - fondo: #FAF8FB, el mismo del máster, para que el cuadrado del logo no
#     tenga costuras visibles.
# Si cambias el máster por uno con otro fondo, actualiza el color del
# storyboard; el script lo recuerda al terminar.
#
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
master="${1:-$raiz/docs/branding/app_icon_1024.png}"
destino="$raiz/ios/Runner/Assets.xcassets/LaunchImage.imageset"

# 140 pt @1x/@2x/@3x
lados=(140 280 420)
nombres=("LaunchImage.png" "LaunchImage@2x.png" "LaunchImage@3x.png")

if [ ! -f "$master" ]; then
  echo "ERROR: no existe el máster $master" >&2
  exit 1
fi
if ! command -v sips >/dev/null 2>&1; then
  echo "ERROR: sips no está disponible (solo macOS)." >&2
  exit 1
fi

# sips no acepta rutas con '..'; se trabaja siempre con rutas absolutas.
master="$(cd "$(dirname "$master")" && pwd)/$(basename "$master")"

for i in "${!lados[@]}"; do
  lado="${lados[$i]}"
  salida="$destino/${nombres[$i]}"
  sips -s format png -z "$lado" "$lado" "$master" --out "$salida" >/dev/null
  echo "OK  $(basename "$salida")  ${lado}x${lado} px"
done

echo
echo "Recuerda: LaunchScreen.storyboard espera imagen de 140 pt y fondo #FAF8FB."

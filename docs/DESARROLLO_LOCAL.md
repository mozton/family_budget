# Trabajo diario con la app (macOS / iOS)

Guía corta para iterar rápido sin repetir los problemas que ya nos costaron
varias horas.

## Regla de oro: un solo compilador

Xcode y el IDE (VS Code/Antigravity) usan **el mismo** `DerivedData`. Si
compilas en los dos a la vez:

- `Xcode build failed due to concurrent builds`,
- `unable to attach DB: error: accessing build database`,
- y la caché puede quedar corrupta.

**Si corres desde el IDE, cierra Xcode (⌘Q). Y al revés.**

Si abres Xcode, hazlo con `ios/Runner.xcworkspace` (no con `.xcodeproj`), o los
pods no quedan enlazados y verás errores de "framework not found".

## Por qué el primer build tarda 15–20 minutos

El coste no es la app: son los pods. `cloud_firestore` arrastra **gRPC-C++**
(miles de archivos C++) y Firebase, que se compilan para `arm64` (y `x86_64` en
el simulador). Eso solo se paga:

- la primera vez,
- y cada vez que se borra `DerivedData`.

Con `DerivedData` intacto, un build incremental tarda segundos y **hot reload**
aplica cambios en ~1–2 s.

## Flujo recomendado para el día a día

1. Cierra Xcode.
2. En el IDE: elige el dispositivo en la barra de estado y pulsa **F5** con
   `nidoa · dispositivo (debug)` (configuración en `.vscode/launch.json`).
3. La primera vez compila (15–20 min) e instala en el teléfono.
4. A partir de ahí, con la sesión **viva**:
   - `r` / botón de hot reload → ~1–2 s.
   - `R` / hot restart → ~3–5 s, sin recompilar pods.
5. No cierres la sesión entre cambios: cerrarla obliga a repetir el arranque.

## Qué NO hacer

- **No** borrar `~/Library/Developer/Xcode/DerivedData` "por si acaso": es la
  caché que hace rápidos los builds. Solo si está corrupto (los errores de
  arriba) y **con autorización explícita**: cuesta 15–20 min de recompilación.
  `tools/reparar_entorno_ios.sh` ya no la toca sin `--force-cleancache`.
- **No** `flutter clean` salvo que un build quede imposible: se lleva por
  delante toda la compilación de pods.
- **No** lanzar el IDE y Xcode a la vez.

## Si algo se rompe

```bash
./tools/reparar_entorno_ios.sh                       # diagnostica (no borra nada)
./tools/reparar_entorno_ios.sh --apply               # repara lo no destructivo
./tools/reparar_entorno_ios.sh --apply --force-cleancache  # borra DerivedData (último recurso)
```

Comprueba: binario del engine de Flutter, procesos huérfanos, lockfile de
Flutter tomado, `DerivedData`, sincronía de Pods y espacio libre en disco
(menos de 15 GB libres corrompe cachés de Flutter/Xcode).

## QA en dos teléfonos

Para la sincronización hacen falta dos dispositivos reales:

```bash
flutter devices
flutter run --release -d <UDID-A>     # o instalar en ambos
flutter install -d <UDID-B>
```

La primera vez en cada iPhone: Ajustes → General → **VPN y gestión de
dispositivos** → confiar en el certificado. El protocolo de pruebas está en
[QA_DOS_DISPOSITIVOS.md](QA_DOS_DISPOSITIVOS.md).

## Atajo para UI (sin teléfono)

Para cambios de pantallas, el simulador evita depender del cable y del
dispositivo:

```bash
flutter run -d "iPhone 14 Pro"     # nombre o UDID del simulador
```

Sigue pagando la compilación de pods una vez, pero luego el ciclo es igual de
rápido y no hay que reinstalar en el teléfono.

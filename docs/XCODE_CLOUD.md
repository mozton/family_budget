# Subir la app con Xcode Cloud

Complementa a `docs/APP_STORE.md` (metadatos, cuenta demo, política). Actualizado:
**2026-12-15**.

## Por qué fallaba

`Compilación 7` falló con:

```
could not find included file 'Generated.xcconfig' in search paths   (Release.xcconfig:3)
Unable to load contents of file list: '…/Pods-Runner-frameworks-Release-output-files.xcfilelist'
Unable to load contents of file list: '…/Pods-Runner-frameworks-Release-input-files.xcfilelist'
```

Xcode Cloud clona el repositorio **no** trae nada de lo que Flutter y CocoaPods
generan: `ios/Flutter/Generated.xcconfig`, `ios/Pods/…` y el `.env` están en
`.gitignore`. El proyecto los necesita antes del Archive. Por eso existen los
`ci_scripts`: Xcode Cloud los ejecuta solo después de clonar.

Además el workflow intentaba **Archive – macOS**, que falla por lo mismo y no es
necesario para la App Store.

## Qué se añadió

`ios/ci_scripts/ci_post_clone.sh` (ejecutable):

1. instala **Flutter 3.38.3** (la misma versión que Codemagic) en `~/flutter`;
2. crea el **`.env`** desde las ocho variables `FIREBASE_*` del workflow; si
   falta alguna, el build falla con el nombre de la que falta;
3. `flutter precache --ios`, `flutter pub get` (genera `Generated.xcconfig`);
4. instala **CocoaPods** si no está y ejecuta `pod install`;
5. `flutter build ios --config-only --release --no-codesign` para dejar el
   proyecto configurado; el Archive lo hace Xcode Cloud.

## Pasos (una vez)

1. **Commit y push** de `ios/ci_scripts/ci_post_clone.sh` y del código. Xcode
   Cloud compila lo que hay en `main`; sin push no ve nada de esto.
   ```bash
   git add ios/ci_scripts/ci_post_clone.sh
   git commit -m "ci(ios): script de post-clonado para Xcode Cloud"
   git push origin main
   ```
   (Comprueba que el archivo queda ejecutable en git: `git ls-files -s
   ios/ci_scripts/ci_post_clone.sh` debe empezar por `100755`.)
2. **Variables de entorno del workflow**: App Store Connect → *Xcode Cloud* →
   *Workflows* → el workflow de `main` → *Environment* → **Environment
   Variables**. Añade las ocho (marca *Secret* las que quieras):
   `FIREBASE_IOS_API_KEY`, `FIREBASE_IOS_APP_ID`, `FIREBASE_IOS_BUNDLE_ID`,
   `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`,
   `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`,
   `FIREBASE_MEASUREMENT_ID`.
   Los valores están en el `.env` local (y en el grupo `firebase` de Codemagic).
3. **Quita la acción Archive – macOS** del workflow. El proyecto macOS no tiene
   ci_scripts y no hace falta para publicar en iOS. Deja *Archive – iOS*.
4. **Número de build**: activa el incremento automático en el workflow, o sube
   el build del `pubspec` (por ejemplo `1.0.0+17`). Apple rechaza subir dos
   veces el mismo `1.0.0 (N)`.
5. **Distribución**: el workflow puede dejar el build en App Store Connect /
   TestFlight interno. Para TestFlight interno recuerda que los probadores son
   usuarios del equipo (ver `HANDOFF.md` §4.A).
6. Lanza el build: *Start Build* o *Recompile* sobre `main`.

## Qué mirar si vuelve a fallar

| Síntoma | Causa probable |
|---|---|
| `faltan variables en el workflow de Xcode Cloud: …` | falta esa variable en el paso 2 |
| sigue `Generated.xcconfig` | el script no se ejecutó: no está en `main`, o git no conserva el bit ejecutable |
| un error de `pod install` | CocoaPods no se instaló (revisa el log del script) o no hay red |
| error de firma al archivar | la firma la gestiona Xcode Cloud con el equipo `8DNU3G246F`; revisa que el workflow use ese equipo y el perfil "Xcode Managed" |

## Notas

- El script fija **Flutter 3.38.3**: si se actualiza la versión en el pubspec/CI,
  cámbiala ahí también.
- No se versiona `Generated.xcconfig` ni `Pods`: se generan en cada build.
- Se puede eliminar la acción *Archive – macOS* sin afectar a la app de iPhone.

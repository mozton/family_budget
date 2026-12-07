# HANDOFF — family_budget · **nidoa**

Documento de traspaso. Actualizado: **2026-12-07** (sesión de CI, TestFlight, iOS y corrección de bugs).

Workspace: `/Users/zamirflorentinoortega/Desktop/flutter/family_budget`
Rama: `main` · último commit: `7b99f02` · tag `v1.0.0` → `d78d961` (3 commits atrás)

---

## 1. En qué punto está el proyecto

App Flutter de presupuesto familiar. Fases 1–5A completas (auth, vault compartido,
datos por bóveda, sync con Firestore, tiempo real, privatidad de transacciones,
presupuesto real, soft delete con tombstones, outbox con reintentos,
reconciliación y conflictos por `updatedAt`).

En esta sesión se añadió: **branding (icono + nombre "nidoa"), CI en Codemagic
(TestFlight interno y App Store), corrección de 3 bugs reales de UI/sync,
limpieza de dependencias y herramientas de diagnóstico del entorno iOS.**

Estado del código: **estable y verificado**.

---

## 2. Estado verificado (última pasada real, no de memoria)

| Comprobación | Resultado |
|---|---|
| `dart analyze` | **0 errores, 0 warnings** (11 avisos informativos preexistentes) |
| `flutter test` | **84/84** en verde (24 archivos de prueba) |
| Build iOS **device release** | OK · `Runner.app` **51.5 MB** (antes 745 MB) |
| Build iOS **device debug** | 16m13s en frío · **~50 s en caliente** |
| App instalada en iPhone 14 Pro | `nidoa 1.0.0 (1)` — bundle `familyBudget.com` |
| CocoaPods | 26 pods (antes 78) · 91 MB |
| CI | 3 workflows en `codemagic.yaml` |
| TestFlight | build 14 **procesado** y asignado a grupos `Family` y `Testers` |
| Invitaciones TestFlight | ❌ **no llegan al dispositivo** (pendiente A.1) |

---

## 3. Lo que quedó LISTO y cómo usarlo

### 3.1 CI/CD — `codemagic.yaml`

| Workflow | Nombre visible | Disparo | Qué hace |
|---|---|---|---|
| `validate` | Flutter · analyze + tests | push / PR | analyze (gate por contenido) + 84 tests |
| `ios-testflight` | iOS · TestFlight | tag `v*` o manual | IPA **solo interno** + grupo `Family` |
| `ios-appstore` | iOS · App Store | tag `appstore-*` o manual | IPA + `submit_to_app_store` (release MANUAL) |

Guardas que ya incluye (cada una evita un fallo real que nos costó un build):

- comprueba las variables de entorno y que `FIREBASE_IOS_BUNDLE_ID == BUNDLE_ID`;
- verifica que **existe la ficha** en App Store Connect con ese bundle id;
- valida el formato de `CERTIFICATE_PRIVATE_KEY` antes de firmar;
- firma por CLI (`app-store-connect fetch-signing-files --create`);
- `use-profiles` **genera** el `ExportOptions.plist` (no depende de `APPLE_TEAM_ID`);
- verifica que el proyecto quedó en firma **Manual con perfil**;
- compila mostrando el error real y, si no hay `.ipa`, falla ahí (no en Publishing);
- reintenta con `--no-tree-shake-icons` si apareciera un `IconData` no constante.

### 3.2 Firma

- Integración de Codemagic: **`familyBudget`** (Teams → Integrations → Developer Portal).
- Variables: grupo **`firebase`** (8 claves `FIREBASE_*`) y **`apple_signing`**
  (`CERTIFICATE_PRIVATE_KEY`; `APPLE_TEAM_ID` es opcional).
- `tools/validar_clave_firma.sh` valida la clave RSA localmente **antes** de gastar
  un build (detecta OpenSSH, EC/`.p8`, truncada y sin saltos de línea).

### 3.3 Branding

- Icono `nidoa` en **19 medidas de iOS** (PNG real, sin alfa) y **5 mipmaps de Android**.
- Nombre visible `nidoa` en iOS (`CFBundleDisplayName`/`CFBundleName`), Android,
  macOS, web, Windows y `MaterialApp.title`.
- **No se tocó** el bundle id `familyBudget.com` ni el package Android: siguen atados
  a la ficha de App Store Connect y a `google-services.json`.
- Master del icono: `docs/branding/app_icon_1024.png`.

### 3.4 Herramientas y documentación

| Archivo | Para qué |
|---|---|
| `tools/reparar_entorno_ios.sh` | Diagnostica el entorno iOS (engine, lock, DerivedData, pods, disco). **No borra caché** sin `--force-cleancache`. |
| `tools/validar_clave_firma.sh` | Valida `CERTIFICATE_PRIVATE_KEY` (mismo script que usa el CI). |
| `docs/DESARROLLO_LOCAL.md` | Flujo diario: un solo compilador, caché, hot reload, QA. |
| `docs/QA_DOS_DISPOSITIVOS.md` | Protocolo de 12 pasos para probar la sincronización. |
| `.vscode/launch.json` / `settings.json` | F5 debug/release/perfil + ruta del SDK. |

### 3.5 Correcciones de esta sesión

1. **Doble `pop`** al editar/eliminar categoría o cuenta: cerraba la pantalla de
   origen y navegaba con un `context` desactivado → **pantalla negra bloqueada**
   en release. Corregido + prueba que lo detecta (cuenta pops con `NavigatorObserver`).
2. **`ErrorWidget.builder`**: en release, un fallo de pantalla muestra un mensaje
   legible en vez de negro absoluto.
3. **Filas antiguas sin `remoteId`**: no se publicaban nunca y quedaban
   `pendingUpdate` para siempre (`keptLocal` repetido en el log). Ahora se les
   asigna y guarda un UUID y se marcan `pendingCreate`.
4. **Confirmación antes de borrar** categorías y cuentas (`core/utils/confirm_delete_dialog.dart`).
5. **`google_ml_kit` eliminado** (no se usaba): 78→26 pods, 745→51.5 MB, builds
   mucho más cortos.
6. **Deployment target unificado a 15.6** (app y pods); Xcode 26+ no admite menos.
7. **Iconos `const`** vía `core/utils/app_icons.dart` (necesario para el tree-shaking
   del release).

---

## 4. PENDIENTES

### A. Bloqueantes para TestFlight (no son de código)

1. **Las invitaciones nunca llegan al iPhone.** El build 14 está en los grupos
   `Family` y `Testers`, con estado *Invitado*. Probado sin éxito: reenviar 2 veces.
   Siguientes pasos, en orden:
   - App Store Connect → TestFlight → **Información para las pruebas**: rellenar
     *Feedback Email* (Apple bloquea el envío de invitaciones sin ello).
   - Quitar el probador del grupo y volver a añadirlo (fuerza invitación nueva).
   - Revisar spam/Promociones en Gmail (`from:apple.com`).
   - Si sigue: cambiar el email del probador a otra cuenta que se controle.
   - Vía que no depende del correo: **pruebas externas con enlace** (rellenar
     *Beta App Information* + *Beta App Review Information*, crear grupo externo).
   - La cuenta del iPhone (`zamirfx3@gmail.com`) **sí** coincide con la invitada.
2. **El disparo por tag no arranca builds.** Lanzar a mano (*Start new build* →
   *Tag* → `v1.0.0` → `iOS · TestFlight`) o arreglar el webhook
   (*Repository settings → Update webhook*) y probar con un tag nuevo (`v1.0.1`).
3. Recordatorio: el post-proceso de Codemagic **no rompe el build** si el grupo o
   la revisión fallan. Hay que confirmar en ASC que el build llegó al grupo.

### B. Bloqueantes para App Store (el workflow `ios-appstore` está listo)

| # | Bloqueo | Dónde se arregla |
|---|---|---|
| 1 | **Launch image** de plantilla (el log del archive lo avisa) | assets iOS |
| 2 | **Borrado de cuenta dentro de la app** (guía 5.1.1(v)) | **código** |
| 3 | **URL de política de privacidad** | App Store Connect |
| 4 | **Cuenta demo** para el revisor (la app exige login) | App Review Information |
| 5 | Metadatos: capturas, descripción, keywords, soporte, categoría, edad | App Store Connect |

Además: no aceptar el diálogo de Xcode **"Update to recommended settings"** —
quita `ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES`, necesaria con pods Swift (Firebase).

### C. Código / producto

1. **Verificar en el teléfono** (pendiente, no ejecutado):
   - editar categoría desde *mantener pulsado* (se arregló la pantalla negra);
   - borrar categoría → aparece confirmación → desaparece **también en el segundo móvil** (tombstone);
   - editar/eliminar **cuenta** desde el mismo diálogo.
2. **`keptLocal` repetido en el log**: mitigado con el `remoteId` de filas antiguas.
   Si vuelve a repetirse sin parar, revisar el sello en `markSynced`.
3. **Fase 5B**: privacidad de cuentas y categorías, reportes/exportación CSV-PDF,
   overview real, Google Sign-In.
4. **Fase 6**: recalcular saldos y acumulados desde las transacciones (la
   denormalización actual es la última deuda seria del modelo, ver §6).
5. **OCR de recibos**: si se retoma, hay que re-añadir el paquete (`google_ml_kit`
   se quitó por no usarse; costaba 744 MB y ~15 min por build).

### D. Configuración / infraestructura

1. **Mover el tag** `v1.0.0` (está en `d78d961`, 3 commits atrás) antes del próximo
   release: `git tag -f v1.0.0 && git push -f origin v1.0.0`.
2. **Disco**: 17 GB libres (92 % usado). Por debajo de ~15 GB se corrompen las
   cachés de Flutter/Xcode (nos pasó **dos veces**: engine sin binario y frameworks
   de pods sin binario). Mantener margen; idealmente mover el proyecto fuera de
   `~/Desktop` (está sincronizado con iCloud y ralentiza `pod install`).
3. **Reglas de Firestore**: confirmar `firebase deploy --only firestore:rules`
   contra el proyecto real (hasta ahora solo se validaron en el emulador).
4. `APPLE_TEAM_ID = 8DNU3G246F` (opcional; hoy se toma del perfil).

---

## 5. Decisiones tomadas (y el porqué)

| Decisión | Motivo |
|---|---|
| Firma **por CLI** en vez de Code Signing Identities | No hay que subir `.p12`/`.mobileprovision`; evita el error `No matching profiles found` |
| TestFlight **solo interno** por defecto | `submit_to_testflight` envía a **Beta App Review** (externa) y exige metadatos de revisión |
| `use-profiles --export-options-plist` | Genera el plist con el mapeo bundle-id→perfil; no depende de `APPLE_TEAM_ID` |
| Iconos en catálogo `const` | El release necesita `IconData` constante para el tree-shaking |
| Fuera `google_ml_kit` | Sin uso en `lib/`; 25 pods y 744 MB de coste por build |
| Deployment target 15.6 | Xcode 26+ no admite < 15.0 y Firebase 12.x exige 15+ |
| No borrar cachés (política) | `DerivedData` borrada = +15-20 min por build; el script exige `--force-cleancache` |
| `ErrorWidget.builder` con mensaje | Los fallos en release se veían como pantalla negra sin pistas |

---

## 6. Deuda técnica conocida (heredada, no nueva)

- **Saldos denormalizados**: el saldo de cuenta y el acumulado de categoría se
  ajustan por deltas y se publican tal cual. Borrar en un dispositivo un
  movimiento que solo estaba cacheado revierte un delta que nunca se aplicó ahí;
  se corrige con el siguiente snapshot de cuentas. Arreglo real: recalcular desde
  las transacciones (Fase 6).
- **LWW con relojes de cliente**: un reloj muy adelantado puede bloquear
  actualizaciones remotas hasta que pase el tiempo.
- **Tombstones remotos**: no se purgan (solo los locales, a los 30 días).
- **Privacidad**: transacciones sí; cuentas y categorías no (tienen `isPrivate`
  sin aplicar).
- **Snapshot remoto sin paginación** (con miles de movimientos habrá que paginar).

---

## 7. Datos que necesita la próxima sesión

Sin secretos en el repositorio (`.env` está en `.gitignore`; el `.p8` y la clave
privada viven solo en Codemagic).

| Dato | Valor |
|---|---|
| Bundle id | `familyBudget.com` |
| Apple ID de la app (ASC) | `6843364741` |
| Team ID | `8DNU3G246F` |
| Integración Codemagic | `familyBudget` |
| Grupos de variables | `firebase`, `apple_signing` (`CERTIFICATE_PRIVATE_KEY`) |
| Grupo TestFlight | `Family` (+ `Testers`) |
| iPhone de pruebas | UDID `00008120-00116C9114B8C01E` (iPhone 14 Pro, iOS 27.2.1) |
| Nombre en ASC | **BudgetFamily** (distinto de `nidoa`; se cambia en App Info) |

---

## 8. Comandos

```bash
# Diagnóstico del entorno (no borra caché)
./tools/reparar_entorno_ios.sh
# Reparar lo no destructivo (con Xcode cerrado)
./tools/reparar_entorno_ios.sh --apply
# Borrar caché de compilación (último recurso: +15-20 min)
./tools/reparar_entorno_ios.sh --apply --force-cleancache

# Validar la clave de firma antes de un build
./tools/validar_clave_firma.sh ~/Desktop/ios_distribution_private_key

# Verificación del código
dart analyze
flutter test

# Instalar en el teléfono (sin depurador)
flutter install -d 00008120-00116C9114B8C01E

# Sesión con hot reload (Xcode CERRADO)
flutter run -d 00008120-00116C9114B8C01E
```

SDK de Flutter: `/Users/zamirflorentinoortega/Development/flutter` (3.38.3, fijado también en CI).
Codemagic no tiene `--delete-conflicting-outputs` en `build_runner` (se ignora).

---

## 9. Prompt sugerido para la próxima sesión

```text
Continuamos family_budget (marca "nidoa") en
/Users/zamirflorentinoortega/Desktop/flutter/family_budget.

Lee HANDOFF.md completo y revisa el estado real: git status, dart analyze,
flutter test. El árbol puede tener cambios sin commitear.

Contexto: fases 1-5A completas y verificadas (84 pruebas). CI en Codemagic con
3 workflows (validate / ios-testflight interno / ios-appstore). El IPA ya subió
y Apple lo procesó, pero las invitaciones de TestFlight no llegan al iPhone.

Prioridad: [elige una]
  a) desbloquear TestFlight (Información para las pruebas + re-invitación, o
     enlace de pruebas externas);
  b) preparar el envío a App Store (borrado de cuenta in-app, launch image,
     política de privacidad y cuenta demo);
  c) Fase 5B (privacidad de cuentas/categorías, reportes, overview real).

Reglas del entorno: un solo compilador (Xcode o IDE, nunca ambos); no borrar
DerivedData ni hacer flutter clean salvo que sea imprescindible y avisando del
coste (+15-20 min); el disco debe quedar por encima de 15 GB libres.
```

# HANDOFF — family_budget · **nidoa**

Documento de traspaso. Actualizado: **2026-12-15** (metas de ahorro, monedas DOP/USD y Xcode Cloud).

Workspace: `/Users/zamirflorentinoortega/Desktop/flutter/family_budget`
Rama: `main` · último commit: `55e8f62` **+ cambios de esta sesión sin commitear** · tag `v1.0.0` → `d78d961` (3 commits atrás)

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
| `flutter test` | **156/156** en verde (35 archivos de prueba) |
| Build iOS **device release** | OK · `Runner.app` **51.5 MB** (antes 745 MB) |
| Build iOS **device debug** | 16m13s en frío · **~50 s en caliente** |
| App instalada en iPhone 14 Pro | `nidoa 1.0.0 (1)` — bundle `familyBudget.com` |
| CocoaPods | 26 pods (antes 78) · 91 MB |
| CI | 3 workflows en `codemagic.yaml` |
| TestFlight | build 14 y `b2cb524e…` **procesados** (el 2.º en la app de App Store) |
| Invitaciones TestFlight | ❌ **no llegan**: `Family` es grupo interno, la API no asigna builds y el probador no era usuario del equipo (ver A.1) |
| Storyboard + assets iOS | `ibtool` y `actool` compilan sin errores (launch image 140/280/420 px, opaca) |

---

## 3. Lo que quedó LISTO y cómo usarlo

### 3.1 CI/CD — `codemagic.yaml`

| Workflow | Nombre visible | Disparo | Qué hace |
|---|---|---|---|
| `validate` | Flutter · analyze + tests | push / PR | analyze (gate por contenido) + 84 tests |
| `ios-testflight` | iOS · TestFlight | tag `v*` o manual | IPA + subida para TestFlight interno (sin envío a revisión) |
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
| `tools/generar_launch_image.sh` | Regenera la imagen de arranque iOS (140/280/420 px) desde el máster de marca. |
| `docs/APP_STORE.md` | Guía del envío a App Store: cuenta demo, notas de revisión, metadatos y checklist. |
| `docs/legal/politica-de-privacidad.html` | Texto publicable de la política (GitHub Pages → URL de ASC). |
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

### 3.6 Preparación del envío a App Store (sesión actual)

1. **Borrado de cuenta in-app** (guía 5.1.1(v)) — `Perfil → Eliminar mi cuenta`:
   - pide la contraseña (reautenticación; Firebase la exige para borrar cuentas);
   - `decideVaultExit` (política pura, probada) decide por bóveda: único miembro →
     se borra la bóveda con sus datos; dueño con más gente → traspasa la propiedad
     al miembro más antiguo; miembro → solo sale;
   - borra sus movimientos **privados** (quedarían huérfanos) y conserva los
     compartidos; borra sus invitaciones y su documento `users/{uid}`;
   - limpia la caché local (`clearLocalCache` + `forgetActiveVault`) y por último
     la cuenta de Firebase, que devuelve al usuario al login;
   - es idempotente: si falla a medias, reintentar continúa; la cuenta no se borra
     hasta el último paso.
   Archivos: `features/profile/{domain,data,presentation}`,
   `features/vault/domain/services/vault_exit_policy.dart`,
   `test/account_deletion_test.dart` (13 casos).
2. **Reglas de Firestore** (`firestore.rules`) — dos huecos que el borrado destapó:
   un miembro **no podía** sacarse a sí mismo de `memberIds` (solo se podía añadir)
   y `vaultInvites` tenía `list: false`, así que no se podían encontrar los códigos
   propios. Se permite la salida **solo de uno mismo** y el listado **solo de las
   invitaciones propias**. ⚠️ **Hay que desplegarlas**: `firebase deploy --only firestore:rules`.
3. **Launch image** real (`LaunchImage.imageset` 140/280/420 px desde el máster de
   marca, `contentMode=scaleAspectFit`, fondo `#FAF8FB` = el del icono, sin
   costuras). Regenerable con `tools/generar_launch_image.sh`.
4. **Política de privacidad**: `docs/legal/politica-de-privacidad.html` (publicable)
   y pantalla in-app `PrivacyPolicyScreen` con el mismo texto, accesible desde
   `Perfil`. Contacto y URL centralizados en `lib/core/utils/nidoa_legal.dart`.
5. **Guía completa del envío**: `docs/APP_STORE.md` (bloqueantes, cuenta demo,
   notas de revisión en inglés, metadatos y App Privacy).

---

### 3.7 Monedas (DOP / USD) — hecho hasta la fase 2

Detalle completo en **`docs/MONEDAS.md`**. Resumen:

- `accounts.currency` (esquema **v6**): la moneda es de la cuenta; el saldo vive
  en su moneda. Selector DOP/USD al crear y editar cuenta.
- Tasa USD→DOP desde `open.er-api.com` con caché diaria, fallback a la última
  conocida y tasa manual (API del repositorio lista; **falta su pantalla**).
- Inicio (balance total, ingresos/gastos del mes y resumen presupuestado) y
  Presupuesto convierten a DOP según la moneda de **la cuenta** de cada
  movimiento. Sin tasa disponible, los importes USD no se suman a los totales
  en DOP (se muestra «tasa no disponible»).
- **v7 (fase 3)**: cada movimiento guarda moneda y tasa congeladas
  (`currency`, `fx_rate`, `fx_date`); Inicio y Presupuesto convierten con la
  tasa del movimiento; Movimientos muestra la moneda de cada fila. Las
  transferencias entre monedas distintas se rechazan con aviso.
- **v8 (fase 4)**: `transactions.to_amount` para transferencias entre monedas
  (monto de destino + tasa implícita DOP/USD). En «Transferir» aparece «Monto a
  recibir» editable cuando las cuentas son de monedas distintas.
- **Perfil → Tasa del dólar**: pantalla para ver la tasa vigente, actualizarla,
  fijar una manual y volver a la de la API.
- **Gráfico de Inicio configurable (2026-12-15)**: el título de la tarjeta
  («Últimos 7 días») es un botón que abre una hoja con **Periodo** (Últimos 7
  días / Este mes / Últimos 3 meses) y **Tipo de gráfico** (Barras / Línea);
  se guarda en `AppSettings` (`dashboard_range`, `dashboard_chart`). La vista
  del mes usa buckets diarios (etiquetas cada 5 días) y la de 3 meses buckets
  mensuales. Barras con ancho adaptativo y gráfico de líneas con
  `CustomPainter`. Las sumas del gráfico convierten USD a DOP con la tasa
  congelada del movimiento; las etiquetas de día de la semana cambian con el
  idioma. Prueba en `test/home_screen_test.dart`.
- **Filtros en Movimientos (2026-12-15)**: chips de **Categoría** y **Fecha**
  bajo el resumen. Categoría: hoja con todas las categorías (sinónimos por
  id/remoteId); Fecha: Todas / Hoy / Últimos 7 días / Este mes / Mes pasado /
  Rango personalizado (`showDateRangePicker`). Los chips muestran el filtro
  activo con × y aparece «Limpiar filtros»; el resumen de Ingresos/Gastos se
  calcula sobre lo filtrado y hay estado vacío «Sin movimientos con estos
  filtros». Las transferencias no tienen categoría: con filtro de categoría no
  aparecen. Prueba de widget en `test/movements_filter_test.dart`.
- **Regla de Firestore de `vaults` (2026-12-15)**: `allow list` tenía un
  `resource.data.memberIds is list` que Firestore **no puede comprobar** en la
  consulta `memberIds array-contains uid`: la rechazaba con permission-denied
  y la app mostraba «crea tu bóveda» (antes) / pantalla de error (ahora). Se
  quitó ese `is list`; la regla queda `signedIn() && uid in memberIds` y
  **desplegada**. Si se toca esa regla, probar la consulta real: con el
  emulador (`firebase emulators:exec --only firestore ...`) o iniciando sesión
  en un teléfono con datos limpios (la caché ocultaba el fallo).
- **Bóveda al iniciar sesión (2026-12-15)**: la lista de bóvedas ahora sabe si
  viene de la caché (`VaultsSnapshot.fromCache`). Un vacío **de caché** (app
  recién instalada / tras borrar datos) ya no muestra el onboarding: se sigue
  cargando hasta la respuesta del servidor; un vacío del servidor sí es
  onboarding. Un error de lectura muestra pantalla de error con «Reintentar»
  (recrea el `VaultBloc`), y la pantalla de carga ofrece reintentar tras 6 s.
- **Idioma (ES/EN) y moneda principal (2026-12-15)**: `AppSettings`
  (SharedPreferences) + `MaterialApp` con `flutter_localizations` (locale,
  supportedLocales y delegados de Material). Perfil → **Configuraciones de
  cuenta**: Idioma (Español/English) y Moneda principal (DOP/USD).
  Traducción: diccionario español→inglés en `lib/core/l10n/l10n.dart`
  (`L10n.t('texto')`) y un `Text` propio (`lib/core/l10n/app_text.dart`,
  importado con `hide Text` en las pantallas) que traduce en `build`; los
  rótulos/hints pasan por `L10n.t`. **Pendiente de i18n: textos con
  interpolación (p. ej. «2 metas activas») y el contenido largo de la política
  de privacidad siguen en español.**
  Moneda principal: preselecciona la moneda de Gasto/Ingreso/Transferir y los
  totales de Inicio (saldo, mes, semana, presupuesto/desglose) se muestran en
  ella (conversión a la tasa del día). **Pendiente: BudgetPage y la tarjeta de
  total de Metas siguen en DOP.**
- **Entrada por voz (2026-12-15)**: `speech_to_text` + parser local en español
  (`docs/VOZ.md`). Botón «Dictar» en Gasto/Ingreso/Transferir; prellena el
  formulario, hoja de confirmación (Guardar/Editar/Cancelar), transferencias
  siempre confirman, SnackBar DESHACER al guardar, anti-duplicado 10 s y ajuste
  «Guardar por voz sin confirmar» en Perfil. Permisos iOS/Android añadidos.
- **Cuenta con dos saldos (esquema v10)**: `accounts.usd_balance`; cada cuenta
  tiene saldo en DOP y en USD. Gastos/ingresos eligen moneda; las transferencias
  eligen moneda de origen y destino (cambio de moneda permitido en la misma
  cuenta). Metas en USD mueven el saldo USD de cualquier cuenta.
- **Privacidad de cuentas y categorías (Fase 5B)**: `isPrivate` funciona
  igual que en los movimientos, con reglas desplegadas el 2026-12-15.
- **v9 (fase 5)**: `goals.currency`; una cuenta de ahorro por moneda
  («Ahorros» / «Ahorros USD»); aportes y retiros exigen cuentas de la moneda de
  la meta. El chip de resumen de Movimientos muestra el equivalente en DOP, y
  la edición de una transferencia entre monedas permite cambiar el monto de
  destino.
- Pendiente: reportes en dos monedas, total de metas en Inicio separado por
  moneda.
- De paso se corrigió que editar una cuenta perdía `isSavings` (editar
  «Ahorros» la dejaba de ser).

## 4. PENDIENTES

### E. Pendiente inmediato (2026-12-15)

0. **Idioma EN/ES y moneda principal** (plan aprobado en la sesión, aún sin
   implementar): `flutter_localizations` + ARB es/en con selector en Perfil →
   Configuraciones de cuenta; moneda principal como preferencia de
   visualización y de selección por defecto (no cambia la base contable DOP).
   Ver la propuesta en el resumen de la sesión.

1. **`git` tiene trabajo sin commitear** (metas de ahorro, monedas DOP/USD fases
   1-5, `ios/ci_scripts/ci_post_clone.sh`, docs). Revisar `git status` y hacer
   commit. El usuario pidió **no commitear hasta terminar** la sesión.
2. **Xcode Cloud**: seguir `docs/XCODE_CLOUD.md`. El fallo de `Compilación 7`
   (`Generated.xcconfig` y `Pods-Runner-frameworks-*.xcfilelist` no encontrados)
   se arregla con `ios/ci_scripts/ci_post_clone.sh` **una vez subido a `main`**.
   Falta además: añadir las 8 variables `FIREBASE_*` al workflow, quitar
   *Archive – macOS* y activar el número de build automático (Apple rechaza
   repetir `1.0.0 (N)`).
3. **Monedas — siguiente** (ver `docs/MONEDAS.md`): reportes en dos monedas; un
   movimiento en USD sin tasa (`fxRate` 1, anterior a v7) se cuenta 1:1 en el
   chip de resumen de Movimientos. En los formularios, el selector de cuentas
   muestra el saldo nativo de la moneda activa (DOP o USD, sin convertir); las
   categorías siguen en DOP porque su presupuesto es en pesos, y un gasto en
   USD suma su equivalente en DOP al acumulado de la categoría.
4. **App Store** (ver `docs/APP_STORE.md`): publicar la política (GitHub Pages),
   cuenta demo, capturas, DSA (estado de comerciante), metadatos, y comprobar
   si el build llegó a revisión. TestFlight interno: los probadores son usuarios
   del equipo; las reglas de Firestore de `goals` ya están desplegadas.
5. **Fase 5B** — privacidad de cuentas y categorías ✅ hecha el 2026-12-15:
   reglas de Firestore por documento (privada = solo quien la creó), consultas
   compartidas + propias en descarga y tiempo real, filtro local por dueño y
   toggle "privada" en los formularios de cuenta y categoría. **Reglas
   desplegadas.** Los móviles con builds anteriores a este cambio dejarán de
   sincronizar cuentas si alguien crea una privada: actualiza ambos.
   Pendiente de 5B: reportes / exportación CSV-PDF, overview real y Google
   Sign-In.
6. **Fase 6**: recalcular saldos y acumulados desde las transacciones.
7. **Higiene**: mover el tag `v1.0.0` (está varios commits atrás) o crear
   `v1.0.1` antes del próximo release; probar en el teléfono los arreglos de
   UI ya hechos (editar/borrar categoría desde el menú, tombstone en el segundo
   móvil).

### A. TestFlight

1. ~~**Las invitaciones nunca llegan al iPhone.**~~ **CAUSA ENCONTRADA** (log del
   build de App Store): el publishing de Codemagic fallaba con
   `Builds cannot be assigned to this internal group. Cannot add internal group
   to a build.` → `Family` es un grupo **interno**.
   - La API de App Store Connect **no permite** asignar builds a grupos internos:
     los probadores internos ven automáticamente todos los builds procesados. Por
     eso el reenviar invitaciones y el `beta_groups` del CI nunca podían funcionar.
   - Un probador interno **es un usuario del equipo**, no un correo invitado a un
     build: App Store Connect → *Users and Access* → invitar el Apple ID → aceptar
     el correo de Apple → activar doble factor → instalar TestFlight e iniciar
     sesión con **ese mismo Apple ID**. La app aparece en la lista, sin enlace.
   - Si el Apple ID no es usuario del equipo, no llega nada nunca: es el síntoma
     que teníamos. Para probadores que **no** son del equipo hace falta un grupo
     **externo** (Beta App Review + enlace público).
   - `codemagic.yaml` corregido: quitado `beta_groups` de `ios-testflight` y de
     `ios-appstore` (además, al fallar el publishing se perdía el
     `submit_to_app_store` de esa pasada).
2. **Comprobar en ASC si el build `b2cb524e…` llegó a revisión de App Store.**
   Como el publishing falló en el paso del grupo, lo más probable es que el
   `submit_to_app_store` no se ejecutara. Si falta: ASC → la versión → *Build* →
   elegir el build → *Submit for review*. El build **sí** está procesado y
   disponible en TestFlight.
3. **El disparo por tag no arranca builds.** Lanzar a mano (*Start new build* →
   *Tag* → `v1.0.0` → `iOS · TestFlight`) o arreglar el webhook
   (*Repository settings → Update webhook*) y probar con un tag nuevo (`v1.0.1`).

### B. Bloqueantes para App Store (el workflow `ios-appstore` está listo)

| # | Bloqueo | Estado | Dónde |
|---|---|---|---|
| 1 | **Launch image** de plantilla (el log del archive lo avisa) | ✅ hecho | `LaunchImage.imageset` + `LaunchScreen.storyboard` |
| 2 | **Borrado de cuenta dentro de la app** (guía 5.1.1(v)) | ✅ hecho en código | `features/profile/**` + `firestore.rules` |
| 3 | **URL de política de privacidad** | texto listo · falta publicar | `docs/legal/…html` → GitHub Pages → ASC |
| 4 | **Cuenta demo** para el revisor (la app exige login) | procedimiento listo · falta crearla | `docs/APP_STORE.md` §4 |
| 5 | Metadatos: capturas, descripción, keywords, soporte, categoría, edad, App Privacy | pendiente | App Store Connect |
| 6 | **Desplegar las reglas nuevas** | pendiente | `firebase deploy --only firestore:rules` |

Lo que queda de la lista **no se puede hacer desde el repo**: son la consola de
App Store Connect, el hosting de la política y el despliegue de reglas.
El detalle operativo, con los textos de revisión en inglés, está en
`docs/APP_STORE.md`.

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
   **Obligatorio antes del próximo build**: el borrado de cuenta depende de las
   reglas nuevas (salida de un miembro y listado de invitaciones propias).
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
| TestFlight | Grupo interno `Family`; los probadores son **usuarios del equipo** (Users and Access), no invitados por build |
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

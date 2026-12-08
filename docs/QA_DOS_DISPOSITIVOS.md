# Pruebas con dos dispositivos (TestFlight)

Este documento cubre el tramo que va desde el código hasta tener la app en dos
iPhone reales y el protocolo para probar la sincronización de la Fase 5A.

> **Alcance real de lo que se puede automatizar desde el entorno de desarrollo:**
> el build firmado y la subida a TestFlight sí son automatizables (Codemagic).
> Las pruebas en **dos dispositivos físicos** requieren dos iPhone con sesión de
> iCloud y dos cuentas de Apple distintas, así que las ejecuta una persona. Lo
> que sí queda automatizado es el gate de calidad (analyze + 77 pruebas) antes
> de publicar, y la app deja a la vista el estado de sincronización para que la
> prueba manual sea verificable en vez de "a ojo".

---

## 1. Requisitos previos (una sola vez)

1. **Apple Developer Program** activo (99 USD/año). Sin esto no hay TestFlight.
2. **App Store Connect** → *My Apps* → nueva app:
   - Plataforma **iOS**.
   - Bundle ID: `familyBudget.com` (el que tiene el proyecto hoy).
   - SKU libre, por ejemplo `familybudget-ios`.
   - Si el bundle id no aparece en la lista, hay que registrarlo antes en
     *Certificates, Identifiers & Profiles → Identifiers*.
3. **App Store Connect API key** (para que Codemagic firme y publique).
   Solo la puede crear el *Account Holder* o un *Admin*.

   **A) En Apple** — [appstoreconnect.apple.com](https://appstoreconnect.apple.com) →
   **Users and Access** → pestaña **Integrations** → **App Store Connect API** →
   **Team Keys** → **+** (Generate API Key):

   | Campo del diálogo de Codemagic | De dónde sale |
   |---|---|
   | **Issuer ID** | Arriba de la tabla de keys, un UUID común a todo el equipo (ej. `7d852fa2-8afd-47ca-…`) |
   | **Key ID** | Columna de la key que acabas de crear (ej. `CTBX73945F`) |
   | **API key (.p8)** | Botón **Download API Key** de esa key. **Solo se descarga una vez** |

   Nombre de la key en Apple: `codemagic`. Rol: **App Manager** (si al firmar
   falla por permisos, usa **Admin**).

   **B) En Codemagic** — el campo **App Store Connect API key name** no viene de
   Apple: es una etiqueta que eliges tú. Hoy la integración se llama
   **`familyBudget`** y así está referenciada en `codemagic.yaml`:

   ```yaml
   integrations:
     app_store_connect: familyBudget
   ```

   Si la renombras en Codemagic, actualiza esa línea (el valor de la derecha es
   el nombre de la integración; `app_store_connect` a la izquierda es lo que la
   expone como variables `APP_STORE_CONNECT_*` y no se toca).

   Si lo llamas de otra forma, el build falla con
   `App Store Connect integration "..." does not exist`.
   No subas el `.p8` al repositorio: lo guarda Codemagic.
4. **Firebase**: la app iOS debe existir en el proyecto `family-budget-ae861`
   con bundle id `familyBudget.com`. Si cambias el bundle id, hay que registrar
   la nueva app y actualizar `FIREBASE_IOS_BUNDLE_ID` (el CI falla si no
   coinciden, a propósito).

---

## 2. Configurar Codemagic

1. Conectar el repositorio (`codemagic.yaml` ya está en la raíz).
2. **Settings → Integrations → Developer Portal**: añadir la App Store Connect
   API key con el nombre exacto `app_store_connect` (así lo referencia el YAML).
3. **Environment variables** → crear dos grupos:
   - `firebase` (marcar *secure* cada valor):

     ```text
     FIREBASE_IOS_API_KEY
     FIREBASE_IOS_APP_ID
     FIREBASE_IOS_BUNDLE_ID      = familyBudget.com
     FIREBASE_MESSAGING_SENDER_ID
     FIREBASE_PROJECT_ID
     FIREBASE_AUTH_DOMAIN
     FIREBASE_STORAGE_BUCKET
     FIREBASE_MEASUREMENT_ID
     ```

     Los valores son los mismos del `.env` local (ese archivo **no** se sube).
   - `apple_signing`:
     ```text
     CERTIFICATE_PRIVATE_KEY = <contenido completo de la clave RSA>
     APPLE_TEAM_ID           = XXXXXXXXXX   (opcional; si falta se usa el del perfil)
     ```

     La clave privada es la que permite a Codemagic **crear** el certificado de
     distribución y el perfil de App Store (firma automática por CLI); no hay
     que subir `.p12` ni `.mobileprovision`. Se genera una sola vez:

     ```bash
     ssh-keygen -t rsa -b 2048 -m PEM -f ~/Desktop/ios_distribution_private_key -q -N ""
     cat ~/Desktop/ios_distribution_private_key | pbcopy   # pegar en Codemagic
     ```

     Si en algún momento se prefiere el modo "Code Signing Identities" (subir
     los archivos a mano), habría que añadir `ios_signing` con
     `distribution_type: app_store` y `bundle_identifier`, y quitar los cuatro
     scripts de firma por CLI: mezclar ambos modos produce el error
     `No matching profiles found for bundle identifier`.
4. **TestFlight → probadores internos**: el grupo interno **`Family`** debe
   existir y los probadores tienen que ser **usuarios del equipo** (App Store
   Connect → *Users and Access*): aceptan la invitación de Apple, activan doble
   factor y entran en TestFlight con ese mismo Apple ID. Entonces ven todos los
   builds procesados, sin enlace ni asignación.
   ⚠️ **El YAML ya NO usa `beta_groups`**: la API de App Store Connect rechaza
   asignar builds a grupos internos (`Cannot add internal group to a build`), así
   que ese paso solo servía para romper el publishing. `beta_groups` solo vale
   para grupos **externos** (esos sí exigen Beta App Review y envían enlace).
   El build ya **no** se exporta con `testFlightInternalTestingOnly`: ese flag
   lo dejaba no elegible para la App Store y obligaba a generar un build aparte
   para publicar. Ahora el mismo build sirve para TestFlight interno y para
   enviarlo a revisión cuando se decida (para pruebas externas sí hay que
   configurar la Beta App Information).
5. Lanzar el build:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

   El workflow `ios-testflight` corre en un `mac_mini_m2`, exige analizador y
   pruebas en verde, firma con los perfiles que genera Codemagic, compila el IPA
   y lo sube a TestFlight. Cada push/PR además ejecuta el workflow `validate`
   (analyze + tests, sin secretos).
6. Instalar **TestFlight** en los dos iPhone, aceptar la invitación y actualizar.

### Notas de mantenimiento

- `google_ml_kit` está en `pubspec.yaml` pero **no se usa en `lib/`**. Arrastra
  ~25 pods de ML Kit y es la causa de que el build tarde. Si no hay planes
  inmediatos de OCR de recibos, quitarlo reduce el IPA y el tiempo de CI.
- El proyecto no declara `NSCameraUsageDescription`. Si se empieza a usar la
  cámara hará falta en `ios/Runner/Info.plist` (si no, la app cierra al abrirla
  y App Review rechaza el build).
- `ios/Flutter/ephemeral/` y `.env` no se versionan; el CI los regenera.

---

## 3. Protocolo de prueba en dos dispositivos

Preparación: **A** = iPhone 1 (con `cuentaA@…`), **B** = iPhone 2
(con `cuentaB@…`). Ambos con la misma versión de TestFlight instalada.
En **Perfil** (ambos) debe verse la tarjeta de sincronización.

| # | Acción | Resultado esperado |
|---|--------|--------------------|
| 1 | A: registrarse y crear bóveda. Copiar el código de invitación | Aparece `Todo sincronizado` |
| 2 | B: registrarse, unirse con el código | B ve la bóveda, los miembros y los datos |
| 3 | A: crear cuenta + categoría | Aparecen en B en ≤ 1 s (listener) sin refrescar |
| 4 | A: crear gasto de 100 | Saldo baja en A y en B; presupuesto del mes cuadra en ambos |
| 5 | B: **modo avión**. Editar el nombre de la cuenta | Tarjeta pasa a `1 cambio pendiente de subir` |
| 6 | B: volver a red, esperar ≤ 30 s (o pulsar *Reintentar*) | Contador a 0; A ve el nombre nuevo |
| 7 | A: borrar el gasto del paso 4 | Desaparece en A y en B; el saldo vuelve al valor previo |
| 8 | A: borrar una cuenta con movimientos | Desaparece en ambos; los movimientos quedan ocultos |
| 9 | B: **modo avión**, borrar una categoría; A: editar esa misma categoría | Al volver la red gana la edición más reciente (`updatedAt`); no reaparece ni se duplica |
| 10 | A: marcar un gasto como privado | B **no** lo ve; A sí; los totales de B no lo incluyen |
| 11 | B: cerrar y reabrir la app; *pull to refresh* | No reaparecen borrados ni datos viejos |
| 12 | Perfil → *Limpiar caché local* en B | Todo se vuelve a descargar; sigue sin ver lo privado de A |

### Cómo leer un fallo

- **La tarjeta queda en "N pendientes"**: abrir la consola (Xcode → Devices, o
  `flutter logs`) y buscar `No se pudo sincronizar`; el mensaje queda además en
  la cola local (`lastError`). Causa típica: reglas de Firestore sin desplegar.
- **Reaparece un borrado**: revisar que ambos dispositivos estén en la misma
  versión (los tombstones solo existen desde la Fase 5A).
- **Los saldos no cuadran**: es la limitación conocida del modelo
  denormalizado (ver `HANDOFF.md` §7); confirmar con un tercer refresh y, si
  persiste, abrir incidencia anotando qué dispositivo borró qué.

---

## 4. Alternativa automatizable (dos simuladores, mismo Mac)

Para no depender de dos iPhone en cada iteración, se puede simular "dos
dispositivos" con dos simuladores iOS en el mismo Mac:

```bash
xcrun simctl list devices | grep -i iphone     # elegir dos UDID
flutter run -d <UDID-A>                        # cuenta A
flutter run -d <UDID-B>                        # cuenta B
```

Ventaja: mismo protocolo de la tabla de arriba, sin TestFlight ni firmas.
Limitación: no reproduce latencia real, ni cierre de app por el sistema, ni el
comportamiento de la cola de Firestore con red móvil.

Automatizar esto con `integration_test` (crear bóveda, invitar, verificar que
el segundo simulador recibe el cambio) es viable y sería el siguiente paso
natural de calidad: un test por escenario de la tabla 3–9, ejecutado con
`flutter drive` en los dos simuladores contra un proyecto Firebase de pruebas.
Requiere dedicar un proyecto Firebase exclusivo para tests (para no ensuciar
los datos reales) y ~1 día de trabajo; no está implementado todavía.

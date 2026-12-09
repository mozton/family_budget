# Envío a la App Store — nidoa

Guía operativa del envío. Complementa a `HANDOFF.md`: lo que aquí aparece como
**hecho** ya está en el árbol de trabajo y verificado con `dart analyze` y
`flutter test`; lo que aparece como **acción pendiente** solo se puede hacer en
App Store Connect, en el dispositivo o con `firebase deploy`.

- Bundle id: `familyBudget.com`
- Apple ID de la app: `6843364741`
- Workflow de CI que sube y envía: `ios-appstore` (tag `appstore-*` o manual)
- Estado del envío: `submit_to_app_store` con **release MANUAL**

---

## 1. Bloqueantes y su estado

| # | Bloqueo de Apple | Estado | Dónde |
|---|---|---|---|
| 1 | Borrado de cuenta dentro de la app (5.1.1(v)) | **hecho en código** | `lib/features/profile/**`, `firestore.rules` |
| 2 | Launch image de plantilla | **hecho** | `ios/Runner/Assets.xcassets/LaunchImage.imageset`, `LaunchScreen.storyboard` |
| 3 | Política de privacidad (URL pública + accesible en la app) | **texto listo**, falta publicarlo | `docs/legal/politica-de-privacidad.html`, pantalla `PrivacyPolicyScreen` |
| 4 | Cuenta demo para el revisor | **procedimiento listo**, falta crearla | §4 de este documento |
| 5 | Metadatos (capturas, descripción, keywords, soporte, edad…) | pendiente | App Store Connect |

Acciones que **solo puedes hacer tú** (no hay forma de hacerlas desde el repo):

1. `firebase deploy --only firestore:rules` — las reglas cambiaron (§2).
2. Publicar la política de privacidad y pegar su URL en ASC (§3).
3. Crear la cuenta demo y rellenar *App Review Information* (§4).
4. Build de release y envío (§5).

---

## 2. Borrado de cuenta (guía 5.1.1(v))

### Qué hace la app

`Perfil → Eliminar mi cuenta` abre un diálogo que pide la **contraseña**, explica
qué se borra y ejecuta, en este orden:

1. **Reautenticación** con correo y contraseña (Firebase exige sesión reciente
   para borrar la cuenta).
2. **Datos en Firestore**, bóveda por bóveda según la política
   `decideVaultExit` (`lib/features/vault/domain/services/vault_exit_policy.dart`):

   | Situación | Acción |
   |---|---|
   | Es el único miembro | Se borra la bóveda: movimientos, cuentas, categorías, miembros y la propia bóveda |
   | Es el dueño y hay más gente | Traspasa la propiedad al miembro más antiguo (`memberIds`), borra su pertenencia |
   | Es un miembro más | Solo borra su pertenencia |

   En los dos últimos casos se borran además sus **movimientos privados** (al
   irse, nadie podría volver a leerlos) y se conservan los compartidos, que son
   del hogar. También se borran las invitaciones que creó, su documento
   `users/{uid}` y su código de invitación.
3. **Caché local**: `AppDatabase.clearLocalCache()` y olvida la bóveda activa en
   `SharedPreferences` (`VaultRepository.forgetActiveVault`).
4. **Cuenta de Firebase** al final: al desaparecer, `authStateChanges()` deja al
   usuario en la pantalla de login.

Todo es idempotente: si el paso 2 falla a medias, reintentar continúa donde se
quedó y la cuenta sigue existiendo hasta el paso 4.

### Cambios en `firestore.rules` (hay que desplegarlos)

Sin ellos el borrado se queda a medias:

- **Un miembro puede sacarse a sí mismo** de `memberIds` (antes solo se podía
  añadir gente, así que el `uid` de quien se daba de baja quedaba colgado en el
  documento de otra familia). La regla comprueba que solo se quita a sí mismo:
  la lista baja exactamente en uno, conserva a los demás y el uid que sale es
  `request.auth.uid`.
- **`vaultInvites` permite `list` de las invitaciones propias**
  (`resource.data.ownerId == request.auth.uid`). Antes estaba en `false`, así que
  era imposible encontrar los códigos que se iban a quedar vivos. Un filtro
  `where('ownerId','==',uid)` cumple la regla; una consulta sin filtro sigue
  denegada.

```bash
firebase deploy --only firestore:rules
```

### Cómo probarlo (dos cuentas)

1. Cuenta A crea la bóveda; cuenta B se une con el código.
2. B marca un movimiento como privado y otro compartido.
3. B elimina su cuenta (contraseña correcta).
4. Comprobar en la consola de Firestore: `vaults/{id}.memberIds` ya no tiene a B,
   `members/B` borrado, el movimiento privado de B ya no existe, el compartido
   **sí**, `users/B` borrado, y `vaults/{id}.ownerId` sigue siendo A.
5. Repetir con A (dueño, con B dentro) → la propiedad pasa a B.
6. Repetir con una bóveda de un solo miembro → desaparece la bóveda entera y sus
   subcolecciones.
7. Intentar con contraseña incorrecta → mensaje «La contraseña no es correcta.» y
   el diálogo sigue abierto.

Pruebas automáticas: `flutter test test/account_deletion_test.dart` (13 casos:
política de salida, BLoC y diálogo).

---

## 3. Política de privacidad

- Texto publicable: `docs/legal/politica-de-privacidad.html` (autocontenido, sin
  dependencias, con la marca).
- Texto in-app: `lib/features/profile/presentation/pages/privacy_policy_screen.dart`
  (`Perfil → Política de privacidad`). Es el mismo documento, compilado, para que
  se pueda leer sin conexión.
- Contacto y URL centralizados en `lib/core/utils/nidoa_legal.dart`.

**Publicarla con GitHub Pages** (el repo ya es público):

1. GitHub → repo `mozton/family_budget` → *Settings* → *Pages*.
2. *Source*: **Deploy from a branch** · *Branch*: `main` · *Folder*: **`/docs`**.
3. Esperar 1-2 minutos y comprobar que abre:
   `https://mozton.github.io/family_budget/legal/politica-de-privacidad.html`
4. Pegar esa URL en ASC → *App Information* → **Privacy Policy URL**.

> Si cambias de URL, actualiza `NidoaLegal.privacyPolicyUrl` y este documento.

Si prefieres no publicar con Pages, sirve el mismo HTML en cualquier hosting
estático; solo tiene que quedar una URL pública y estable.

---

## 4. Cuenta demo para el revisor

La app exige iniciar sesión, así que el revisor **necesita credenciales**.

### Crearla (una vez)

1. En el iPhone, cierra sesión y regístrate con un correo controlado, por
   ejemplo `revision@nidoa.app`. Apple no envía correos a esa cuenta, pero la
   verificación de Firebase sí; acepta un correo sin verificar.
2. Crea una bóveda llamada `Casa demo` y añade datos que se vean bien:
   - 2-3 cuentas (una de ahorro, una de efectivo);
   - 6-8 categorías (comida, transporte, casa, salud…);
   - 8-10 movimientos repartidos en el mes en curso, uno de ellos **privado**;
   - un presupuesto mensual en alguna categoría.
3. **No borres esta cuenta**: al probar el borrado usa otra.

### Rellenarla en ASC

ASC → la app → *App Store* → la versión → *App Review Information*:

- *Sign-in required*: **marcado**
- *User name*: el correo de la cuenta demo
- *Password*: la contraseña (guardarla en el gestor de contraseñas, **nunca en el
  repositorio**: este repo es público)
- *Notes* (en inglés, que es lo que lee el revisor):

```text
nidoa is a shared family budget app.

Sign in with the demo account provided above. It already contains a demo vault
("Casa demo") with accounts, categories, transactions and a monthly budget, so
you can reach every screen without creating data.

Notes for review:
- The app works offline (local SQLite cache) and syncs with Firebase when there
  is connectivity. If data looks stale, pull the screen down to refresh.
- Transfers are created from the "+" button at the bottom of the home screen.
- "Movimientos" lists transactions; long-press a category or an account to edit
  or delete it.
- Account deletion (guideline 5.1.1(v)) is available in Profile (last tab) →
  "Eliminar mi cuenta". It asks for the account password and then permanently
  deletes the account and its personal data. Please use a throwaway account for
  this test; the demo account is kept for future reviews.
- Privacy policy: <URL de la política> (also inside the app: Profile →
  "Política de privacidad").
- Support: zamirfx3@gmail.com
```

> Sustituye `<URL de la política>` por la URL real del §3.

### Duración del envío en revisión

El objetivo es **release manual**: se envía a revisión y, cuando Apple aprueba,
el build queda listo pero **no se publica** hasta que pulses el botón.

---

## 5. Build y envío

```bash
# 1. Verificación local
dart analyze                                  # 0 errores, 0 warnings
flutter test                                  # 84 + 13 = 97 pruebas

# 2. Etiqueta que dispara el workflow de App Store
git tag appstore-1.0.0
git push origin appstore-1.0.0
```

O a mano: Codemagic → *Start new build* → *Tag* → `appstore-1.0.0` →
**iOS · App Store**.

El workflow ya: comprueba variables, verifica la ficha en ASC, firma por CLI,
genera el `ExportOptions.plist`, compila y sube con `submit_to_app_store`
(manual). Después hay que ir a ASC → *Ir a App Store Connect* → la versión →
*Submit for review*.

Antes del primer envío, en ASC:

- **Información de la app**: nombre `nidoa` (hoy la ficha se llama
  *BudgetFamily*), subtítulo, categoría, política de privacidad (§3), correo de
  soporte.
- **Privacidad de la app** (*App Privacy*): declarar qué se recoge —
  *Email*, *Name*, *User ID*, *Other Financial Info*, *User Content* —
  todos **vinculados al usuario**, uso **app functionality**, sin seguimiento.
  Se declara que la cuenta se puede eliminar (App Privacy → Account deletion).
- **Capturas**: mínimo 6.9" (iPhone 17/16 Pro Max) y 6.5"; el resto se reescala.
  Rellenar también *What's new*.
- **Edad**: 4+ (sin contenido sensible; la app no tiene compras ni anuncios).

---

## 6. Build atascado en «Procesando»

Lo normal son 5-30 minutos. Si pasa de una hora, no es lentitud: es un build
atascado, y no se puede cancelar desde la interfaz.

**Descartado el 2026-12-09** (comprobado en *Negocio → Acuerdos*): el Apple
Developer Program License Agreement, el acuerdo de apps gratuitas, el W-8BEN y
el Reglamento de Servicios Digitales están **activos**. La cuenta también es
*Individual* y la membresía está al día. Cuando uno de esos acuerdos queda
pendiente, los builds se quedan en «Procesando» indefinidamente: es el primer
sitio donde mirar y aquí ya está limpio.

Orden de comprobación si vuelve a pasar:

1. *Negocio → Acuerdos*: alguna fila sin «Activo» (lo acepta el Titular con 2FA).
2. *TestFlight → el build*: ¿«Missing Compliance»? Con
   `ITSAppUsesNonExemptEncryption=false` en `ios/Runner/Info.plist` no debería
   aparecer; si aparece, se responde ahí y el build arranca.
3. Correo del Titular: Apple avisa de *Invalid Binary* o de problemas de entrega
   (asuntos `ITMS-90xxx`). Un binario inválido a veces no se marca en la UI.
4. `developer.apple.com/system-status`: incidencia en App Store Connect.

**Arreglo**: resubir con un número nuevo — Codemagic usa
`--build-number="$BUILD_NUMBER"`, así que cada build incrementa solo. Ojo:
lanzarlo desde `main`, porque el `codemagic.yaml` se lee del commit construido.
Si el build nuevo también supera las 2 horas, es del lado de Apple: caso a
Developer Support con el número de build y la hora de subida.

Recuerda que un publishing en rojo **no invalida la subida**: el IPA ya está en
App Store Connect antes del paso que fallaba.

Mientras se resuelve, se puede probar sin TestFlight:

```bash
flutter install -d 00008120-00116C9114B8C01E
```

---

## 7. Cosas que **no** hay que hacer

- No aceptar el diálogo de Xcode *"Update to recommended settings"*: quita
  `ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES`, necesaria con pods Swift (Firebase).
- No subir `GoogleService-Info.plist` nuevo ni cambiar el bundle id
  `familyBudget.com`: está atado a la ficha y a `google-services.json`.
- No meter la contraseña de la cuenta demo en el repositorio.

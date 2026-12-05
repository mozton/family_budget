# HANDOFF — family_budget

Documento de traspaso para continuar el proyecto en una sesión nueva.

Fecha del traspaso: 2026-12-03 (actualizado tras la Fase 5A)
Workspace: `/Users/zamirflorentinoortega/Desktop/flutter/family_budget`

---

## 1. Qué es la app

App Flutter de presupuesto familiar para esposo y esposa:

- Cuentas, categorías, ingresos, gastos y transferencias.
- Caché local con Drift/SQLite.
- Firebase Auth y Firestore.
- Bóvedas compartidas para que ambos vean los mismos datos.
- Home con gráficos, historial, presupuesto y perfil.

La app ya pasó de ser un MVP local a tener login, vault, sincronización
robusta con tombstones y cola offline propia, tiempo real, privacidad de
transacciones y presupuesto real.

---

## 2. Estado actual

### Verificación (última pasada real)

- `dart analyze`: **0 errores y 0 warnings**. Quedan 11 avisos informativos
  (prints, `withOpacity`, argumentos `child` fuera de orden).
- `flutter test`: **77 pruebas pasaron** (33 previas + 44 nuevas de la Fase 5A).
- Las reglas de Firestore compilan en el emulador local.
- **No** se ha probado contra Firebase real en dos dispositivos desde este
  entorno.

### Trabajo sin commitear

El working tree sigue teniendo todos los cambios de las fases 1–5A sin
commitear sobre:

```text
d31e06d fix: resolve transaction balance validation and ordering issues in local data source
```

Antes de tocar nada, revisar:

```bash
git status --short
git diff
```

No revertir cambios sin revisar el diff. Se sugiere commitear la Fase 5A como
un bloque propio (`feat: sinronización con tombstones, outbox y conflictos`)
antes de empezar la Fase 5B.

---

## 3. Fases completadas

### Fase 1 — Autenticación

- Firebase Auth con email/contraseña, registro, recuperación, sesión
  persistente, `AuthGate`, perfil real y logout.
- Archivos: `lib/features/auth/`, `lib/main.dart`.

### Fase 2 — Vault familiar

- Crear bóveda, unirse con código, código copiable, miembros y propietario.
- Vault activo en SharedPreferences, reglas de Firestore.
- Archivos: `lib/features/vault/`, `firestore.rules`, `firebase.json`.

### Fase 3 — Datos por bóveda y sincronización

- Drift con `vaultId`; cuentas, categorías y transacciones filtradas por vault.
- Pull remoto → caché local; push local → Firestore; saldos tras cada cambio.
- Archivos: `lib/core/database/app_database.dart`, `lib/features/finance/*/data/**`.

### Fase 4 — Tiempo real, offline básico, privacidad y producto

- Listeners de Firestore, escrituras remotas no bloqueantes, privacidad de
  transacciones aplicada por reglas y por filtro local, presupuesto real,
  perfil real y limpieza de caché.

### Fase 5A — Sincronización robusta (esta fase)

1. **Metadatos de sincronización** en cuentas, categorías y transacciones:
   - `updatedAt` (epoch ms UTC), `deletedAt` (epoch ms UTC, `null` = viva) y
     `syncStatus` (`synced`, `pendingCreate`, `pendingUpdate`, `pendingDelete`).
   - Se guardan como `INTEGER` en milisegundos y **no** como `DateTimeColumn`:
     drift serializa `DateTime` con resolución de segundos y dos ediciones en el
     mismo segundo deben poder ordenarse.
2. **Migración Drift v4** (`schemaVersion = 4`):
   - Agrega las columnas a las tres tablas y crea `outbox_entries`.
   - Rellena `updatedAt` de las filas viejas desde su columna `date` y las deja
     como `synced` (el código previo ya publicaba cada cambio; marcarlas como
     pendientes habría reescrito el remoto con datos más viejos).
3. **Soft delete / tombstones**:
   - Borrar ya no elimina la fila: la marca con `deletedAt` y la oculta de todas
     las lecturas y streams.
   - Un `delete` repetido es idempotente (no revierte saldos dos veces ni
     duplica la intención).
   - En el remoto se escribe un **documento tombstone** (`deletedAt` en el doc)
     en lugar de borrarlo, para que los demás dispositivos puedan reconciliar.
4. **Outbox local con reintentos** (`lib/features/finance/sync/`):
   - Patrón transactional outbox: la intención se registra en la misma
     transacción de Drift que el cambio local.
   - Una fila por entidad remota (`unique(vaultId, entityType, entityRemoteId)`)
     y coalescencia de cambios; un borrado nunca se degrada a upsert.
   - El payload se reconstruye desde la fila local al enviar; si la fila cambió
     durante el envío el sello no coincide, la entrada se aplaza y se reenvía el
     estado nuevo.
   - Backoff exponencial determinista (2s → 4s → … → 15 min) y error visible.
   - Estado visible en Perfil: “Todo sincronizado” / “N cambios pendientes”.
5. **Reconciliación de snapshots remotos**:
   - `RemoteSnapshot` lleva `fromCache` (Firestore respondió de su caché). Con
     snapshots de caché **no** se reconcilian borrados.
   - Upsert con resolución de conflictos por `updatedAt`.
   - Si un documento ya no existe en el remoto y la fila local está
     sincronizada, se marca como tombstone local; las filas con cambios
     pendientes nunca se borran por ausencia remota.
   - El borrado remoto de una transacción **no** revierte saldos locales: el
     saldo llega ya ajustado en el snapshot de cuentas del dispositivo que
     originó el movimiento.
   - Se evita reescribir filas cuyo sello remoto ya coincide (menos avisos a los
     watchers de Drift).
6. **Resolución de conflictos**:
   - Filas sincronizadas: gana el más reciente (en empate se acepta el remoto),
     así un snapshot viejo de la caché offline no pisa datos ya sincronizados.
   - Filas con cambios pendientes o tombstone: gana el más reciente; en empate
     gana lo local, porque ese cambio no se publicó.
   - `nextSyncStamp` es monótono: si el reloj del dispositivo está atrasado
     respecto al sello adoptado del remoto, avanza 1 ms.
7. **Purga de tombstones locales** a los 30 días, solo si ya están
   sincronizados (`AppDatabase.purgeSyncTombstones`).
8. **Listeners de tiempo real** de transacciones alineados con las reglas
   (`isPrivate == false` y `ownerId == uid`); una consulta sin filtros no puede
   demostrarle a Firestore que es segura.

Archivos nuevos de la fase:

- `lib/core/database/sync_columns.dart`
- `lib/core/database/sync_metadata.dart`
- `lib/core/utils/firestore_dates.dart`
- `lib/features/finance/sync/data/models/outbox_table.dart`
- `lib/features/finance/sync/data/models/outbox_entry.dart`
- `lib/features/finance/sync/data/models/remote_snapshot.dart`
- `lib/features/finance/sync/data/models/reconciliation_result.dart`
- `lib/features/finance/sync/data/models/sync_payload.dart`
- `lib/features/finance/sync/data/datasources/outbox_local_datasource*.dart`
- `lib/features/finance/sync/data/sync_conflict_resolver.dart`
- `lib/features/finance/sync/data/sync_engine.dart`
- `lib/features/finance/sync/data/sync_target.dart`
- `lib/features/finance/sync/data/sync_targets.dart`
- `lib/features/finance/sync/presentation/sync_lifecycle.dart`
- `lib/features/finance/sync/presentation/sync_status_card.dart`

Pruebas nuevas:

- `test/sync_conflict_resolution_test.dart` — reglas LWW y sello monótono.
- `test/soft_delete_test.dart` — tombstones, idempotencia, coalescencia, saldos.
- `test/remote_reconciliation_test.dart` — upsert, borrados remotos, caché
  offline, resurrección, snapshots de transacciones sin efectos.
- `test/sync_engine_test.dart` — drain, backoff, sello cambiado durante el
  envío, purga, intenciones huérfanas, pasadas concurrentes.
- `test/database_v4_migration_test.dart` — v3 → v4 y backfill.

### Fases anteriores: pruebas relevantes

- `test/auth_bloc_test.dart`, `test/login_screen_test.dart`
- `test/vault_bloc_test.dart`, `test/vault_onboarding_test.dart`
- `test/vault_scoping_test.dart` — aislamiento por bóveda
- `test/transaction_firebase_mapper_test.dart`, `test/transaction_privacy_test.dart`
- `test/budget_page_test.dart`, `test/database_migration_test.dart`

---

## 4. Arquitectura actual

```text
Firebase Auth
   ↓
AuthGate
   ↓
VaultGate (crear/unirse/seleccionar vault)
   ↓
FinanceProviders (stateful: repos + outbox + SyncEngine, una sola vez)
   ↓
FinanceSyncLifecycle (start/dispose del motor) → FinanceRealtimeSync
   ↓
Navigator interno (rutas financieras)
   ↓
Drift local (fuente de verdad offline)  ⇄  Firestore (réplica compartida)
```

Flujo de escritura:

```text
UI → BLoC → caso de uso → repositorio → datasource local
                                   ├─ fila local con updatedAt/syncStatus
                                   └─ intención en outbox (misma transacción)
                                   
SyncEngine.drain()  →  SyncTarget  →  Firestore
       ↑                                     │
   debounce / timer 20s                      ↓
       └────────────  markSynced si el sello no cambió
```

Flujo de lectura:

```text
BLoC → repositorio → fetch remoto (RemoteSnapshot + fromCache)
                   → applyRemoteX (conflictos, tombstones, borrados)
                   → lecturas locales filtradas por vault, privacidad y deletedAt
```

### Firestore

```text
users/{uid}
vaults/{vaultId}
  name, ownerId, memberIds[], inviteCode, currency
vaults/{vaultId}/members/{uid}
vaults/{vaultId}/accounts/{remoteId}      + updatedAt, deletedAt
vaults/{vaultId}/categories/{remoteId}    + updatedAt, deletedAt
vaults/{vaultId}/transactions/{remoteId}  + updatedAt, deletedAt, isPrivate
vaultInvites/{code}
```

`updatedAt`/`deletedAt` se escriben como ISO-8601 UTC (compatible con los
documentos ya existentes) y se leen aceptando ISO, `Timestamp`, `DateTime` o
epoch ms.

### Drift

- `Accounts`, `Categories`, `Transactions` (con `SyncMetadataColumns`) y
  `OutboxEntries`.
- Schema **v4**, migración v1→v2→v3→v4.
- Reclamo de datos legacy (`vault_12345`, `vault1234`, `''`) a la bóveda activa
  al primer read.

---

## 5. Configuración manual pendiente

### 5.1 Habilitar Email/Password

Firebase Console → Authentication → Sign-in method → **Email/Password** →
Habilitar. Sin esto, el login falla con `operation-not-allowed`.

### 5.2 Desplegar reglas de Firestore

El CLI de Firebase tenía credenciales vencidas al momento del traspaso.

```bash
firebase login --reauth
firebase deploy --only firestore:rules --project family-budget-ae861
```

Las reglas compilan localmente con:

```bash
firebase emulators:exec --only firestore --project family-budget-ae861 "echo RULES_OK"
```

`firebase.json` tiene el emulador de Firestore en el puerto **8081** porque el
8080 estaba ocupado.

### 5.3 Probar con dos cuentas (incluye la Fase 5A)

1. Dispositivo A: registrarse, crear bóveda; copiar el código desde Perfil.
2. Dispositivo B: registrarse y unirse con el código.
3. Crear cuenta/categoría/transacción en A y verificar que llegue a B.
4. **Borrar** una transacción en A y verificar que desaparezca en B (tombstone).
5. **Modo avión** en A: editar una cuenta. Debe quedar “1 cambio pendiente”.
   Al volver la red, el contador debe llegar a 0 y B debe ver el cambio.
6. Editar la misma cuenta en A y B casi a la vez: gana el `updatedAt` más
   reciente y no se duplica la fila.
7. Marcar una transacción como privada y verificar que B no la vea.

---

## 6. Comandos útiles

El wrapper `flutter` puede fallar por permisos del cache; en este workspace se
usó:

```bash
cd /Users/zamirflorentinoortega/Desktop/flutter/family_budget

/Users/zamirflorentinoortega/Development/flutter/bin/cache/dart-sdk/bin/dart analyze

/Users/zamirflorentinoortega/Development/flutter/bin/cache/dart-sdk/bin/dart \
  /Users/zamirflorentinoortega/Development/flutter/bin/cache/flutter_tools.snapshot \
  test --no-pub
```

Para regenerar Drift después de cambiar tablas:

```bash
dart run build_runner build
```

> Con la versión actual de `build_runner`/`drift_dev` **no** existe
> `--delete-conflicting-outputs` (se ignora con un aviso). Si la generación
> quedara inconsistente, borrar `lib/core/database/app_database.g.dart` y
> volver a ejecutar.

Evitar `dart format lib` masivo: reformatea `lib/firebase_options.dart` solo
agregando un newline y ensucia el diff. Si pasa, revertir ese archivo.

---

## 7. Límites y deuda técnica pendiente

### Modelo de saldos (limitación conocida, prioridad alta para 5B/6)

- El saldo de una cuenta y el `currentAmount` de una categoría son valores
  **denormalizados** que se ajustan por deltas y se publican tal cual.
- Consecuencia: si un dispositivo borra una transacción que solo había cacheado
  (creada en el otro móvil), revierte un delta que nunca aplicó localmente. El
  saldo se corrige cuando llega el snapshot de cuentas del dispositivo que sí la
  creó, y la resolución por `updatedAt` puede dejar ganar el saldo equivocado
  por unos segundos.
- Arreglo recomendado: recalcular saldos/acumulados desde las transacciones
  (o mover el cálculo a un único dueño por cuenta). No se hizo en 5A para no
  mezclar la migración de sincronización con un cambio de modelo contable.

### Sincronización

- Los tombstones remotos no se purgan nunca (solo los locales, a los 30 días).
  Falta una limpieza periódica server-side o vía Cloud Function.
- `last-write-wins` con relojes de cliente: un dispositivo con el reloj muy
  adelantado puede bloquear actualizaciones remotas hasta que el tiempo pase.
  Se mitiga con sellos monótonos; la solución definitiva es un reloj de servidor
  o contadores por documento.
- La cola es de *intención* (una fila por entidad), no un log de operaciones:
  no sirve para auditoría ni para replicar operaciones fuera de orden.
- No hay paginación en los snapshots remotos; con miles de movimientos habrá
  que paginar y ajustar la reconciliación de borrados (`isComplete`).

### Seguridad

- Las reglas permiten `get` de un vault a cualquier usuario autenticado para
  resolver el código de invitación; conviene endurecer el join con Cloud
  Functions o custom claims.
- `.env` se incluye como asset para Firebase; las API keys no son secretas, pero
  las reglas sí son críticas.

### Producto (Fase 5B+)

- Privacidad para **cuentas y categorías** (`isPrivate` existe pero no se aplica).
- Reportes/exportación CSV/PDF, metas reales, overview real.
- Recurrentes, notificaciones, biometría, multi-moneda, Google Sign-In.
- Tests de reglas de Firestore con `rules-unit-testing` y emulador.

---

## 8. Próximo plan recomendado

### Fase 5B — Privacidad completa y producto

1. Privacidad real para cuentas y categorías:
   - Reglas de Firestore espejo de las de transacciones.
   - Consultas de lectura con el mismo par de filtros que las transacciones.
   - Ojo: los saldos de una cuenta privada no deberían filtrarse por la
     sincronización de balances.
2. Reportes y exportación (CSV/PDF) desde la caché local.
3. Overview y metas conectados a datos reales.
4. Google Sign-In.
5. QA con dos dispositivos y reglas desplegadas (checklist de 5.3).

### Fase 6 — Modelo contable

1. Recalcular saldos y acumulados desde las transacciones (elimina la
   denormalización y los conflictos de balance).
2. Purgar tombstones remotos con retención.
3. Paginación de snapshots y reconciliación por lotes.

---

## 9. Prompt sugerido para la sesión nueva

```text
Estamos continuando el proyecto Flutter family_budget en
/Users/zamirflorentinoortega/Desktop/flutter/family_budget.

Lee completo el archivo HANDOFF.md de la raíz del proyecto y revisa el
estado real del workspace con git status, dart analyze y flutter test.
No asumas que el working tree está limpio: hay muchos cambios sin commitear.

Ya están implementadas las fases 1 a 5A: login, vault, datos por bóveda,
sincronización con Firestore, tiempo real, privacidad de transacciones,
presupuesto real, soft delete con tombstones, outbox con reintentos,
reconciliación de borrados y resolución de conflictos por updatedAt.

Quiero continuar con la Fase 5B: privacidad de cuentas y categorías,
reportes/exportación y overview real. Primero revisa el código y propón el
plan concreto y el orden de implementación. Después implementa paso a paso
y ejecuta las pruebas.
```

---

## 10. Archivos que no hay que perder de vista

- `lib/main.dart`
- `lib/features/auth/`
- `lib/features/vault/`
- `lib/features/finance/presentation/finance_providers.dart`
- `lib/features/finance/presentation/finance_realtime_sync.dart`
- `lib/features/finance/sync/**` (outbox, motor, conflictos, UI de estado)
- `lib/core/database/app_database.dart` (+ `app_database.g.dart`)
- `lib/core/database/sync_columns.dart`
- `lib/features/finance/*/data/**`
- `firestore.rules`, `firebase.json`
- `pubspec.yaml`
- `test/`

---

## 11. Estado de la meta de la sesión anterior

La meta de la Fase 5A quedó cumplida: esquema v4 con metadatos de
sincronización, tombstones, outbox con reintentos, reconciliación de borrados y
resolución de conflictos, con 77 pruebas verdes y el analizador sin errores ni
warnings.

La próxima sesión debería crear su propia meta enfocada en la Fase 5B.

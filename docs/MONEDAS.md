# Monedas (DOP / USD) — modelo y estado

Documento vivo de la función "cuentas en dólares". Actualizado: **2026-12-14**.

## Idea en una línea

**La moneda es de la cuenta, no del gasto ni de la categoría.** El saldo de una
cuenta vive en su moneda; lo único que se convierte a DOP es lo que se **muestra**
y lo que se **compara** con el presupuesto.

## Modelo

```
accounts                          transactions
┌────────────────────────┐        ┌──────────────────────────────────────────┐
│ id / remoteId           │        │ amount    (en la moneda de la cuenta)     │
│ name, type, icon, color │        │ from/toAccount, category, goalRemoteId    │
│ currency  DOP | USD  v6 │        │ ...                                        │
│ balance   (en SU moneda)│        └──────────────────────────────────────────┘
│ isSavings, isPrivate…   │
└────────────────────────┘
vaults.currency = moneda base (DOP)        categories.targetAmount = en DOP
```

- `accounts.currency` (esquema **v6**): `'DOP'` por defecto; `'USD'` para cuentas
  en dólares. El esquema admite cualquier código ISO; la UI ofrece DOP y USD.
- La cuenta «Ahorros» de las metas se crea en DOP (no se toca).
- Los importes de los movimientos siguen guardándose en la moneda de su cuenta.
  **Pendiente (fase 3)**: guardar también la moneda y la tasa del movimiento
  (`currency`, `fxRate`, `fxDate`) para que el histórico no cambie con el dólar.

## Tasa USD→DOP

- Repositorio: `lib/features/finance/currency/` (`ExchangeRate`,
  `ExchangeRateRepository`, `HttpExchangeRateRepository`).
- Fuente: `https://open.er-api.com/v6/latest/USD` (gratuita, sin clave).
  Timeout de 6 s; **nunca bloquea** una operación.
- Caché en `SharedPreferences` por fecha: durante el día no toca la red.
  Sin red devuelve la última conocida (`source: cache`). Si no hay ninguna, el
  repositorio devuelve `null` y la app **no suma** los importes en USD a los
  totales en DOP (mejor un total corto que uno falso).
- Tasa manual: `setManualRate` / `clearManualRate`. Manda sobre la de la API
  mientras exista. **Falta su pantalla** (ajustes / Perfil).
- Proveído en `main.dart` como `RepositoryProvider<ExchangeRateRepository>`.

## Conversiones hechas

| Pantalla | Cómo convierte |
|---|---|
| **Inicio · Balance total** | Suma cuentas DOP + cuentas USD × tasa. Si hay saldo USD muestra `USD x ≈ DOP y`; sin tasa, `tasa no disponible` y no lo suma. |
| **Inicio · Ingresos/Gastos del mes** | Cada movimiento se convierte según la moneda de **su cuenta** (`accountId` → cuenta → currency). |
| **Inicio · Resumen del mes** | Lo gastado en categorías presupuestadas se convierte igual antes de comparar con el límite en DOP. |
| **Presupuesto** | Igual: cada gasto se convierte por la moneda de su cuenta antes de sumar al total y a la categoría. |

La búsqueda de la cuenta acepta tanto `id` local como `remoteId`, como el resto
del proyecto.

## Pruebas

- `test/database_v6_migration_test.dart`: v5→v6 (cuentas existentes quedan en
  DOP), guardar/leer una cuenta USD, y el mapper de Firestore (incluido un
  documento antiguo sin `currency` → DOP).
- `test/exchange_rate_repository_test.dart`: caché diaria, fallback sin red,
  `null` sin tasa previa, tasa manual y validación.

## Pendiente, por fases

1. **Pantalla de tasa manual** en Perfil: ver la tasa del día (fuente y fecha),
   fijarla a mano y volver a la de la API.
2. **Fase 3 — movimientos con moneda y tasa**: añadir `currency`, `fxRate` y
   `fxDate` a la transacción al crearla (esquema v7). Los presupuestos
   compararían con la tasa **del movimiento**, no con la del día. Hoy la
   conversión usa la tasa vigente.
3. **Transferencias entre monedas** (comprar/vender dólares), con su tasa.
4. **Mostrar la moneda en Movimientos**: hoy el importe se ve con prefijo DOP
   fijo; debe usar la moneda de la cuenta del movimiento.
5. **Metas en USD**: necesitarían su propia cuenta de ahorro en dólares; hoy la
   de ahorro es una sola y en DOP.
6. **Reportes** en dos monedas.

## Decisiones tomadas

- **No** se toca el saldo de la cuenta con la conversión: sigue siendo nativo,
  con la misma deuda de denormalización conocida (Fase 6).
- La conversión para **mostrar** usa la tasa vigente; cuando los movimientos
  guarden su tasa (fase 3), se usará la suya.
- Las categorías siguen en la moneda base (DOP); una categoría en USD con su
  propio límite queda como opción v2 (campo `currency` en `categories`).
- La moneda de la bóveda sigue siendo DOP.

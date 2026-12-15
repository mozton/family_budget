# Monedas (DOP / USD) — modelo y estado

Documento vivo de la función "cuentas en dólares". Actualizado: **2026-12-14** (fases 1-3).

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
- **v7 (fase 3)**: cada movimiento guarda su moneda y la tasa usada
  (`transactions.currency`, `fx_rate`, `fx_date`). La moneda se toma de la
  cuenta y la tasa se **congela** al registrarlo; editarlo conserva la tasa
  original. Los movimientos previos quedan en DOP con tasa 1.
- Las transferencias **entre monedas distintas** están bloqueadas con un aviso
  hasta que exista el flujo de compra/venta de dólares (fase 4).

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
| **Presupuesto** | Igual, pero usando la **tasa congelada** del movimiento; la vigente solo es respaldo si faltara. |
| **Movimientos** | Cada fila muestra la moneda del movimiento (`USD 50.00`), no un DOP fijo. |

La búsqueda de la cuenta acepta tanto `id` local como `remoteId`, como el resto
del proyecto.

## Pruebas

- `test/database_v6_migration_test.dart`: v5→v6 (cuentas existentes quedan en
  DOP), guardar/leer una cuenta USD, y el mapper de Firestore (incluido un
  documento antiguo sin `currency` → DOP).
- `test/database_v7_migration_test.dart`: v6→v7 (movimientos existentes en DOP,
  tasa 1, sin fecha de tasa).
- `test/transaction_currency_test.dart`: sellado USD/DOP, edición conserva la
  tasa, transferencia entre monedas rechazada, mapper de Firestore.
- `test/exchange_rate_repository_test.dart`: caché diaria, fallback sin red,
  `null` sin tasa previa, tasa manual y validación.

## Pendiente, por fases

1. **Pantalla de tasa manual** en Perfil: ver la tasa del día (fuente y fecha),
   fijarla a mano y volver a la de la API.
2. **Transferencias entre monedas** (comprar/vender dólares): montos en origen y
   destino + tasa; hoy se rechazan con un aviso.
3. **Chip de resumen de Movimientos**: el total de arriba aún muestra DOP fijo
   (las filas ya muestran su moneda).
4. **Metas en USD**: necesitarían su propia cuenta de ahorro en dólares; hoy la
   de ahorro es una sola y en DOP.
5. **Reportes** en dos monedas.

## Decisiones tomadas

- **No** se toca el saldo de la cuenta con la conversión: sigue siendo nativo,
  con la misma deuda de denormalización conocida (Fase 6).
- La conversión para **mostrar** usa la tasa vigente; cuando los movimientos
  guarden su tasa (fase 3), se usará la suya.
- Las categorías siguen en la moneda base (DOP); una categoría en USD con su
  propio límite queda como opción v2 (campo `currency` en `categories`).
- La moneda de la bóveda sigue siendo DOP.

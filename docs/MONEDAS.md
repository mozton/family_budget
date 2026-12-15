# Monedas (DOP / USD) — modelo y estado

Documento vivo de la función "monedas (DOP / USD)". Actualizado: **2026-12-15** (fases 1-6).

## Idea en una línea

**Cada cuenta tiene dos saldos: pesos (DOP) y dólares (USD).** El movimiento
elige en qué moneda va (en gastos e ingresos, en el formulario; en
transferencias, moneda de origen y de destino), y solo se convierte a DOP lo que
se **muestra** y lo que se **compara** con el presupuesto. La categoría no tiene
moneda.

## Modelo

```
accounts (v10)                      transactions
┌────────────────────────┐        ┌──────────────────────────────────────────┐
│ id / remoteId           │        │ amount   (en la moneda del movimiento)    │
│ name, type, icon, color │        │ currency DOP | USD · fxRate · fxDate      │
│ balance     saldo DOP   │        │ toAmount (si cambia de moneda)            │
│ usdBalance  saldo USD   │        │ from/toAccount, category, goalRemoteId    │
│ isSavings, isPrivate…   │        └──────────────────────────────────────────┘
└────────────────────────┘
vaults.currency = moneda base (DOP)        categories.targetAmount = en DOP
```

- **v10 (fase 6)**: `accounts.usd_balance`. Cada cuenta tiene saldo en DOP
  (`balance`) y en USD (`usd_balance`): una tarjeta o banco guarda los dos a la
  vez. La migración pasa el saldo de las cuentas que estaban en `'USD'` a
  `usd_balance` y deja `balance` en 0. El campo `currency` queda solo como
  etiqueta de la cuenta de ahorro de cada moneda.
- **Gastos e ingresos**: el formulario trae selector de moneda; ese importe
  mueve el saldo de esa moneda en la cuenta. El **selector de cuentas muestra
  el saldo nativo de la moneda activa** (en USD, su `usd_balance`, sin
  convertir). **Las categorías no tienen saldo en dólares**: su presupuesto y
  acumulado están en DOP y se muestran en DOP; un movimiento en USD suma a la
  categoría su equivalente en DOP con la tasa congelada (el cálculo se hace al
  guardar, no al cambiar el selector).
- **Transferencias**: se eligen *moneda de origen* y *moneda de destino*. Si son
  distintas hay cambio de moneda (`to_amount` obligatorio, tasa sugerida del
  día) y se permite **la misma cuenta** (comprar/vender dólares dentro de ella).
  Si son iguales, mueve ese saldo en las dos cuentas y no guarda `to_amount`.
- **Metas**: la cuenta «Ahorros» (DOP) y «Ahorros USD» se siguen creando por
  moneda; el aporte/retiro va en la moneda de la meta y mueve ese saldo de la
  cuenta elegida (cualquiera puede tener ambos). Lo valida la transferencia
  («Saldo insuficiente en "X" (USD)…»).
- `accounts.currency` (esquema **v6**): etiqueta heredada; ya no decide la
  moneda de los movimientos.
- **v7 (fase 3)**: cada movimiento guarda su moneda y la tasa usada
  (`transactions.currency`, `fx_rate`, `fx_date`). La moneda se toma de la
  cuenta y la tasa se **congela** al registrarlo; editarlo conserva la tasa
  original. Los movimientos previos quedan en DOP con tasa 1.
- **v9 (fase 5)**: `goals.currency`. Aportar a una meta en USD exige una cuenta en USD; si no existe «Ahorros USD» se crea sola. Aportar desde una cuenta de otra moneda se rechaza con aviso. Las metas existentes quedan en DOP.
- **v8 (fase 4)**: `transactions.to_amount`. Una transferencia entre monedas
  distintas guarda cuánto recibe la cuenta de destino y la tasa implícita
  (siempre expresada como DOP por USD). El origen baja en su moneda y el
  destino sube en la suya. Si falta el monto de destino, se rechaza con aviso.
  En transferencias de la misma moneda `to_amount` se guarda en `null`.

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
  mientras exista. Su pantalla está en **Perfil → Tasa del dólar**: muestra la
  vigente con su fuente, permite actualizarla, fijar una manual y volver a la
  API.
- Proveído en `main.dart` como `RepositoryProvider<ExchangeRateRepository>`.

## Conversiones hechas

| Pantalla | Cómo convierte |
|---|---|
| **Inicio · Balance total** | Suma cuentas DOP + cuentas USD × tasa. Si hay saldo USD muestra `USD x ≈ DOP y`; sin tasa, `tasa no disponible` y no lo suma. |
| **Inicio · Ingresos/Gastos del mes** | Cada movimiento se convierte según la moneda de **su cuenta** (`accountId` → cuenta → currency). |
| **Inicio · Resumen del mes** | Lo gastado en categorías presupuestadas se convierte igual antes de comparar con el límite en DOP. |
| **Presupuesto** | Igual, pero usando la **tasa congelada** del movimiento; la vigente solo es respaldo si faltara. |
| **Movimientos** | Cada fila muestra la moneda del movimiento (`USD 50.00`), no un DOP fijo. |
| **Transferir** | Si las cuentas están en monedas distintas aparece «Monto a recibir» con la conversión de la tasa del día, editable. Al editar una transferencia también se puede cambiar el monto de destino. |
| **Movimientos** | La fila muestra su moneda; los chips de Ingresos/Gastos muestran el equivalente en DOP (cada uno con su tasa congelada). |
| **Metas (v9)** | Cada meta tiene moneda (DOP/USD, selector al crearla). Sus aportes y retiros usan una cuenta de ahorro **de esa moneda** («Ahorros» y «Ahorros USD»), y solo admite cuentas de la misma moneda. El progreso queda en la moneda de la meta. |

La búsqueda de la cuenta acepta tanto `id` local como `remoteId`, como el resto
del proyecto.

## Pruebas

- `test/database_v6_migration_test.dart`: v5→v6 (cuentas existentes quedan en
  DOP), guardar/leer una cuenta USD, y el mapper de Firestore (incluido un
  documento antiguo sin `currency` → DOP).
- `test/database_v7_migration_test.dart`: v6→v7 (movimientos existentes en DOP,
  tasa 1, sin fecha de tasa).
- `test/database_v8_migration_test.dart`: v7→v8 (`to_amount` nulo).
- `test/transaction_currency_test.dart` cubre además la transferencia DOP→USD
  (saldos por moneda), el rechazo sin monto de destino, y que una transferencia
  de la misma moneda no guarde `to_amount`.
- `test/database_v9_migration_test.dart`: v8→v9 (metas existentes en DOP).
- `test/database_v10_migration_test.dart`: v9→v10 (cuenta en dólares → su saldo
  pasa a `usd_balance`).
- `test/transaction_currency_test.dart`: gasto en USD mueve `usd_balance` (no
  `balance`), cambio de moneda dentro de la misma cuenta, transferencia en USD
  mueve los dos saldos USD, editar conserva la tasa.
- `test/goal_contribution_test.dart`: meta en USD usa (y crea) «Ahorros USD»,
  no toca el ahorro en pesos, y rechaza aportes desde cuentas en otra moneda.
- `test/transaction_currency_test.dart`: sellado USD/DOP, edición conserva la
  tasa, transferencia entre monedas rechazada, mapper de Firestore.
- `test/exchange_rate_repository_test.dart`: caché diaria, fallback sin red,
  `null` sin tasa previa, tasa manual y validación.

## Pendiente, por fases

1. **Reportes** en dos monedas (el export CSV/PDF y reportes aún no existen).
2. **Tasa en Movimientos**: si un movimiento en USD llegara sin tasa (fxRate 1,
   p. ej. creado antes de la v7 o sin red), el chip lo cuenta 1:1.

## Decisiones tomadas

- **No** se toca el saldo de la cuenta con la conversión: sigue siendo nativo,
  con la misma deuda de denormalización conocida (Fase 6).
- La conversión para **mostrar** usa la tasa vigente; cuando los movimientos
  guarden su tasa (fase 3), se usará la suya.
- Las categorías siguen en la moneda base (DOP); una categoría en USD con su
  propio límite queda como opción v2 (campo `currency` en `categories`).
- La moneda de la bóveda sigue siendo DOP.

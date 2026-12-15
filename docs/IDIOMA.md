# Idioma (ES/EN) y moneda principal

Actualizado: **2026-12-15**.

## Dónde se elige

Perfil → **Configuraciones de cuenta** → **Idioma** (Español / English) y
**Moneda principal** (DOP / USD). Se guarda en el dispositivo
(`SharedPreferences`: `app_locale`, `app_primary_currency`) con `AppSettings`
(`lib/core/settings/app_settings.dart`), que se lee en `main()` y escucha
`MaterialApp` para cambiar de idioma al instante.

## Cómo se traduce

- **`lib/core/l10n/l10n.dart`**: diccionario español → inglés. La clave es el
  texto en español; `L10n.t('Guardar')` devuelve `Save` si la interfaz está en
  inglés y el texto tal cual si no hay traducción (o si está en español). La
  búsqueda no distingue mayúsculas porque los rótulos se pintan en mayúsculas.
- **`lib/core/l10n/app_text.dart`**: `Text` propio, igual que el de Flutter
  pero traduce su contenido en `build`. Las pantallas lo importan con
  `import 'package:flutter/material.dart' hide Text;` + el import de `app_text`.
  Así cualquier `Text('...')` (y `const Text('...')`) se traduce sin tocar la
  pantalla. Los `label:`/`hint:` que van a `InputDecoration` pasan por
  `L10n.t` (hint centralizado en `CustomLabeledTextField`).
- Material (selectores de fecha, diálogos del sistema) se traduce con
  `GlobalMaterialLocalizations` y los `supportedLocales` `es`/`en`.
- Los **datos** (nombres de cuentas, categorías, notas, metas) no se traducen.
- Pruebas: `test/l10n_test.dart` (idioma por defecto, traducción, mayúsculas,
  fallback, persistencia y el `Text` propio).

### Agregar un texto nuevo

1. Escribe el texto en español como siempre.
2. En `Text(...)` no hace falta nada más si añades la entrada al mapa `_en`.
3. Añade `'Texto en español': 'English text',` en `lib/core/l10n/l10n.dart`.
4. Si va en un `InputDecoration` (`labelText`, `hintText`) o `tooltip`, envuélvelo
   con `L10n.t('…')`.

### Pendiente de i18n

- Cadenas con interpolación («2 metas activas», «Faltan DOP …») siguen en
  español; habría que pasarlas a texto + variables.
- El contenido largo de la política de privacidad queda en español (igual que
  el HTML publicado).

## Moneda principal

Es una preferencia de **visualización y de selección por defecto**, no cambia
la moneda en que se guardan los datos (DOP):

- Gasto, Ingreso y Transferir (origen y destino) arrancan en la moneda
  principal.
- Inicio: saldo total en la moneda principal (la otra moneda como línea
  secundaria), Ingresos/Gastos del mes, resumen del mes (presupuesto, gastado y
  desglose por categoría) y semana, convertidos a la tasa vigente. Los
  movimientos históricos usan su tasa congelada.
- **Pendiente**: la pantalla Presupuesto y la tarjeta de total de Metas siguen
  en DOP; el presupuesto de cada categoría es en DOP por diseño.

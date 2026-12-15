# Entrada por voz (dictar movimientos)

Actualizado: **2026-12-15**. Texto libre en español → movimiento prellenado o
guardado. La voz se reconoce con el sistema operativo (`speech_to_text`), gratis
y sin API key; la interpretación es local.

## Flujo

1. En **Nueva Entrada** (Gasto / Ingreso / Transferir), botón **Dictar**.
2. Hoja de escucha: transcripción en vivo; se detiene sola tras ~3 s de silencio
   (`pauseFor`), o con **Listo**. **Cancelar** descarta.
3. El `VoiceParser` interpreta la frase y la pantalla **prellena** el formulario.
4. **Hoja de confirmación** con el resumen (monto + moneda, categoría, cuenta,
   nota) y las dudas detectadas: **Guardar / Editar / Cancelar**.
5. Al guardar, SnackBar **DESHACER** (7 s): borra el movimiento recién creado y
   revierte saldos, categoría y metas con el borrado de siempre.
6. **Perfil → Guardar por voz sin confirmar** (apagado por defecto): si el
   comando es `confident` (tipo y monto claros, cuenta y categoría reconocidas,
   sin dudas) guarda directo. Las **transferencias siempre confirman**.

Anti-duplicado: la misma orden interpretada dos veces en 10 s no se guarda dos
veces (`VoiceDedupe`).

## Qué entiende el parser

Archivo: `lib/features/finance/transactions/domain/voice/voice_parser.dart`.

- **Tipo**: gasté / pagué / compré → gasto; recibí / cobré / gané /
  «me pagaron» / ingreso → ingreso; transferí / pasé / mandé / envié →
  transferencia. Si hay verbos de gasto e ingreso juntos, se marca duda.
- **Monto**: cifras («50», «50.50», «2,000») o palabras («cincuenta», «mil
  doscientos con cincuenta» = 1200.50, «dos mil quinientos» = 2500). El número
  junto a la moneda o al verbo pesa más.
- **Moneda**: pesos/DOP → `DOP`; dólares/DOP-USD («dólares, dólar, USD») →
  `USD`. Si no se dice, queda la que esté seleccionada en el formulario.
- **Cuenta**: por nombre exacto de la cuenta (comparación sin acentos ni
  mayúsculas, nombre completo). Para transferencia: «de/desde X a/hacia Y»; si
  no hay preposición, orden de aparición.
- **Categoría**: por nombre exacto de una categoría del tipo de la pestaña.
- **Nota**: lo que sobra de la frase (sin monto, moneda, nombres, verbos ni
  conectores).

Limitaciones v1: nombres exactos (no hay coincidencia parcial ni sinónimos);
la fecha es hoy; no entiende fechas/horas dichas; el parser admite algunas
palabras en inglés pero la app aún no está traducida; no hay transferencias con
cambio de moneda por voz (se puede editar) ni misma cuenta origen/destino.

## Plataforma

- `speech_to_text: ^7.4.0`. iOS: `NSMicrophoneUsageDescription` y
  `NSSpeechRecognitionUsageDescription` en `Info.plist` (ya añadidos). Android:
  `RECORD_AUDIO` y `<queries>` con `android.speech.RecognitionService` (ya).
- Idioma: se elige el primer locale en español disponible (`es_DO`, `es_ES`,
  `es_US`, `es_MX`…). `es_DO` no suele existir en el sistema.
- Probarlo en el **teléfono real**: en el simulador de iOS el reconocimiento
  suele fallar.
- No hay backend ni clave: si algún día la precisión no alcanza, se cambia la
  fuente de texto por Whisper (proxy en Firebase) sin tocar el parser.

## Pruebas

`test/voice_parser_test.dart` (13): cifras y palabras, decimales, moneda, «me
pagaron», transferencia con preposiciones, dudas por falta de monto/cuenta/
categoría, mezcla de tipos, nota y palabras básicas en inglés.

## Ajustes

`VoiceSettings` (`lib/core/settings/voice_settings.dart`) guarda en
`SharedPreferences` (`voice_auto_save`). El interruptor está en Perfil.

# Launch Screen Assets

Imagen de arranque de **nidoa**. No es la plantilla de Flutter: son tres PNG
opacos generados desde el máster de marca.

| Archivo | Tamaño | Uso |
|---|---|---|
| `LaunchImage.png` | 140×140 px | @1x |
| `LaunchImage@2x.png` | 280×280 px | @2x |
| `LaunchImage@3x.png` | 420×420 px | @3x |

- Máster: `docs/branding/app_icon_1024.png`.
- Fondo del storyboard: `#FAF8FB`, el mismo del máster (sin costuras).
- Regenerar tras cambiar el máster:

```bash
tools/generar_launch_image.sh
```

Si el nuevo máster tiene otro color de fondo, ajusta `backgroundColor` en
`ios/Runner/Base.lproj/LaunchScreen.storyboard` o se verá el borde del cuadrado.

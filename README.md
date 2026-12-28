# GYRA

Spin the ring. Catch the color. / Gira el aro. Atrapa el color.

Juego móvil casual para iOS y Android hecho con Flutter + Flame. Bolas de
colores caen hacia un aro de colores: toca a la izquierda o a la derecha para
girarlo y que cada bola caiga en su color. La velocidad no tiene techo y las
novedades llegan de una en una. Diseño completo en
[Documentation/GDD.md](Documentation/GDD.md).

Incluye tienda, logros, misiones, rachas, ligas, anuncios, compras, splash
con permisos, notificaciones y textos en español e inglés.

Privacidad: <https://gyra-game.pages.dev/privacy/>. Soporte: <https://gyra-game.pages.dev/support/>.

**Lo que falta para publicar:** [docs/puesta-en-marcha.md](docs/puesta-en-marcha.md).

## Desarrollo

Flutter **3.50.1** (Dart 3.14).

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

- Reglas del juego (Dart puro, sin Flutter): `lib/rules/` — `round.dart` es la ronda.
- Dibujo y controles: `lib/game/gyra_playfield.dart`, `lib/game/ring_layout.dart`.
- Pantallas: `lib/shell/`. Progresión y economía: `lib/progression/`.
- Online (rankings, ligas, cuentas): `lib/online/` y `backend/`.
- Balance: `dart run tool/simulate.dart`.
- Capturas de pantallas: `UI_PREVIEW=1 UI_PREVIEW_DIR=/tmp/prev flutter test test/ui_preview_test.dart`.
- Capturas de tienda: `STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart`.
- Icono: `APP_ICON=1 flutter test test/app_icon_test.dart && dart run flutter_launcher_icons`
  (luego deshaz el cambio que la herramienta mete en `ios/Runner.xcodeproj/project.pbxproj`).

Identificador de app: `com.gyraapp.game` (Android e iOS).

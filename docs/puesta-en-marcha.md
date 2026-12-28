# Gyra: lo que falta para publicar

El juego está completo y funciona sin conexión. Estas piezas dependen de
cuentas tuyas y no se pueden hacer desde el código. Mientras falten, el juego
sigue funcionando: los rankings y ligas se ocultan, una build de tienda no
muestra anuncios y la tienda de pago no aparece hasta que las tiendas
devuelven precios.

Identificadores ya fijados en el repo:

- Bundle id / paquete: `com.gyraapp.game`
- Nombre en el dispositivo: `GYRA`
- Nombre de tienda: `GYRA: Gira el aro` / `GYRA: Spin the Ring`
- Rama por defecto del CI de publicación: `master`

## 1. Secretos del repo (Settings → Secrets and variables → Actions)

Usa la misma cuenta de Apple y la misma de Google Play que el resto de tus
juegos. Copia estos secretos; no los subas al repositorio:

- `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY`
- `IOS_DISTRIBUTION_P12`, `IOS_DISTRIBUTION_P12_PASSWORD`
- `PLAY_SERVICE_ACCOUNT_JSON`
- `SECRETS_ADMIN_TOKEN` (con permiso sobre este repo), y luego lanza a mano
  **Android keystore bootstrap**: crea la clave de subida nueva de Gyra y
  guarda los cuatro secretos `ANDROID_*` solo.

## 2. App Store Connect

- Crea la app una vez (Mis apps → +): nombre "GYRA: Gira el aro", bundle id
  `com.gyraapp.game`, idioma principal español. Apple no deja crearla por API.
  El App ID, Sign in with Apple y las notificaciones los da de alta el propio
  CI en la primera build.
- Después, cada push a `master` sube una build a TestFlight. Las fichas
  (`fastlane/metadata`) y las capturas (`fastlane/screenshots`) ya están en
  español e inglés: lanza **iOS metadata** cuando quieras subirlas.
- Compras: crea los productos de `docs/in-app-purchases.md` con el prefijo
  `com.gyraapp.game.`.

## 3. Google Play Console

- Crea la app "GYRA: Gira el aro" con el paquete `com.gyraapp.game`.
- La ficha, el icono de 512, el gráfico destacado y las capturas de móvil y
  tablet están en `android/fastlane/metadata` y el CI los sube con cada build
  cuando `PLAY_SERVICE_ACCOUNT_JSON` está definido.
- Productos de compra: los mismos ids con el prefijo `com.gyraapp.game.`.

## 4. Firebase (rankings, ligas, cuentas, analítica, push)

Crea un proyecto de Firebase para Gyra (recomendado) o añade las apps iOS y
Android con `com.gyraapp.game` a un proyecto que ya uses. Pásame
`GoogleService-Info.plist` y `google-services.json`; yo relleno
`lib/core/firebase_config.dart`. Con un proyecto nuevo hay que seguir
`docs/online-setup.md` (Firestore, Auth, desplegar `backend/`). Si compartes
proyecto con otro juego, avísame y separo las colecciones de Gyra antes de
activarlo.

`ENFORCE_APP_CHECK` está apagado por defecto.

## 5. AdMob

Crea la app Gyra (iOS y Android) y sus unidades **intersticial** y **con
recompensa**, y pásame los 2 app ids y las 4 unidades. Hasta entonces la
versión de tienda no muestra ningún anuncio ni el producto «Quitar anuncios»;
solo las builds de desarrollo usan los ids de prueba de Google
(`lib/core/ad_config.dart`, `ios/Runner/Info.plist`,
`android/app/src/main/AndroidManifest.xml`).

Cuando exista el publisher id, sustituye el marcador de `docs/app-ads.txt`.

## 6. Web de privacidad y soporte

`docs/privacy`, `docs/support` y `docs/delete-account` son las páginas. La de
borrado es la URL que pide Google Play en Seguridad de los datos
(`https://gyra-game.pages.dev/delete-account/`). Publícalas en Cloudflare
Pages conectado a la carpeta `docs/` de este repo en
`https://gyra-game.pages.dev`, o dime la URL que uses y la cambio. Publica
también `docs/app-ads.txt` en la raíz de ese sitio.

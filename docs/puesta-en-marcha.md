# Gyra: lo que falta para publicar

El juego está completo y funciona sin conexión. Estas piezas dependen de
cuentas tuyas y no se pueden hacer desde el código. Mientras falten, el juego
sigue funcionando: los rankings y ligas se ocultan, los anuncios usan las
unidades de prueba de Google y la tienda de pago no aparece.

## 1. Secretos del repo (Settings → Secrets and variables → Actions)

Copia los mismos valores que usa Tangle; la cuenta de Apple y la de Google
Play son las mismas:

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
  `com.gyraapp.game.` (mismos ids y precios que Tangle).

## 3. Google Play Console

- Crea la app "GYRA: Gira el aro" con el paquete `com.gyraapp.game`.
- La ficha, el icono de 512, el gráfico destacado y las capturas de móvil y tablet están en `android/fastlane/metadata` y el CI los sube solo con cada build.
- Productos de compra: los mismos ids con el prefijo `com.gyraapp.game.`.

## 4. Firebase (rankings, ligas, cuentas, analítica, push)

Lo más rápido: en el proyecto de Firebase de Tangle, **Añadir app** iOS y
Android con `com.gyraapp.game` y pásame los dos archivos
(`GoogleService-Info.plist` y `google-services.json`); yo relleno
`lib/core/firebase_config.dart`. Con un proyecto aparte hay que repetir los
pasos de `docs/online-setup.md` (Firestore, Auth, desplegar `backend/`). Si
compartes proyecto, los rankings de Gyra van en colecciones propias: avísame y
lo separo antes de activarlo.

## 5. AdMob

Crea la app Gyra (iOS y Android) y sus unidades **intersticial** y **con
recompensa**, y pásame los 2 app ids y las 4 unidades. Hasta entonces la versión de tienda no muestra
ningún anuncio ni el producto «Quitar anuncios»; solo las builds de desarrollo
usan los ids de prueba de Google (`lib/core/ad_config.dart`,
`ios/Runner/Info.plist`, `android/app/src/main/AndroidManifest.xml`).

## 6. Web de privacidad y soporte

`docs/privacy`, `docs/support` y `docs/delete-account` son las páginas. La de borrado es la URL que pide Google Play en Seguridad de los datos (`https://gyra-game.pages.dev/delete-account/`). Publícalas igual que las de
Tangle (Cloudflare Pages conectado a la carpeta `docs/` de este repo) en
`https://gyra-game.pages.dev`, o dime la URL que uses y la cambio.

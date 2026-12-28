# Gyra: lo que falta para publicar

El juego está completo y funciona sin conexión. Firebase, AdMob y las URLs
públicas ya están en el repo. Lo que queda depende de las tiendas y de
activar el inicio de sesión. La tienda de pago no aparece hasta que las
tiendas devuelven precios. El inicio de sesión con Google o Apple sigue
oculto hasta pegar los client ids.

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
- `GOOGLE_SERVICES_JSON` (opcional, base64 de `google-services.json`)
- `GOOGLE_SERVICE_INFO_PLIST` (opcional, base64 de `GoogleService-Info.plist`)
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

El proyecto es `gyra-game`. Las claves de las apps iOS y Android ya están en
`lib/core/firebase_config.dart`. `android/app/google-services.json` y
`ios/Runner/GoogleService-Info.plist` no se commitean. Sigue
`docs/online-setup.md` para Firestore, Auth y el despliegue de `backend/`.
Falta activar Google y Apple en Authentication y pegar los client ids.

`ENFORCE_APP_CHECK` está apagado por defecto.

## 5. AdMob

Los app ids y las cuatro unidades de GYRA ya están en
`lib/core/ad_config.dart`, `ios/Runner/Info.plist` y
`android/app/src/main/AndroidManifest.xml`. Las builds de debug y profile
siguen usando los ids de prueba de Google. `docs/app-ads.txt` tiene la línea
del publisher `pub-1413290666024098`.

## 6. Web de privacidad y soporte

Las páginas ya están publicadas:

- Privacidad: `https://gyra-game.pages.dev/privacy/`
- Soporte: `https://gyra-game.pages.dev/support/`
- Borrar cuenta: `https://gyra-game.pages.dev/delete-account/`
- app-ads.txt: `https://gyra-game.pages.dev/app-ads.txt`

`docs/privacy`, `docs/support` y `docs/delete-account` son las fuentes.
Cloudflare Pages sirve la carpeta `docs/` en `https://gyra-game.pages.dev`.

# Anuncios con AdMob: qué hay que crear

Los IDs reales de AdMob **aún no están** en el repositorio. Hasta que existan:

- `lib/core/ad_config.dart` deja vacías las unidades de producción.
- `ios/Runner/Info.plist` y `android/app/src/main/AndroidManifest.xml` usan los
  ids de prueba públicos de Google (`ca-app-pub-3940256099942544~…`).
- Una build de **release** no muestra anuncios ni el producto «Quitar anuncios».
- Las builds de **debug** y **profile** sí usan las unidades de prueba de Google.

Cuando tengas la cuenta, crea la app Gyra en iOS y en Android, más un bloque
intersticial y uno con recompensa en cada plataforma. Pega los ids en esos tres
sitios. No inventes ids.

Las apps de AdMob **aún no están vinculadas** a las fichas de las tiendas.
Cuando GYRA esté publicado, vincúlalas en AdMob para que termine la revisión
de AdMob. Antes de probar una build de release en un dispositivo, regístralo
como dispositivo de prueba (AdMob → Configuración → Dispositivos de prueba).

## Qué hace el juego

- **Vídeo con recompensa, "¿Una vida más?"**: al perder en modo infinito, si hay
  un vídeo cargado, sale una oferta con cuenta atrás de 6 s. Si el jugador mira
  el vídeo entero, sigue con 1 vida tras un 3-2-1. Una vez por ronda. No sale en
  el reto diario (para que el ranking diario sea justo) ni en el tutorial.
- **Vídeo con recompensa, "Doblar monedas"**: en la pantalla de resultados, una
  vez por ronda.
- **Intersticial** al salir de resultados (Otra vez o Menú), como mucho uno
  cada 3 rondas y cada 3 minutos, nunca en las 5 primeras partidas de un jugador
  nuevo, nunca al abrir la app y nunca justo después de que haya visto un vídeo
  con recompensa. Ajustable en `AdPolicy.store` (`lib/services/ad_policy.dart`).
- **Quitar anuncios** apaga los intersticiales. Los vídeos con recompensa
  siguen, porque los elige el jugador.
- Sin red o sin vídeo cargado no aparece ningún botón de anuncio.
- La música se silencia mientras hay un anuncio en pantalla.

## Consentimiento

1. Formulario de Google (UMP) para el EEE, Reino Unido y Suiza. Solo aparece
   ahí y solo si falta la respuesta.
2. En iPhone, el aviso de Apple "¿Permitir que GYRA rastree…?" (ATT).
3. Después se inicia AdMob y se precargan los anuncios.

`GyraServices.requestAdConsent()` hace los tres pasos y la llama la splash en
el primer arranque. Si nadie la ha llamado, se lanza sola al terminar la
primera partida. En los siguientes arranques, si ya está todo decidido, AdMob
arranca en silencio. En Ajustes aparece "Privacidad de anuncios" cuando Google
exige poder cambiar el consentimiento (EEE).

## 1. Cuenta y apps en AdMob

Pendiente (depende de tu cuenta):

1. Crear la app iOS y la app Android de GYRA.
2. Crear los cuatro bloques (intersticial y recompensa, en cada plataforma).
3. Pegar el app id de iOS en `GADApplicationIdentifier` (`ios/Runner/Info.plist`).
4. Pegar el app id de Android en `com.google.android.gms.ads.APPLICATION_ID`
   (`android/app/src/main/AndroidManifest.xml`).
5. Pegar las cuatro unidades en `lib/core/ad_config.dart`.
6. Completar los datos de pago y fiscales en AdMob (sin eso no cobras).
7. **Vincular cada app a su ficha** de App Store / Play cuando estén
   publicadas, para que termine la revisión de AdMob.
8. (Opcional) **Vincular a Firebase** el proyecto de GYRA, para ver ingresos
   junto a la analítica.
9. Antes de probar una release en un dispositivo, añádelo en
   AdMob → Configuración → **Dispositivos de prueba**. No pulses tus propios
   anuncios en un móvil que no esté registrado.

`ios/Runner/Info.plist` ya incluye `SKAdNetworkItems` con el identificador de
Google y los compradores que publica AdMob.

## 3. Privacidad y mensajes (AdMob → Privacidad y mensajes)

1. **RGPD (Reglamento europeo)**: crea un mensaje, añade las dos apps, idiomas
   español e inglés, enlace a la política:
   <https://gyra-game.pages.dev/privacy/> y publícalo.
2. **Mensaje de explicación de IDFA (iOS)**: créalo y publícalo. Es la pantalla
   que Google enseña antes del aviso de Apple; mejora el porcentaje de "Permitir".
   Si no lo creas, el juego lanza igualmente el aviso de Apple.

## 4. app-ads.txt

AdMob te da una línea tipo
`google.com, pub-XXXXXXXXXXXXXXXX, DIRECT, f08c47fec0942fa0`. Súbela como
`https://gyra-game.pages.dev/app-ads.txt` (la web de desarrollador de las
fichas de las tiendas). El archivo del repo (`docs/app-ads.txt`) es un
marcador hasta que exista el publisher id de GYRA. Sin ese archivo AdMob
reduce los anuncios que sirve.

## 5. App Store Connect

- **Privacidad de la app**: añade lo que recoge el SDK de Google para
  *Publicidad de terceros*: Identificadores (ID de dispositivo), Datos de uso
  (interacción con el producto, datos de publicidad), Ubicación aproximada (por
  la IP) y Diagnóstico. Marca **"Se usa para rastrear"** en el ID de dispositivo
  y los datos de publicidad.
- Clasificación por edades: indica que la app contiene anuncios
  (`fastlane/metadata/rating.json` ya marca `advertising`).
- El texto del aviso ATT está en `NSUserTrackingUsageDescription` (Info.plist).

## 6. Google Play Console

- **Contenido de la app → Anuncios**: "Sí, mi app contiene anuncios".
- **ID de publicidad**: declara que se usa para Publicidad o marketing.
- **Seguridad de los datos**: añade "ID de dispositivo u otros identificadores"
  y "Interacciones con la app", compartidos con terceros para publicidad.
- Actualiza el cuestionario de clasificación de contenido.

## 7. Comprobar antes de publicar

- En una build de **release**, `AdConfig.usingTestUnits` es false en las dos
  plataformas cuando las unidades reales están rellenadas (en debug y profile
  sigue en true, a propósito).
- En TestFlight / prueba interna: perder una partida debe ofrecer "¿Una vida
  más?" y, al cabo de unas rondas, salir un intersticial al pulsar "Otra vez".
  Usa un dispositivo de prueba mientras AdMob no haya terminado de revisar las
  apps.
- Tras comprar "Quitar anuncios" no deben salir intersticiales.

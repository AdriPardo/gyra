# Firebase Analytics setup

Rankings, leagues and Google/Apple sign-in use the same project. Their
setup is in [online-setup.md](online-setup.md).

The game ships with Firebase Analytics wired in but inactive. It starts only
when `lib/core/firebase_config.dart` has the keys for the platform **and** the
player taps "Yes, share" on the first-launch card (or turns on the switch in
Settings). Before that, nothing leaves the device.

The production keys of project `gyra-game` are already in
`lib/core/firebase_config.dart`. They identify the iOS and Android apps
(`com.gyraapp.game`). They are not secrets.

## 1. Project

The Firebase project is `gyra-game` (project number `407316998232`,
storage bucket `gyra-game.firebasestorage.app`). `backend/.firebaserc` already
points at that project.

| Platform | App id |
| --- | --- |
| Android (`com.gyraapp.game`) | `1:407316998232:android:c8d681ffa58b6ed4ad022d` |
| iOS (`com.gyraapp.game`) | `1:407316998232:ios:2fc4087334166bc8ad022d` |

Optional but recommended: **Project settings → Integrations → Google
Analytics → Data retention**: 2 months, and turn off Google signals.

## 2. Keys

`lib/core/firebase_config.dart` already has `apiKey`, `appId`,
`messagingSenderId`, `projectId` and `storageBucket` for both platforms.

These keys identify the app. They are not secrets, so they can live in the
repository. The native config files themselves are not needed.

Still empty until Google and Apple sign-in are turned on in the console:

- iOS `CLIENT_ID` into `googleIosClientId`, and add `REVERSED_CLIENT_ID` as a
  URL scheme in `ios/Runner/Info.plist`.
- The Web client ID into `googleWebClientId` (needed on Android).
- Set `appleSignInReady` and `appleSignInAndroidReady` to `true` only after
  Sign in with Apple is enabled in Firebase and on the Apple App ID.

## 3. Before the build ships

- App Store Connect → **App Privacy**: declare **Usage Data → Product
  Interaction** and **Identifiers → Device ID**, both *not linked to the user*,
  *not used for tracking*, purpose *Analytics*.
- Google Play → **Data safety**: the same, collected, optional, not shared.
- Publish the updated `docs/privacy/index.html`.

## What is sent

`game_started`, `game_finished` (score, duration,
difficulty step, mistakes, mode, level), `combo_reached`,
`challenge_completed`, `mission_claimed`, `reward_claimed`, `level_up`,
`tutorial_completed`, `booster_bought`, `cosmetic_bought`,
`analytics_allowed`, plus Firebase's automatic `first_open` and
`session_start`. No name, email, or advertising identifier. The iOS build links
`FirebaseAnalyticsCore` (`FIREBASE_ANALYTICS_WITHOUT_ADID=true` in the
Fastfile). AdMob still needs the advertising id on Android; Analytics itself
does not collect it (`google_analytics_adid_collection_enabled` is false).

## Native config files

`android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`
are gitignored and are not in the repository. The game calls
`Firebase.initializeApp` with the Dart options in
`lib/core/firebase_config.dart`, so a release build does not need those files
once the options are filled.

The Google services Gradle plugin is applied only when
`android/app/google-services.json` is present. To use that file in CI, set
`GOOGLE_SERVICES_JSON` to the base64 of the file downloaded from Firebase
(Add app → Android, package `com.gyraapp.game`). The Play workflow writes it
before the build when the secret exists.

On iOS, set `GOOGLE_SERVICE_INFO_PLIST` to the base64 of
`GoogleService-Info.plist`. The TestFlight workflow writes it before the
archive when the secret exists. Do not invent either file.

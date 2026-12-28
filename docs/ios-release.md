# iOS TestFlight

GitHub Actions archives GYRA and uploads it to TestFlight. Release signing is manual. CI imports one Apple Distribution certificate from secrets and downloads or creates the App Store profile with the App Store Connect API key. It does not create Apple Development certificates.

The workflow is `.github/workflows/ios-testflight.yml`. It runs on `macos-latest` with Flutter **3.50.1**, on every push to `master` and when someone starts it by hand.

| Constant | Value |
|---|---|
| Bundle id | `com.gyraapp.game` |
| Team ID | `2Q5F3SY9XM` |
| App Store Connect app Apple ID | Assigned when the app is created. Fastlane looks the app up by bundle id. |
| Signing | Manual on CI. One Apple Distribution certificate plus the App Store profile `GYRA App Store`. The Xcode project stays Automatic for a local Mac |

The marketing version stays the version in `pubspec.yaml` (`1.0.0`). The build number is the greater of the latest TestFlight build plus one and the GitHub Actions run number, so a re-run cannot reuse a build that is already on TestFlight.

## Secrets

Create an API key, then add three repository secrets (Settings → Secrets and variables → Actions). Do not commit the `.p8`.

| Secret | Format |
|---|---|
| `APP_STORE_CONNECT_KEY_ID` | The key id, about 10 letters and digits. Example shape: `AB12CD34EF`. |
| `APP_STORE_CONNECT_ISSUER_ID` | The issuer UUID shown at the top of the Integrations → App Store Connect API page. |
| `APP_STORE_CONNECT_API_KEY` | The `.p8` file contents **or** the base64 of that file. Both are accepted. |

PEM form, including the begin and end lines. Real line breaks are fine. A single line with the two characters `\` and `n` between lines is also fine:

```text
-----BEGIN PRIVATE KEY-----
MIGT...
-----END PRIVATE KEY-----
```

Base64 form is the standard encoding of that same file, one line, with no `data:` prefix and no surrounding quotes. The workflow rejects anything that is not a PEM after those two readings.

The key role must be **Admin**. Creating the one distribution certificate and the App Store profile needs Admin. Only an Account Holder or an Admin can create the key. Download the `.p8` once; Apple does not offer it again.

Two more secrets, created once. Do not commit either value.

| Secret | Format |
|---|---|
| `IOS_DISTRIBUTION_P12_PASSWORD` | A long password you invent. It unlocks the `.p12` and the encrypted artifact. |
| `IOS_DISTRIBUTION_P12` | Base64 of that `.p12`, one line, no `data:` prefix. The bootstrap section below produces the file. |
| `GOOGLE_SERVICE_INFO_PLIST` | Optional. Base64 of `GoogleService-Info.plist`. The Dart Firebase options identify the iOS app. The native file stays gitignored and is written only when this secret exists. |

## Before the first green run

1. In App Store Connect, create the app once with bundle id `com.gyraapp.game` if it does not exist yet. Apple does not allow creating the app record through the API.
2. In Certificates, Identifiers & Profiles, the explicit App ID `com.gyraapp.game` is registered by the first TestFlight build if it is missing. The first archive then creates the distribution profile.
3. App Store Connect → Business → Agreements, Tax, and Banking: the Paid Applications agreement is active. TestFlight refuses uploads without it, including for a free app.
4. Accept any pending Apple Developer Program license on the account. A pending license makes `xcodebuild` stop.
5. Add the three API secrets, then follow **Distribution certificate** once. Until the `.p12` secrets exist, TestFlight stops before the archive.

## Distribution certificate

Run this once. A second run is refused when `IOS_DISTRIBUTION_P12` is already set, so the account does not collect extra distribution certificates.

1. Create the secret `IOS_DISTRIBUTION_P12_PASSWORD` with a long password you keep. Do not put that password in an issue, a pull request, or a shell command that is saved in history.
2. Actions → **iOS signing bootstrap** → **Run workflow**. It uses the API key to create one Apple Distribution certificate. The log does not print the key or the password.
3. Download the artifact `distribution-p12-encrypted`. It is `distribution.p12.enc`, kept for one day. The file is useless without the password.
4. On your Mac, decrypt it and store the certificate as a secret. The password is read from the environment, not from the command arguments:

```bash
read -s IOS_DISTRIBUTION_P12_PASSWORD
export IOS_DISTRIBUTION_P12_PASSWORD
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in distribution.p12.enc -out distribution.p12 \
  -pass env:IOS_DISTRIBUTION_P12_PASSWORD
base64 -i distribution.p12 | gh secret set IOS_DISTRIBUTION_P12 --repo AdriPardo/gyra
rm -P distribution.p12 distribution.p12.enc
unset IOS_DISTRIBUTION_P12_PASSWORD
```

5. Delete the artifact in the Actions run.
6. Run **iOS TestFlight** again.

Each later archive imports that same certificate into a temporary keychain and asks Apple only for the App Store profile named `GYRA App Store`. `fastlane match` is not used: it would need a second private git repository and a token that can push to it. The profile does not have to be stored. Only the distribution private key does, and Apple will not issue that key again.

The Xcode project on a local Mac stays on automatic signing. CI switches the Release configuration to manual after `flutter build ios --config-only`, and that change is not committed.

`ITSAppUsesNonExemptEncryption` is already `false` in `ios/Runner/Info.plist`. The upload sends the same answer, so the export-compliance question does not wait for a manual reply.

## Trigger

- Push to `master`.
- Actions → **iOS TestFlight** → **Run workflow**.

A run that is already archiving is left alone. A second run waits, then picks a higher build number.

The upload uses `skip_waiting_for_build_processing`, so the job finishes when Apple has the IPA. Processing on Apple's side takes longer. The build shows up in TestFlight after that, often within half an hour.

## Install a build

Internal testing does not need a separate beta review.

1. Wait for the processing email, or open the app in App Store Connect → TestFlight.
2. The **App Store Connect Users** group receives every internal build. The Account Holder can install it with the TestFlight app on an iPhone signed in with that Apple ID.
3. To add another person: Users and Access → invite them with any role (Developer, Marketing, Customer Support, App Manager, or Admin). After they accept, they are internal testers and can install the build. They do not need a certificate or Xcode.

External testers and a public link need Beta App Review. This workflow does not submit the build for that review.

## Store listing

The listing lives in `fastlane/metadata` (Spanish `es-ES` is the copy to treat as primary, plus `en-US`). It does not submit the app for review.

| Item | Value |
|---|---|
| Name | GYRA: Gira el aro / GYRA: Spin the Ring |
| Subtitle | `Gira el aro. Atrapa el color.` / `Spin the ring, catch the color` |
| Category | Games (`GAMES`), subcategories Puzzle (`GAMES_PUZZLE`) and Casual (`GAMES_CASUAL`) |
| Age rating | `fastlane/metadata/rating.json` answers none to every content question and marks advertising, because the game shows ads |
| Copyright | 2026 Adrián Pardo Moreno |
| Price | Free, set by hand in App Store Connect. The lane does not send a price or a country list |
| Screenshots | `fastlane/screenshots/<locale>/`, 6.9-inch iPhone 1320×2868 (`iphone69_*`) and 13-inch iPad 2064×2752 (`ipad13_*`) |

The store name is not the bare word GYRA, in case that name is already taken. The name on the home screen stays GYRA.

The six shots are the menu, a late round with three spokes, the splash, achievements, the shop, and daily plus weekly missions. None of them show an ad or a real-money purchase. The es-ES set uses the Spanish UI. The en-US set uses the English UI. Apple scales a 6.9-inch set to the smaller iPhone sizes, so there is no separate 6.5-inch set. The app runs on iPad too, so App Store Connect also needs the 13-inch iPad set; it is captured on a 1032×1376 iPad screen, where `TabletFrame` scales the phone layouts up.

Privacy and support are live at the URLs below (see `docs/puesta-en-marcha.md`, step 6).

- Privacy: `https://gyra-game.pages.dev/privacy/`
- Support: `https://gyra-game.pages.dev/support/`

Those URLs are in `privacy_url.txt` and `support_url.txt` for `es-ES` and `en-US`. There is no marketing URL. The upload lane still requires the workflow inputs and rejects a placeholder host. Pass the same two URLs when you start **iOS metadata**.

The pages in the repo are `docs/privacy/index.html` and `docs/support/index.html`.

The metadata lane does not upload review contact or review notes. Apple rejects a review detail that has notes and no `contactFirstName`, and the contact does not belong in the repo. Before you submit, fill the contact and paste these notes in App Store Connect:

```text
No demo account is required. GYRA is a portrait arcade game that works offline. Signing in (Google or Apple) is optional and only used to keep progress and join rankings. The game shows Google AdMob ads (optional reward videos and occasional interstitials between rounds) and has optional in-app purchases (coins, bundles, Remove ads).

How to review: open the app, tap Play, and tap the right or left side of the screen to turn the ring so each falling ball lands on the segment of its own color. A ball on another color costs a life. Coins buy cosmetic looks and boosters.

No se necesita una cuenta de demostración. GYRA es un juego arcade vertical que funciona sin conexión. Iniciar sesión (Google o Apple) es opcional y solo sirve para guardar el progreso y entrar en los rankings. El juego muestra anuncios de Google AdMob (vídeos opcionales con recompensa y, de vez en cuando, uno entre rondas) y tiene compras opcionales (monedas, packs, Quitar anuncios).

Para revisar: abre la app, toca Jugar y toca a la derecha o a la izquierda de la pantalla para girar el aro, de modo que cada bola caiga en el segmento de su color. Una bola en otro color cuesta una vida. Las monedas compran estilos y potenciadores.
```

Regenerate screenshots from the repo root:

```bash
STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart
```

`flutter test` without that variable does not rewrite the images.

## Upload metadata

Workflow: `.github/workflows/ios-metadata.yml`. It runs only when you start it (Actions → **iOS metadata** → **Run workflow**). It calls `fastlane metadata`, which runs deliver with `skip_binary_upload`, `submit_for_review: false`, and `automatic_release: false`. If `ios/fastlane/submit_build.txt` exists and holds a build number, the lane instead waits for that build to finish processing, selects it, and sends the version to App Review (`submit_for_review: true`, release stays manual). Delete the file after a submission so later runs do not resubmit.

Inputs:

Inputs are prefilled, so Run workflow is enough:

- `privacy_policy_url` — `https://gyra-game.pages.dev/privacy/`
- `support_url` — `https://gyra-game.pages.dev/support/`

Same three API secrets as TestFlight. The key still needs the **Admin** role.

In App Store Connect, set the primary language to Spanish (Spain) if it is not already.

## App Privacy questionnaire

`ios/Runner/PrivacyInfo.xcprivacy` declares the data the game itself handles:

- User ID, email, name, and gameplay content, linked to the player, for app functionality (rankings, leagues, optional sign-in)
- Product interaction and device ID, not linked, for analytics
- The required-reason API is file timestamp (`C617.1`), for the local save file

AdMob also collects advertising identifiers and ad interactions. In App Store Connect → App Privacy, declare those third-party advertising types as described in `docs/admob-setup.md`. Do **not** answer “Data Not Collected”.

## Production checklist

Already done in the project:

- Export compliance: `ITSAppUsesNonExemptEncryption` is false, and the TestFlight upload sends the same answer
- Age rating answers mark advertising and otherwise “none”
- Screenshots and listing copy for es-ES and en-US
- Automatic signing for team `2Q5F3SY9XM`
- Bundle id `com.gyraapp.game`

Still yours:

1. Create the App Store Connect app, then run **iOS metadata** with the live privacy and support URLs above after `docs/` is published.
2. In App Store Connect, set the price to Free and choose the countries. The metadata lane does not send a price or a territory list. Confirm the Paid Applications agreement is active.
3. When you are ready to submit for review, check the content-rights box (the icon and the tones in this repo are the ones shipped), enter the review contact, paste the notes above, and submit from App Store Connect. Neither workflow submits for you.
4. Bump `pubspec.yaml` when the version customers see should change (`1.0.0+1` → `1.1.0+1`). The `+` number is not the TestFlight build number; CI replaces the build number. Also set `MARKETING_VERSION` in `ios/fastlane/Fastfile` to the same marketing version.
5. Google Play uses `.github/workflows/android-play.yml` and `docs/play-release.md`.

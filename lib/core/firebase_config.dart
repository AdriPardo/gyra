import 'package:firebase_core/firebase_core.dart';

/// Keys of the Firebase project, one app per platform.
///
/// Empty means "not configured": the game does not start Firebase and sends
/// nothing. Fill each block from the files the Firebase console gives:
///
/// * iOS, `GoogleService-Info.plist`: `API_KEY`, `GOOGLE_APP_ID`,
///   `GCM_SENDER_ID`, `PROJECT_ID`.
/// * Android, `google-services.json`: `client[0].api_key[0].current_key`,
///   `client[0].client_info.mobilesdk_app_id`, `project_info.project_number`,
///   `project_info.project_id`.
///
/// These values identify the app to Firebase. They are not secrets, and the
/// native config files are not needed because the options are passed here.
abstract final class FirebaseConfig {
  static const FirebaseKeys ios = FirebaseKeys(
    apiKey: 'AIzaSyBu33NIIY1qHsKa8Ndxkw2neOdUpaiGHWU',
    appId: '1:407316998232:ios:2fc4087334166bc8ad022d',
    messagingSenderId: '407316998232',
    projectId: 'gyra-game',
    storageBucket: 'gyra-game.firebasestorage.app',
    iosBundleId: 'com.gyraapp.game',
  );

  static const FirebaseKeys android = FirebaseKeys(
    apiKey: 'AIzaSyBkwloo7gdmhlABglAfdYBt52YAFYDued8',
    appId: '1:407316998232:android:c8d681ffa58b6ed4ad022d',
    messagingSenderId: '407316998232',
    projectId: 'gyra-game',
    storageBucket: 'gyra-game.firebasestorage.app',
  );

  /// Cloud Functions region. Must match `REGION` in backend/functions.
  static const String functionsRegion = 'europe-west1';

  /// iOS OAuth client: `CLIENT_ID` in the `GoogleService-Info.plist` that the
  /// console gives after turning on Google sign-in. Its `REVERSED_CLIENT_ID`
  /// must also be a URL scheme in ios/Runner/Info.plist, or Google sign-in
  /// crashes, so the button stays hidden on iOS until both are in.
  static const String googleIosClientId = '';

  /// Web OAuth client (Authentication → Sign-in method → Google → Web SDK
  /// configuration → Web client ID). Android needs it to get an ID token.
  static const String googleWebClientId = '';

  /// Sign in with Apple on iOS. The Runner entitlement and the App Store
  /// profile must include com.apple.developer.applesignin.
  static const bool appleSignInReady = false;

  /// Apple on Android uses the Services ID `com.gyraapp.game.signin` through
  /// Firebase's web handler. The iOS app still signs in natively; Firebase
  /// accepts that token because the provider lists bundle id `com.gyraapp.game`.
  static const bool appleSignInAndroidReady = false;
}

class FirebaseKeys {
  const FirebaseKeys({
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    required this.projectId,
    this.storageBucket,
    this.iosBundleId,
  });

  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String? storageBucket;
  final String? iosBundleId;

  bool get isComplete =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  /// Null until every key is filled in.
  FirebaseOptions? get options => isComplete
      ? FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: messagingSenderId,
          projectId: projectId,
          storageBucket: storageBucket,
          iosBundleId: iosBundleId,
        )
      : null;
}

import 'dart:io';

import 'package:flutter/foundation.dart';

/// AdMob ids. Release builds use the real units. Debug and profile builds
/// keep Google's public test units so development never serves real ads.
///
/// While a real unit is missing, a release build shows no ads at all
/// ([ready] is false), so a store build never serves Google's test ads.
/// The app ids in ios/Runner/Info.plist and
/// android/app/src/main/AndroidManifest.xml must be replaced with the real
/// ones at the same time. See docs/admob-setup.md.
abstract final class AdConfig {
  // Production ad units. Used only in release builds.
  static const String _androidInterstitial = '';
  static const String _androidRewarded = '';
  static const String _iosInterstitial = '';
  static const String _iosRewarded = '';

  // Google's public test units. Safe to load as often as you like.
  static const String testAndroidInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String testAndroidRewarded =
      'ca-app-pub-3940256099942544/5224354917';
  static const String testIosInterstitial =
      'ca-app-pub-3940256099942544/4411468910';
  static const String testIosRewarded =
      'ca-app-pub-3940256099942544/1712485313';

  static bool get _ios => Platform.isIOS;

  static bool get _useRealUnits => kReleaseMode;

  static String get interstitialUnit => _ios
      ? _pick(_iosInterstitial, testIosInterstitial)
      : _pick(_androidInterstitial, testAndroidInterstitial);

  static String get rewardedUnit => _ios
      ? _pick(_iosRewarded, testIosRewarded)
      : _pick(_androidRewarded, testAndroidRewarded);

  /// Whether ads may run: always in debug and profile (test units), and in
  /// release only once both real units for this platform are filled in.
  static bool get ready => !_useRealUnits || hasProductionUnits;

  /// Both real units for the current platform are filled in.
  static bool get hasProductionUnits => _ios
      ? _iosInterstitial.isNotEmpty && _iosRewarded.isNotEmpty
      : _androidInterstitial.isNotEmpty && _androidRewarded.isNotEmpty;

  /// True in debug and profile, or when a production id is still missing.
  static bool get usingTestUnits =>
      !_useRealUnits ||
      (_ios
          ? _iosInterstitial.isEmpty || _iosRewarded.isEmpty
          : _androidInterstitial.isEmpty || _androidRewarded.isEmpty);

  static String _pick(String real, String test) =>
      _useRealUnits && real.isNotEmpty ? real : test;
}

import 'package:gyra/core/ad_config.dart';

/// Switches for a store build. Change a value here to bring a feature back.
///
/// [ads] covers AdMob: rewarded buttons on the results screen, interstitials
/// between rounds, and the ads privacy entry in settings. Ads only run on
/// Android and iOS, and only after the consent flow (UMP, then ATT on iOS).
/// A release build without the real AdMob units in [AdConfig] keeps ads off
/// (no test ads, no consent form, no remove-ads product) until they are set.
///
/// [realMoney] shows the real-money shop (coin packs, bundles, remove-ads)
/// and "Restore purchases". Products appear only once the App Store or
/// Google Play returns a price for them, so a build without products set up
/// in the stores shows nothing. Remove-ads is listed only while [ads] is on.
///
/// A build without store prices hides the paid section.
abstract final class ReleaseFlags {
  static bool get ads => _ads && AdConfig.ready;

  static const bool _ads = true;

  static bool get realMoney => _realMoney;

  static const bool _realMoney = true;
}

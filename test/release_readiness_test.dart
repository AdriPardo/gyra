import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gyra/core/product_info.dart';
import 'package:gyra/services/catalog.dart';

/// Store identifiers, consent keys, tablet flags, and leftover sister-game
/// ids. These checks stay in `flutter test` so a later copy-paste cannot
/// ship the wrong listing.
void main() {
  test('bundle id, package name, and display name stay GYRA', () {
    expect(ProductInfo.applicationId, 'com.gyraapp.game');
    expect(ProductInfo.name, 'GYRA');
    expect(StoreProduct.storeIdPrefix, 'com.gyraapp.game.');

    final String gradle = File('android/app/build.gradle.kts')
        .readAsStringSync();
    expect(gradle, contains('applicationId = "com.gyraapp.game"'));
    expect(gradle, contains('namespace = "com.gyraapp.game"'));

    final String manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:label="GYRA"'));
    expect(manifest, contains('android:appCategory="game"'));
    expect(manifest, contains('ca-app-pub-1413290666024098~4463821040'));
    expect(manifest, isNot(contains('ca-app-pub-3940256099942544~3347511713')));

    final String plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<string>GYRA</string>'));
    expect(plist, contains('NSUserTrackingUsageDescription'));
    expect(plist, contains('GADApplicationIdentifier'));
    expect(plist, contains('ca-app-pub-1413290666024098~4051711324'));
    expect(plist, isNot(contains('ca-app-pub-3940256099942544~1458002511')));
    expect(plist, contains('SKAdNetworkItems'));
    expect(plist, contains('cstr6suwn9.skadnetwork'));
    expect(plist, contains('UIRequiresFullScreen'));

    final String pbx = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(pbx, contains('PRODUCT_BUNDLE_IDENTIFIER = com.gyraapp.game;'));
    expect(pbx, contains('TARGETED_DEVICE_FAMILY = "1,2";'));
  });

  test('store listing, privacy pages, and App Check defaults are honest', () {
    expect(
      File('fastlane/metadata/es-ES/name.txt').readAsStringSync().trim(),
      'GYRA: Gira el aro',
    );
    expect(
      File('fastlane/metadata/en-US/name.txt').readAsStringSync().trim(),
      'GYRA: Spin the Ring',
    );
    expect(
      File('android/fastlane/metadata/android/es-ES/title.txt')
          .readAsStringSync()
          .trim(),
      'GYRA: Gira el aro',
    );
    expect(
      File('fastlane/metadata/rating.json').readAsStringSync(),
      contains('"advertising": true'),
    );

    final String privacy = File('PRIVACY.md').readAsStringSync();
    expect(privacy, isNot(contains('The game does not ask for an account.')));
    expect(privacy, isNot(contains('We do not collect personal data')));
    expect(privacy, contains('Firebase'));
    expect(privacy, contains('AdMob'));

    final String html = File('docs/privacy/index.html').readAsStringSync();
    expect(html, contains('bolas atrapadas'));
    expect(html, contains('balls caught'));
    expect(html, isNot(contains('objetos clasificados')));
    expect(html, isNot(contains('objects sorted')));

    final String appAds = File('docs/app-ads.txt').readAsStringSync();
    expect(
      appAds.trim(),
      'google.com, pub-1413290666024098, DIRECT, f08c47fec0942fa0',
    );
    expect(appAds, isNot(contains('pub-XXXXXXXXXXXXXXXX')));

    expect(
      File('fastlane/metadata/en-US/privacy_url.txt').readAsStringSync().trim(),
      'https://gyra-game.pages.dev/privacy/',
    );
    expect(
      File('fastlane/metadata/en-US/support_url.txt').readAsStringSync().trim(),
      'https://gyra-game.pages.dev/support/',
    );
    expect(
      File('docs/privacy/index.html').readAsStringSync(),
      contains('https://gyra-game.pages.dev/delete-account/'),
    );

    final String firebase = File('lib/core/firebase_config.dart')
        .readAsStringSync();
    expect(firebase, contains("projectId: 'gyra-game'"));
    expect(
      firebase,
      contains("storageBucket: 'gyra-game.firebasestorage.app'"),
    );
    expect(firebase, contains('1:407316998232:android:c8d681ffa58b6ed4ad022d'));
    expect(firebase, contains('1:407316998232:ios:2fc4087334166bc8ad022d'));
    expect(firebase, isNot(contains('tangle-75a6f')));

    final String ads = File('lib/core/ad_config.dart').readAsStringSync();
    expect(ads, contains('ca-app-pub-1413290666024098/1429417418'));
    expect(ads, contains('ca-app-pub-1413290666024098/1182005400'));
    expect(ads, contains('ca-app-pub-1413290666024098/2742499085'));
    expect(ads, contains('ca-app-pub-1413290666024098/1349526365'));
    expect(ads, contains('ca-app-pub-3940256099942544/1033173712'));

    final String functions = File('backend/functions/src/index.ts')
        .readAsStringSync();
    expect(
      functions,
      contains("defineBoolean('ENFORCE_APP_CHECK', { default: false })"),
    );
  });

  test('screenshots and Play graphics are in both store locales', () {
    const List<String> apple = <String>[
      'iphone69_01_menu.png',
      'iphone69_02_play.png',
      'iphone69_03_splash.png',
      'iphone69_04_achievements.png',
      'iphone69_05_shop.png',
      'iphone69_06_missions.png',
      'ipad13_01_menu.png',
      'ipad13_02_play.png',
      'ipad13_03_splash.png',
      'ipad13_04_achievements.png',
      'ipad13_05_shop.png',
      'ipad13_06_missions.png',
    ];
    const List<String> playFolders = <String>[
      'phoneScreenshots',
      'sevenInchScreenshots',
      'tenInchScreenshots',
    ];
    const List<String> playShots = <String>[
      '01_menu.png',
      '02_play.png',
      '03_splash.png',
      '04_achievements.png',
      '05_shop.png',
      '06_missions.png',
    ];

    for (final String locale in <String>['es-ES', 'en-US']) {
      for (final String name in apple) {
        expect(
          File('fastlane/screenshots/$locale/$name').existsSync(),
          isTrue,
          reason: 'missing fastlane/screenshots/$locale/$name',
        );
      }
      expect(
        File('android/fastlane/metadata/android/$locale/images/icon.png')
            .existsSync(),
        isTrue,
      );
      expect(
        File(
          'android/fastlane/metadata/android/$locale/images/featureGraphic.png',
        ).existsSync(),
        isTrue,
      );
      for (final String folder in playFolders) {
        for (final String name in playShots) {
          expect(
            File(
              'android/fastlane/metadata/android/$locale/images/$folder/$name',
            ).existsSync(),
            isTrue,
            reason:
                'missing android/fastlane/metadata/android/$locale/images/$folder/$name',
          );
        }
      }
    }

    expect(
      File(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
      ).existsSync(),
      isTrue,
    );
    expect(File('assets/branding/app_icon.png').existsSync(), isTrue);
    expect(
      File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml')
          .existsSync(),
      isTrue,
    );
  });

  test('repo text does not keep sister-game store identifiers', () {
    const List<String> roots = <String>[
      'lib',
      'android',
      'ios',
      'fastlane',
      'docs',
      'backend',
      '.github',
      'Documentation',
    ];
    final List<String> files = <String>[
      'README.md',
      'PRIVACY.md',
      'pubspec.yaml',
    ];
    for (final String root in roots) {
      files.addAll(
        Directory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .map((File file) => file.path)
            .where(_isTextPath),
      );
    }

    final RegExp leftover = RegExp(
      r'com\.tangleapp|tangle-75a6f|'
      r'ca-app-pub-1413290666024098~8478918836|'
      r'ca-app-pub-1413290666024098~5321051267|'
      r'ca-app-pub-1413290666024098/1701757490|'
      r'ca-app-pub-1413290666024098/2550758558|'
      r'ca-app-pub-1413290666024098/3226592159|'
      r'ca-app-pub-1413290666024098/4419420174|'
      r'\bTANGLE\b|\bTangle\b',
    );
    for (final String path in files) {
      final String text = File(path).readAsStringSync();
      expect(
        leftover.hasMatch(text),
        isFalse,
        reason: '$path still names a sister-game identifier',
      );
    }
  });
}

bool _isTextPath(String path) {
  const List<String> skip = <String>[
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.jar',
    '.aar',
    '.so',
    '.bin',
  ];
  return skip.every((String suffix) => !path.endsWith(suffix));
}

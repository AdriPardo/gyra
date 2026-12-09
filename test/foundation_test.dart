import 'package:flutter_test/flutter_test.dart';
import 'package:gyra/core/product_info.dart';
import 'package:gyra/core/release_flags.dart';
import 'package:gyra/core/route_names.dart';
import 'package:gyra/rules/round_config.dart';


void main() {
  test('product identity matches the specification', () {
    expect(ProductInfo.name, 'GYRA');
    expect(ProductInfo.tagline, 'A simple game. One more round.');
    expect(ProductInfo.saveVersion, 4);
    expect(ProductInfo.companyName, 'Gyra');
    expect(ProductInfo.applicationId, 'com.gyraapp.game');
  });

  test('ads and real money are on', () {
    expect(ReleaseFlags.ads, isTrue);
    expect(
      ReleaseFlags.realMoney,
      isTrue,
      reason: 'The shop hides store products until the store prices them.',
    );
  });

  test('reference layout is a portrait 1080 by 1920 frame', () {
    expect(ProductInfo.referenceWidth, 1080);
    expect(ProductInfo.referenceHeight, 1920);
    expect(
      ProductInfo.referenceHeight,
      greaterThan(ProductInfo.referenceWidth),
    );
    expect(ProductInfo.targetFrameRate, 60);
  });

  test('route names cover bootstrap, main menu, and gameplay', () {
    expect(RouteNames.bootstrap, '/');
    expect(RouteNames.mainMenu, '/menu');
    expect(RouteNames.gameplay, '/play');
    expect(<String>{
      RouteNames.bootstrap,
      RouteNames.mainMenu,
      RouteNames.gameplay,
    }, hasLength(3));
  });

  test('phase 1 round scores 10 and starts with 3 lives', () {
    const RoundConfig config = RoundConfig();
    expect(config.pointsPerCorrect, 10);
    expect(config.startingLives, 3);
    expect(config.fallSpeed, greaterThan(0));
    expect(config.spawnInterval, greaterThan(0));
  });
}

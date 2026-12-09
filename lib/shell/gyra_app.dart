import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:gyra/core/product_info.dart';
import 'package:gyra/core/route_names.dart';
import 'package:gyra/services/gyra_services.dart';
import 'package:gyra/shell/bootstrap_screen.dart';
import 'package:gyra/shell/account_card.dart';
import 'package:gyra/shell/challenges_screen.dart';
import 'package:gyra/shell/collection_screen.dart';
import 'package:gyra/shell/gameplay_screen.dart';
import 'package:gyra/shell/main_menu_screen.dart';
import 'package:gyra/shell/missions_screen.dart';
import 'package:gyra/shell/rankings_screen.dart';
import 'package:gyra/shell/settings_screen.dart';
import 'package:gyra/shell/shop_screen.dart';
import 'package:gyra/shell/strings.dart';
import 'package:gyra/shell/tablet_frame.dart';
import 'package:gyra/shell/gyra_scope.dart';
import 'package:gyra/shell/gyra_theme.dart';

/// Root widget. Bootstrap is the initial route.
class GyraApp extends StatefulWidget {
  const GyraApp({super.key, this.services, this.theme, this.locale});

  /// When set, the app uses this graph instead of opening a platform save.
  final GyraServices? services;

  /// Store screenshots pass a theme whose font is loaded in the test binding.
  final ThemeData? theme;

  /// Forces a language. Null follows the device.
  final Locale? locale;

  @override
  State<GyraApp> createState() => _GyraAppState();
}

class _GyraAppState extends State<GyraApp> {
  late final GyraServices _services = widget.services ?? GyraServices();
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  late final _TopRoute _topRoute = _TopRoute(_openNotificationRoute);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _services.saveConflict.addListener(_askAboutSave);
    _services.openRoute.addListener(_openNotificationRoute);
    _lifecycle = AppLifecycleListener(
      onPause: () => unawaited(_services.appPaused()),
      onResume: () => unawaited(_services.appResumed()),
    );
    if (widget.services == null) {
      unawaited(_services.attachPlatformSave());
    }
  }

  @override
  void dispose() {
    _services.saveConflict.removeListener(_askAboutSave);
    _services.openRoute.removeListener(_openNotificationRoute);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Opens the screen a tapped notification points at, once the menu is up.
  void _openNotificationRoute() {
    final String? wanted = _services.openRoute.value;
    final String? top = _topRoute.name;
    if (wanted == null || top == null || top == RouteNames.bootstrap) {
      return;
    }
    _services.openRoute.value = null;
    final String? name = switch (wanted) {
      'rankings' => RouteNames.rankings,
      'missions' => RouteNames.missions,
      _ => null,
    };
    if (name == null || name == top) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_navigator.currentState?.pushNamed(name));
    });
  }

  void _askAboutSave() {
    final BuildContext? context = _navigator.currentContext;
    if (_services.saveConflict.value != null && context != null) {
      unawaited(showSaveConflictDialog(context, _services));
    }
  }

  @override
  Widget build(BuildContext context) {
    _services.reminderCopy = Strings.forLocale(
      widget.locale ?? WidgetsBinding.instance.platformDispatcher.locale,
    );
    return GyraScope(
      services: _services,
      child: MaterialApp(
        navigatorKey: _navigator,
        navigatorObservers: <NavigatorObserver>[_topRoute],
        title: ProductInfo.name,
        debugShowCheckedModeBanner: false,
        theme: widget.theme ?? gyraTheme(),
        locale: widget.locale,
        supportedLocales: Strings.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<Object>>[
          FallbackMaterialLocalizationsDelegate(),
          FallbackWidgetsLocalizationsDelegate(),
          FallbackCupertinoLocalizationsDelegate(),
        ],
        // Large system text still applies, up to the size the chunky
        // layouts can hold without clipping buttons or the HUD. Tablets
        // get the phone layouts scaled up to fill the screen.
        builder: (BuildContext context, Widget? child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: media.textScaler.clamp(
                minScaleFactor: 1,
                maxScaleFactor: 1.3,
              ),
            ),
            child: TabletFrame(child: child!),
          );
        },
        initialRoute: RouteNames.bootstrap,
        routes: <String, WidgetBuilder>{
          RouteNames.bootstrap: (BuildContext context) =>
              const BootstrapScreen(),
          RouteNames.mainMenu: (BuildContext context) => const MainMenuScreen(),
          RouteNames.gameplay: (BuildContext context) => const GameplayScreen(),
          RouteNames.challenges: (BuildContext context) =>
              const ChallengesScreen(),
          RouteNames.shop: (BuildContext context) => const ShopScreen(),
          RouteNames.collection: (BuildContext context) =>
              const CollectionScreen(),
          RouteNames.settings: (BuildContext context) => const SettingsScreen(),
          RouteNames.missions: (BuildContext context) => const MissionsScreen(),
          RouteNames.rankings: (BuildContext context) => const RankingsScreen(),
        },
      ),
    );
  }
}

/// Remembers the name of the route on top, and calls [onChange] when it moves.
class _TopRoute extends NavigatorObserver {
  _TopRoute(this.onChange);

  final VoidCallback onChange;
  String? name;

  void _set(Route<dynamic>? route) {
    name = route?.settings.name;
    onChange();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _set(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(previousRoute);
}

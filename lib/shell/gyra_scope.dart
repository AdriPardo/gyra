import 'package:flutter/widgets.dart';

import 'package:gyra/progression/player_progress.dart';
import 'package:gyra/services/gyra_services.dart';

/// Provides the save, audio, and seams to every route.
class GyraScope extends InheritedNotifier<PlayerProgress> {
  GyraScope({required this.services, required super.child, super.key})
    : super(notifier: services.progress);

  final GyraServices services;

  static GyraServices of(BuildContext context) {
    final GyraScope? scope = context
        .dependOnInheritedWidgetOfExactType<GyraScope>();
    assert(scope != null, 'GyraScope is missing above this widget');
    return scope!.services;
  }

  static GyraServices? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<GyraScope>()?.services;
  }

  /// Subscribes when the scope is present, and returns null when it is not.
  static GyraServices? watch(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<GyraScope>()?.services;
  }
}

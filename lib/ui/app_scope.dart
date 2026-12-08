import 'package:flutter/widgets.dart';

import '../data/fleet_store.dart';
import '../data/photos.dart';

/// Hands the log and the camera down the widget tree and rebuilds the screens
/// above them when the log changes. One [InheritedNotifier] instead of a
/// state-management package: there is exactly one piece of shared state.
class FleetScope extends InheritedNotifier<FleetStore> {
  const FleetScope({
    required FleetStore super.notifier,
    required this.photos,
    required super.child,
    super.key,
  });

  final PhotoSource photos;

  static FleetStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<FleetScope>()
        ?.notifier;
    assert(store != null, 'No FleetScope above this widget');
    return store!;
  }

  /// For callbacks that only need to act, not rebuild.
  static FleetStore read(BuildContext context) => _scope(context).notifier!;

  static PhotoSource photosOf(BuildContext context) => _scope(context).photos;

  static FleetScope _scope(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<FleetScope>();
    assert(scope != null, 'No FleetScope above this widget');
    return scope!;
  }
}

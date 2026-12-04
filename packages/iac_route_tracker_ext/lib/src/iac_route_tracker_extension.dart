import 'package:flutter/material.dart';
import 'package:in_app_console/in_app_console.dart';

import 'iac_route_tracker_navigation_observer.dart';
import 'iac_route_tracker_widget.dart';

/// An [InAppConsoleExtension] that displays the current navigation state,
/// including the current and previous deep link and the full route stack.
///
/// Pass the same [IacRouteTrackerNavigationObserver] instance to both
/// [MaterialApp.navigatorObservers] and to this extension so they share state.
///
/// Example:
/// ```dart
/// final routeTracker = IacRouteTrackerNavigationObserver();
///
/// // In your app widget:
/// MaterialApp(
///   navigatorObservers: [routeTracker],
///   ...
/// );
///
/// // When setting up the console:
/// InAppConsole.instance.registerExtension(
///   IacRouteTrackerExtension(observer: routeTracker),
/// );
/// ```
class IacRouteTrackerExtension extends InAppConsoleExtension {
  IacRouteTrackerExtension({required this.observer});

  final IacRouteTrackerNavigationObserver observer;

  @override
  String get id => 'iac_route_tracker_ext';

  @override
  String get name => 'Route Tracker';

  @override
  String get version => '2.2.0';

  @override
  String get description => 'Track app navigation routes and deep links';

  @override
  Widget get icon => const Icon(Icons.route, color: Colors.black);

  @override
  void onInit(InAppConsoleExtensionContext extensionContext) {}

  @override
  void onDispose() {}

  /// Shares the current route, the live route stack (bottom to top) and the
  /// navigation history (oldest first).
  ///
  /// Route payloads that are not `String`, `num` or `bool` are converted via
  /// `toString()`.
  @override
  Future<Map<String, dynamic>> captureData() async {
    final stack = observer.routeStack;
    return {
      'current_route': stack.isEmpty ? null : stack.last.routeName,
      'route_stack': stack
          .map((entry) => {
                'name': entry.routeName,
                if (entry.payload != null)
                  'payload': _encodablePayload(entry.payload),
              })
          .toList(),
      'route_history': observer.routeHistory
          .map((entry) => {
                'action': entry.isPush ? 'push' : 'pop',
                'name': entry.routeName,
                'timestamp': entry.timestamp.toIso8601String(),
                if (entry.payload != null)
                  'payload': _encodablePayload(entry.payload),
              })
          .toList(),
    };
  }

  static Object? _encodablePayload(Object? payload) =>
      payload is String || payload is num || payload is bool
          ? payload
          : payload.toString();

  @override
  Widget buildWidget(BuildContext context) {
    return IacRouteTrackerWidget(observer: observer);
  }
}

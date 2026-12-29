import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_route_tracker_ext/iac_route_tracker_ext.dart';

MaterialPageRoute<void> _route(String name, {Object? arguments}) =>
    MaterialPageRoute<void>(
      settings: RouteSettings(name: name, arguments: arguments),
      builder: (_) => const SizedBox(),
    );

void main() {
  group('GIVEN an IacRouteTrackerExtension', () {
    late IacRouteTrackerNavigationObserver observer;
    late IacRouteTrackerExtension extension;

    setUp(() {
      observer = IacRouteTrackerNavigationObserver();
      extension = IacRouteTrackerExtension(observer: observer);
    });

    tearDown(() {
      observer.dispose();
    });

    test(
        'WHEN no route has been tracked THEN captureData returns an empty stack and history',
        () async {
      // Act
      final data = await extension.captureData();

      // Assert
      expect(data, {
        'current_route': null,
        'route_stack': <Map<String, dynamic>>[],
        'route_history': <Map<String, dynamic>>[],
      });
    });

    test(
        'WHEN routes are pushed and popped THEN captureData returns the current route, stack and history',
        () async {
      // Arrange
      final home = _route('/home');
      final detail = _route('/detail', arguments: 42);
      final settings = _route('/settings');
      observer.didPush(home, null);
      observer.didPush(detail, home);
      observer.didPush(settings, detail);
      observer.didPop(settings, detail);

      // Act
      final data = await extension.captureData();

      // Assert
      expect(data['current_route'], '/detail');
      expect(data['route_stack'], [
        {'name': '/home'},
        {'name': '/detail', 'payload': 42},
      ]);
      final history = data['route_history'] as List;
      expect(
        history.map((e) => '${e['action']} ${e['name']}').toList(),
        ['push /home', 'push /detail', 'push /settings', 'pop /settings'],
      );
      expect(
        DateTime.tryParse(history.first['timestamp'] as String),
        isNotNull,
      );
    });

    test(
        'WHEN a route payload is not a primitive THEN captureData converts it to a string',
        () async {
      // Arrange
      observer.didPush(_route('/user', arguments: {'id': 1}), null);

      // Act
      final data = await extension.captureData();

      // Assert
      expect(data['route_stack'], [
        {'name': '/user', 'payload': '{id: 1}'},
      ]);
    });
  });
}

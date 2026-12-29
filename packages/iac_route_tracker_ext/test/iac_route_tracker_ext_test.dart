import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_route_tracker_ext/iac_route_tracker_ext.dart';

void main() {
  group('GIVEN an IacRouteTrackerNavigationObserver', () {
    late IacRouteTrackerNavigationObserver observer;

    setUp(() {
      observer = IacRouteTrackerNavigationObserver();
    });

    tearDown(() {
      observer.dispose();
    });

    test('WHEN created THEN route stack and history are empty', () {
      expect(observer.routeStack, isEmpty);
      expect(observer.routeHistory, isEmpty);
    });

    test(
        'WHEN a MaterialPageRoute is pushed THEN route is added to stack, history, and stream',
        () async {
      final route = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/home'),
        builder: (_) => const SizedBox(),
      );

      final stackEvents = <List<IacRouteStackEntry>>[];
      final subscription = observer.routeStackStream.listen(stackEvents.add);

      observer.didPush(route, null);

      await Future.delayed(Duration.zero);

      expect(observer.routeStack, hasLength(1));
      expect(observer.routeStack.first.routeName, '/home');
      expect(observer.routeStack.first.payload, isNull);
      expect(observer.routeHistory, hasLength(1));
      expect(observer.routeHistory.first.routeName, '/home');
      expect(observer.routeHistory.first.isPush, isTrue);
      expect(stackEvents, hasLength(1));
      expect(stackEvents.first.map((e) => e.routeName), ['/home']);

      await subscription.cancel();
    });

    test('WHEN a non-MaterialPageRoute is pushed THEN state is unchanged',
        () async {
      final nonPageRoute = _TestNonPageRoute(
        settings: const RouteSettings(name: '/dialog'),
      );

      final stackEvents = <List<IacRouteStackEntry>>[];
      final subscription = observer.routeStackStream.listen(stackEvents.add);

      observer.didPush(nonPageRoute, null);

      await Future.delayed(Duration.zero);

      expect(observer.routeStack, isEmpty);
      expect(observer.routeHistory, isEmpty);
      expect(stackEvents, isEmpty);

      await subscription.cancel();
    });

    test(
        'WHEN two routes are pushed THEN routeStack preserves order and payloads',
        () {
      final home = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/home'),
        builder: (_) => const SizedBox(),
      );
      final detail = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/detail', arguments: 'item-1'),
        builder: (_) => const SizedBox(),
      );

      observer.didPush(home, null);
      observer.didPush(detail, home);

      expect(
        observer.routeStack.map((e) => e.routeName).toList(),
        ['/home', '/detail'],
      );
      expect(observer.routeStack.last.payload, 'item-1');
      expect(observer.routeHistory, hasLength(2));
      expect(observer.routeHistory.last.routeName, '/detail');
      expect(observer.routeHistory.last.isPush, isTrue);
      expect(observer.routeHistory.last.payload, 'item-1');
    });

    test(
        'WHEN a route is popped THEN it is removed from routeStack and recorded in routeHistory',
        () {
      final home = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/home'),
        builder: (_) => const SizedBox(),
      );
      final detail = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/detail'),
        builder: (_) => const SizedBox(),
      );

      observer.didPush(home, null);
      observer.didPush(detail, home);

      expect(observer.routeStack, hasLength(2));

      observer.didPop(detail, home);

      expect(observer.routeStack, hasLength(1));
      expect(observer.routeStack.last.routeName, '/home');
      expect(observer.routeHistory, hasLength(3));
      expect(observer.routeHistory.last.routeName, '/detail');
      expect(observer.routeHistory.last.isPush, isFalse);
    });

    test('WHEN a route with no name or blank name is pushed THEN it is ignored',
        () {
      final unnamed = MaterialPageRoute<void>(
        settings: const RouteSettings(),
        builder: (_) => const SizedBox(),
      );
      final blank = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '   '),
        builder: (_) => const SizedBox(),
      );

      observer.didPush(unnamed, null);
      observer.didPush(blank, unnamed);

      expect(observer.routeStack, isEmpty);
      expect(observer.routeHistory, isEmpty);
    });

    test(
        'WHEN routeStack and routeHistory are accessed THEN they are unmodifiable',
        () {
      final route = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/home'),
        builder: (_) => const SizedBox(),
      );
      observer.didPush(route, null);

      expect(
        () => observer.routeStack.add(
          const IacRouteStackEntry(routeName: '/test'),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => observer.routeHistory.add(
          IacRouteHistoryEntry(
            routeName: '/test',
            isPush: true,
            timestamp: DateTime.now(),
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}

/// A non-PageRoute used to verify the observer ignores non-page routes.
class _TestNonPageRoute extends Fake implements Route<void> {
  _TestNonPageRoute({RouteSettings? settings})
      : _settings = settings ?? const RouteSettings();

  final RouteSettings _settings;

  @override
  RouteSettings get settings => _settings;
}

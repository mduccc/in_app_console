import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_route_tracker_ext/iac_route_tracker_ext.dart';
import 'package:iac_route_tracker_ext/src/iac_route_tracker_widget.dart';

/// Shows [child] on a 393 pt wide screen with text scale 2.0, inside the
/// padding of an extension panel. Flutter fails the test on any overflow.
Future<void> pumpLargeText(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  ));
}

MaterialPageRoute<void> _route(String name, {Object? arguments}) =>
    MaterialPageRoute<void>(
      settings: RouteSettings(name: name, arguments: arguments),
      builder: (_) => const SizedBox(),
    );

void main() {
  group('GIVEN the Route Tracker panel with routes', () {
    testWidgets(
        'WHEN shown with text scale 2.0 on a 393 pt wide screen THEN nothing overflows',
        (tester) async {
      // Arrange
      final observer = IacRouteTrackerNavigationObserver();
      addTearDown(observer.dispose);
      final shop = _route('/shop');
      final product = _route('/shop/product?productId=PRD-042',
          arguments: {'name': 'Wireless Headphones', 'price': 99.99});
      observer.didPush(shop, null);
      observer.didPush(product, shop);

      // Act
      await pumpLargeText(tester, IacRouteTrackerWidget(observer: observer));
      await tester.pump();

      // Assert
      expect(find.text('Route Tracker'), findsOneWidget);
    });
  });
}

import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';
import 'package:iac_route_tracker_ext/iac_route_tracker_ext.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    InAppConsole.kEnableConsole = true;
    MicroFrontendApp.routeTracker = IacRouteTrackerNavigationObserver();
    MicroFrontendApp.networkInspector = IacNetworkInspectorExt();
    MicroFrontendApp.performanceOverlay = IacPerformanceOverlayExtension();
    MicroFrontendApp.authModule = AuthModule();
    MicroFrontendApp.paymentModule = PaymentModule();
    MicroFrontendApp.profileModule = ProfileModule();
    MicroFrontendApp.chatModule = ChatModule();
  });

  testWidgets('Dark/light mode toggle updates app and console theme',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    // Flush startup timer scheduled in HomeScreen.initState.
    await tester.pump(const Duration(milliseconds: 600));

    // Starts in light mode.
    expect(
      Theme.of(tester.element(find.byType(HomeScreen))).brightness,
      equals(Brightness.light),
    );
    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);

    // Toggle to dark mode.
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(HomeScreen))).brightness,
      equals(Brightness.dark),
    );
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);

    // Open console and verify it inherits dark mode.
    await tester.tap(find.text('Console'));
    await tester.pumpAndSettle();

    expect(find.text('In App Console'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('In App Console'))).brightness,
      equals(Brightness.dark),
    );

    // Close console and toggle back to light mode.
    Navigator.of(tester.element(find.text('In App Console'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Switch to light mode'));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(HomeScreen))).brightness,
      equals(Brightness.light),
    );
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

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

class _FakePlatform extends IacPerformanceOverlayExtPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<double?> getCpuUsage() async => 12.5;

  @override
  Future<Map<String, int>?> getMemoryInfo() async =>
      {'usedMem': 320 * 1024 * 1024, 'totalMem': 8 * 1024 * 1024 * 1024};
}

void main() {
  group('GIVEN the Performance Overlay panel', () {
    testWidgets(
        'WHEN shown with text scale 2.0 on a 393 pt wide screen THEN nothing overflows',
        (tester) async {
      // Arrange
      IacPerformanceOverlayExtPlatform.instance = _FakePlatform();
      final extension = IacPerformanceOverlayExtension();

      // Act
      await pumpLargeText(tester, Builder(builder: extension.buildWidget));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      // Assert
      expect(find.byType(Switch), findsOneWidget);
    });
  });
}

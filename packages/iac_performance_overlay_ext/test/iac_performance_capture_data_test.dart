import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_platform_interface.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlatform extends IacPerformanceOverlayExtPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<double?> getCpuUsage() async => 12.5;

  @override
  Future<Map<String, int>?> getMemoryInfo() async =>
      {'usedMem': 200, 'totalMem': 1000};
}

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  List<InAppLoggerData> get history => const [];

  @override
  Stream<InAppLoggerData> get stream => const Stream.empty();

  @override
  List<InAppConsoleExtension> get extensions => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    IacPerformanceOverlayExtPlatform.instance = _FakePlatform();
    SharedPreferences.setMockInitialValues({});
  });

  group('GIVEN IacPerformanceData', () {
    test('WHEN converting to JSON THEN all metrics are included', () {
      // Arrange
      const data = IacPerformanceData(
        fps: 59,
        cpuUsage: 12.5,
        usedMemory: 200,
        totalMemory: 1000,
      );

      // Act
      final json = data.toJson();

      // Assert
      expect(json, {
        'fps': 59.0,
        'cpu_usage_percent': 12.5,
        'used_memory_bytes': 200,
        'total_memory_bytes': 1000,
      });
    });
  });

  group('GIVEN a registered IacPerformanceOverlayExtension', () {
    late IacPerformanceOverlayExtension extension;

    setUp(() {
      extension = IacPerformanceOverlayExtension()
        ..onInit(_FakeExtensionContext());
    });

    tearDown(() => extension.onDispose());

    test('WHEN nothing listens to its metrics THEN it does not sample', () {
      // Assert
      expect(extension.service.isRunning, isFalse);
    });

    test(
        'WHEN the metrics stream gets a listener THEN it samples until the listener cancels',
        () async {
      // Act
      final subscription = extension.service.stream.listen((_) {});

      // Assert
      expect(extension.service.isRunning, isTrue);

      // Act
      await subscription.cancel();

      // Assert
      expect(extension.service.isRunning, isFalse);
    });

    test(
        'WHEN captureData is called while not sampling THEN it takes a new sample and stops again',
        () async {
      // Act
      final data = await extension.captureData();

      // Assert
      expect(data, {
        'fps': isA<double>(),
        'cpu_usage_percent': 12.5,
        'used_memory_bytes': 200,
        'total_memory_bytes': 1000,
        'overlay_visible': false,
      });
      expect(extension.service.isRunning, isFalse);
    });

    test(
        'WHEN the overlay is visible THEN captureData reports overlay_visible true',
        () async {
      // Arrange: not initialised, so no stored preference overrides the value.
      final visibleExtension = IacPerformanceOverlayExtension();
      visibleExtension.overlayVisible.value = true;

      // Act
      final data = await visibleExtension.captureData();

      // Assert
      expect(data['overlay_visible'], isTrue);
      visibleExtension.onDispose();
    });
  });

  group('GIVEN an IacPerformanceOverlayWidget', () {
    testWidgets(
        'WHEN the overlay is shown and hidden THEN sampling starts and stops with it',
        (tester) async {
      // Arrange
      final service = IacPerformanceService();
      final visible = ValueNotifier(false);
      await tester.pumpWidget(MaterialApp(
        home: IacPerformanceOverlayWidget(
          service: service,
          overlayVisible: visible,
          child: const SizedBox(),
        ),
      ));

      // Assert
      expect(service.isRunning, isFalse);

      // Act
      visible.value = true;
      await tester.pump();

      // Assert
      expect(service.isRunning, isTrue);

      // Act
      visible.value = false;
      await tester.pump();

      // Assert
      expect(service.isRunning, isFalse);
      service.dispose();
      visible.dispose();
    });
  });
}

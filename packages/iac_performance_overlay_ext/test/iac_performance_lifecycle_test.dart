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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late IacPerformanceOverlayExtension extension;

  setUp(() async {
    IacPerformanceOverlayExtPlatform.instance = _FakePlatform();
    SharedPreferences.setMockInitialValues({});
    extension = IacPerformanceOverlayExtension()
      ..onInit(_FakeExtensionContext());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await extension.toggleOverlay();
  });

  group('GIVEN a visible IacPerformanceOverlayExtension', () {
    test('WHEN it is unregistered THEN the overlay is hidden', () {
      // Act
      extension.onDispose();

      // Assert
      expect(extension.overlayVisible.value, isFalse);
    });

    test(
        'WHEN it is registered again THEN the overlay preference is restored and can be toggled',
        () async {
      // Arrange
      extension.onDispose();

      // Act
      extension.onInit(_FakeExtensionContext());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final restored = extension.overlayVisible.value;
      await extension.toggleOverlay();
      final data = await extension.captureData();

      // Assert
      expect(restored, isTrue);
      expect(extension.overlayVisible.value, isFalse);
      expect(data['cpu_usage_percent'], 12.5);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';

void main() {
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

  group('GIVEN a new IacPerformanceOverlayExtension', () {
    test(
        'WHEN no sample has been taken THEN captureData returns zero metrics and overlay hidden',
        () async {
      // Arrange
      final extension = IacPerformanceOverlayExtension();

      // Act
      final data = await extension.captureData();

      // Assert
      expect(data, {
        'fps': 0.0,
        'cpu_usage_percent': 0.0,
        'used_memory_bytes': 0,
        'total_memory_bytes': 0,
        'overlay_visible': false,
      });
    });

    test(
        'WHEN the overlay is visible THEN captureData reports overlay_visible true',
        () async {
      // Arrange
      final extension = IacPerformanceOverlayExtension();
      extension.overlayVisible.value = true;

      // Act
      final data = await extension.captureData();

      // Assert
      expect(data['overlay_visible'], isTrue);
    });
  });
}

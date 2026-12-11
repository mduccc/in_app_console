import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  _FakeExtensionContext(this.history);

  final _controller = StreamController<InAppLoggerData>.broadcast();

  @override
  final List<InAppLoggerData> history;

  @override
  Stream<InAppLoggerData> get stream => _controller.stream;

  @override
  List<InAppConsoleExtension> get extensions => const [];
}

InAppLoggerData _log(String message, InAppLoggerType type, {String? label}) =>
    InAppLoggerData(
      message: message,
      timestamp: DateTime(2026, 1, 1, 10),
      type: type,
      label: label,
    );

/// Waits until the extension has loaded [expectedTotal] logs (its history is
/// loaded asynchronously in `onInit`).
Future<void> _waitUntilLoaded(
  LogStatisticsExtension extension,
  int expectedTotal,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while ((await extension.captureData())['total'] != expectedTotal) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for $expectedTotal logs to be loaded');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GIVEN a LogStatisticsExtension initialised with console history', () {
    late LogStatisticsExtension extension;

    setUp(() async {
      extension = LogStatisticsExtension();
      extension.onInit(_FakeExtensionContext([
        _log('User signed in', InAppLoggerType.info, label: 'Auth'),
        _log('Slow response', InAppLoggerType.warning, label: 'Payment'),
        _log('Payment failed', InAppLoggerType.error, label: 'Payment'),
        _log('Payment failed', InAppLoggerType.error, label: 'Payment'),
      ]));
      await _waitUntilLoaded(extension, 4);
    });

    tearDown(() {
      extension.onDispose();
    });

    test('WHEN capturing data THEN counts by type are returned', () async {
      // Act
      final data = await extension.captureData();

      // Assert
      expect(data['total'], 4);
      expect(data['info'], 1);
      expect(data['warning'], 1);
      expect(data['error'], 2);
    });

    test('WHEN capturing data THEN top errors are grouped and sorted by count',
        () async {
      // Act
      final data = await extension.captureData();

      // Assert
      final topErrors = data['top_errors'] as List;
      expect(topErrors.first, {
        'message': 'Payment failed',
        'type': 'error',
        'count': 2,
        'last_seen': DateTime(2026, 1, 1, 10).toIso8601String(),
      });
      expect(topErrors.length, 2);
    });

    test('WHEN capturing data THEN module health is returned per label',
        () async {
      // Act
      final data = await extension.captureData();

      // Assert
      final health = {
        for (final m in data['module_health'] as List) m['label']: m,
      };
      expect(health['Auth'],
          {'label': 'Auth', 'info': 1, 'warning': 0, 'error': 0, 'score': 1.0});
      expect(health['Payment']!['error'], 2);
      expect(health['Payment']!['score'], lessThan(1.0));
    });
  });

  group('GIVEN LogAnalytics.topErrorGroups', () {
    test('WHEN there are more groups than the limit THEN only limit are kept',
        () {
      // Arrange
      final logs = [
        for (var i = 0; i < 5; i++)
          _log('Distinct failure $i ${'x' * i}', InAppLoggerType.error),
      ];

      // Act
      final groups = LogAnalytics.topErrorGroups(
        logs,
        GroupingAlgorithm.fingerprint,
        limit: 3,
      );

      // Assert
      expect(groups.length, 3);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:iac_export_logs_ext/iac_export_logs_ext.dart';
import 'package:in_app_console/in_app_console.dart';

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GIVEN an InAppConsoleExportLogsExtension that was unregistered', () {
    test('WHEN it is registered again THEN onInit succeeds', () {
      // Arrange
      final extension = InAppConsoleExportLogsExtension()
        ..onInit(_FakeExtensionContext())
        ..onDispose();

      // Act & Assert
      expect(() => extension.onInit(_FakeExtensionContext()), returnsNormally);
    });
  });
}

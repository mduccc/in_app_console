import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:in_app_console/src/ui/in_app_console_screen.dart';

/// An error that counts calls to `toString()`; each log item showing it calls
/// it once per build, so a test can count the log items built.
class _CountingError {
  static int calls = 0;

  @override
  String toString() {
    calls++;
    return 'failure';
  }
}

void main() {
  late InAppLogger logger;

  setUp(() {
    InAppConsole.kEnableConsole = true;
    InAppConsole.instance.clearLogs();
  });

  tearDown(() {
    InAppConsole.instance.removeLogger(logger);
    InAppConsole.instance.clearLogs();
  });

  /// Registers a logger inside the test zone, so that its stream is delivered
  /// on `pump()`, and writes [count] logs.
  Future<void> logHistory(WidgetTester tester, int count) async {
    logger = InAppLogger()..setLabel('Screen');
    InAppConsole.instance.addLogger(logger);
    for (var i = 0; i < count; i++) {
      logger.logError(message: 'log #$i', error: _CountingError());
    }
    await tester.pump();
    _CountingError.calls = 0;
  }

  Future<void> openConsole(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: InAppConsoleScreen()));
    await tester.pump();
  }

  group('GIVEN a console history longer than the screen', () {
    testWidgets(
        'WHEN the console screen opens THEN it shows the latest log without building the whole history',
        (tester) async {
      // Arrange
      await logHistory(tester, 2000);

      // Act
      await openConsole(tester);

      // Assert
      expect(find.text('log #1999'), findsOneWidget);
      expect(find.text('log #0'), findsNothing);
      expect(_CountingError.calls, lessThan(100));
    });

    testWidgets(
        'WHEN a log arrives after opening THEN it is placed after the latest log',
        (tester) async {
      // Arrange
      await logHistory(tester, 2000);
      await openConsole(tester);

      // Act
      logger.logInfo('new log');
      await tester.pump();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await tester.pump();

      // Assert
      expect(find.text('new log'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('log #1999')).dy,
        lessThan(tester.getTopLeft(find.text('new log')).dy),
      );
    });

    testWidgets('WHEN scrolled to the top THEN the oldest log is shown',
        (tester) async {
      // Arrange
      await logHistory(tester, 2000);
      await openConsole(tester);

      // Act
      for (var i = 0; i < 400 && find.text('log #0').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
        await tester.pump();
      }

      // Assert
      expect(find.text('log #0'), findsOneWidget);
    });
  });

  group('GIVEN a console history that fits on the screen', () {
    testWidgets('WHEN the console screen opens THEN the logs start at the top',
        (tester) async {
      // Arrange
      await logHistory(tester, 3);

      // Act
      await openConsole(tester);

      // Assert
      final first = tester.getTopLeft(find.text('log #0')).dy;
      final last = tester.getTopLeft(find.text('log #2')).dy;
      expect(first, lessThan(last));
      expect(first, lessThan(200));
    });
  });
}

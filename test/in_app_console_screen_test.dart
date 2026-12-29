import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:in_app_console/src/ui/in_app_console_extensions_screen.dart';
import 'package:in_app_console/src/ui/in_app_console_screen.dart';
import 'package:material_ui/material_ui.dart';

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

  group('GIVEN an app with light and dark themes', () {
    testWidgets(
        'WHEN openConsole is called in dark mode THEN console, detail, and extensions screens respect the dark theme',
        (tester) async {
      // Arrange
      await logHistory(tester, 1);
      final darkTheme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF111111),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          theme: ThemeData.light(useMaterial3: true),
          darkTheme: darkTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => InAppConsole.instance.openConsole(context),
                child: const Text('Open Console'),
              ),
            ),
          ),
        ),
      );

      // Act: open console via InAppConsole.instance.openConsole(context)
      await tester.tap(find.text('Open Console'));
      await tester.pumpAndSettle();

      // Assert: InAppConsoleScreen respects dark theme
      final consoleContext = tester.element(find.byType(InAppConsoleScreen));
      expect(Theme.of(consoleContext).brightness, equals(Brightness.dark));
      final consoleScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(InAppConsoleScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(consoleScaffold.backgroundColor, isNull);
      final consoleAppBar = tester.widget<AppBar>(
        find.descendant(
          of: find.byType(InAppConsoleScreen),
          matching: find.byType(AppBar),
        ),
      );
      expect(
        consoleAppBar.backgroundColor,
        equals(darkTheme.scaffoldBackgroundColor),
      );

      // Act: open log detail screen
      await tester.tap(find.text('log #0'));
      await tester.pumpAndSettle();

      // Assert: InAppConsoleDetailScreen respects dark theme
      final detailContext =
          tester.element(find.byType(InAppConsoleDetailScreen));
      expect(Theme.of(detailContext).brightness, equals(Brightness.dark));
      final detailScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(InAppConsoleDetailScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(detailScaffold.backgroundColor, isNull);

      // Go back and open extensions screen
      Navigator.of(detailContext).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Extensions'));
      await tester.pumpAndSettle();

      // Assert: InAppConsoleExtensionsScreen respects dark theme
      final extContext =
          tester.element(find.byType(InAppConsoleExtensionsScreen));
      expect(Theme.of(extContext).brightness, equals(Brightness.dark));
      final extScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(InAppConsoleExtensionsScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(extScaffold.backgroundColor, isNull);
    });
  });
}

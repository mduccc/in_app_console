import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';

/// Shows [child] on a 393 pt wide screen with text scale 2.0, inside the
/// padding of an extension panel. Flutter fails the test on any overflow.
Future<void> pumpLargeText(WidgetTester tester, Widget child,
    {bool scrollable = true}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    home: scrollable
        ? Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          )
        : child,
  ));
}

/// Mirrors the console: every log is added to [history] and emitted.
class _FakeConsole implements InAppConsoleExtensionContext {
  // Synchronous, so logs reach the extension within the test's fake time.
  final _controller = StreamController<InAppLoggerData>.broadcast(sync: true);

  @override
  final List<InAppLoggerData> history = [];

  @override
  Stream<InAppLoggerData> get stream => _controller.stream;

  @override
  List<InAppConsoleExtension> get extensions => const [];

  void log(String message, InAppLoggerType type, {String? label}) {
    final data = InAppLoggerData(
      message: message,
      timestamp: DateTime(2026, 1, 1, 10),
      type: type,
      label: label,
    );
    history.add(data);
    _controller.add(data);
  }
}

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  late Directory directory;
  late _FakeConsole console;
  LogStatisticsExtension? registered;

  setUp(() {
    // An empty storage directory: loading needs no file I/O, so the
    // extension subscribes within the test's fake time.
    directory = Directory.systemTemp.createTempSync('iac_stats_panel');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (_) async => directory.path);
    console = _FakeConsole();
  });

  tearDown(() {
    registered?.onDispose();
    registered = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
    directory.deleteSync(recursive: true);
  });

  /// Creates and registers the extension inside the test's fake-async zone,
  /// so that its asynchronous work runs within the test's fake time.
  Future<LogStatisticsExtension> register(WidgetTester tester) async {
    final extension = registered = LogStatisticsExtension()..onInit(console);
    await tester.pump();
    return extension;
  }

  group('GIVEN the Log Statistics panel', () {
    testWidgets(
        'WHEN shown with text scale 2.0 on a 393 pt wide screen THEN nothing overflows',
        (tester) async {
      // Arrange
      final extension = await register(tester);
      console
        ..log('Payment failed: card declined', InAppLoggerType.error,
            label: 'Payment')
        ..log('Token expires soon', InAppLoggerType.warning, label: 'Auth')
        ..log('Signed in', InAppLoggerType.info, label: 'Auth');

      // Act
      await pumpLargeText(tester, Builder(builder: extension.buildWidget));
      await tester.pump();

      // Assert
      expect(find.text('Top Repeated Issues'), findsOneWidget);
    });

    testWidgets(
        'WHEN logs keep arriving THEN it refreshes at most every 500 ms and shows the last change',
        (tester) async {
      // Arrange
      final extension = await register(tester);
      await tester.pumpWidget(MaterialApp(
        home: SingleChildScrollView(
          child: Builder(builder: extension.buildWidget),
        ),
      ));

      // Act: the first log is shown at once.
      console.log('first', InAppLoggerType.info);
      await tester.pump();

      // Act: more logs within 500 ms are not shown yet.
      for (var i = 0; i < 9; i++) {
        console.log('more $i', InAppLoggerType.warning);
      }
      await tester.pump(const Duration(milliseconds: 100));
      final shownEarly = find.text('10').evaluate().isNotEmpty;

      // Act: after 500 ms the latest totals are shown.
      await tester.pump(const Duration(milliseconds: 500));

      // Assert
      expect(shownEarly, isFalse);
      expect(find.text('10'), findsOneWidget);
    });
  });
}

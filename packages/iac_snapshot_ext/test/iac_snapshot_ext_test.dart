import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_snapshot_ext/iac_snapshot_ext.dart';
import 'package:iac_snapshot_ext/src/iac_snapshot_ui_utils.dart';
import 'package:in_app_console/in_app_console.dart';

void main() {
  late IacSnapshotExtension snapshot;
  late InAppLogger logger;

  void unregisterAllExtensions() {
    final ext = _ContextReader();
    InAppConsole.instance.registerExtension(ext);
    for (final e in ext.context!.extensions) {
      InAppConsole.instance.unregisterExtension(e);
    }
  }

  setUp(() {
    InAppConsole.kEnableConsole = true;
    InAppConsole.instance.clearLogs();
    unregisterAllExtensions();
    logger = InAppLogger()..setLabel('Test');
    InAppConsole.instance.addLogger(logger);
    snapshot = IacSnapshotExtension(
      captureTimeout: const Duration(milliseconds: 100),
    );
    InAppConsole.instance.registerExtension(snapshot);
  });

  tearDown(() {
    InAppConsole.instance.removeLogger(logger);
    unregisterAllExtensions();
    InAppConsole.instance.clearLogs();
  });

  group('GIVEN an IacSnapshotExtension registered with InAppConsole', () {
    test('WHEN capturing THEN the report contains the console log history',
        () async {
      // Arrange
      logger.logInfo('info message');
      logger.logError(message: 'error message', error: Exception('boom'));
      await Future.delayed(Duration.zero);

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(
          report.logs.map((l) => l.message), ['info message', 'error message']);
      expect(report.countOf(InAppLoggerType.error), 1);
    });

    test('WHEN logs are added after capturing THEN the report is unchanged',
        () async {
      // Arrange
      logger.logInfo('before');
      await Future.delayed(Duration.zero);
      final report = await snapshot.capture();

      // Act
      logger.logInfo('after');
      await Future.delayed(Duration.zero);

      // Assert
      expect(report.logs.map((l) => l.message), ['before']);
    });

    test(
        'WHEN other extensions share data THEN extensionData contains it keyed by extension id',
        () async {
      // Arrange
      InAppConsole.instance.registerExtension(
        _DataExtension('ext_a', () async => {'route': '/home'}),
      );
      InAppConsole.instance.registerExtension(
        _DataExtension('ext_b', () async => {'count': 2}),
      );

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(report.extensionData, {
        'ext_a': {'route': '/home'},
        'ext_b': {'count': 2},
      });
    });

    test(
        'WHEN an extension returns an empty map THEN it is omitted, including the snapshot extension itself',
        () async {
      // Arrange
      InAppConsole.instance.registerExtension(
        _DataExtension('empty_ext', () async => {}),
      );

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(report.extensionData, isEmpty);
    });

    test(
        'WHEN an extension throws THEN its entry holds the error and other extensions are still captured',
        () async {
      // Arrange
      InAppConsole.instance.registerExtension(
        _DataExtension('failing_ext', () => throw StateError('failed')),
      );
      InAppConsole.instance.registerExtension(
        _DataExtension('ok_ext', () async => {'ok': true}),
      );

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(report.extensionData['failing_ext']!['error'], contains('failed'));
      expect(report.extensionData['ok_ext'], {'ok': true});
    });

    test(
        'WHEN an extension exceeds captureTimeout THEN its entry holds an error',
        () async {
      // Arrange
      final never = Completer<Map<String, dynamic>>();
      InAppConsole.instance.registerExtension(
        _DataExtension('slow_ext', () => never.future),
      );

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(report.extensionData['slow_ext']!['error'],
          contains('TimeoutException'));
    });

    test(
        'WHEN an extension mutates its data after capturing THEN the report is unchanged',
        () async {
      // Arrange
      final stack = <String>['/home'];
      InAppConsole.instance.registerExtension(
        _DataExtension('route_ext', () async => {'stack': stack}),
      );

      // Act
      final report = await snapshot.capture();
      stack.add('/detail');

      // Assert
      expect(report.extensionData['route_ext'], {
        'stack': ['/home'],
      });
    });

    test(
        'WHEN an extension shares a non JSON-encodable value THEN it is converted',
        () async {
      // Arrange
      final time = DateTime(2026, 1, 2, 3, 4, 5);
      InAppConsole.instance.registerExtension(
        _DataExtension('time_ext', () async => {'time': time}),
      );

      // Act
      final report = await snapshot.capture();

      // Assert
      expect(
          report.extensionData['time_ext'], {'time': time.toIso8601String()});
    });

    test(
        'WHEN capturing more than maxSnapshots THEN the oldest snapshot is dropped and newest is first',
        () async {
      // Arrange
      InAppConsole.instance.unregisterExtension(snapshot);
      snapshot = IacSnapshotExtension(maxSnapshots: 2);
      InAppConsole.instance.registerExtension(snapshot);

      // Act
      final first = await snapshot.capture();
      final second = await snapshot.capture();
      final third = await snapshot.capture();

      // Assert
      expect(snapshot.snapshots.value, [third, second]);
      expect(snapshot.snapshots.value, isNot(contains(first)));
    });

    test('WHEN clearing snapshots THEN the snapshot list is empty', () async {
      // Arrange
      await snapshot.capture();

      // Act
      snapshot.clearSnapshots();

      // Assert
      expect(snapshot.snapshots.value, isEmpty);
    });

    test(
        'WHEN the extension is unregistered THEN snapshots are cleared and capture throws StateError',
        () async {
      // Arrange
      await snapshot.capture();

      // Act
      InAppConsole.instance.unregisterExtension(snapshot);

      // Assert
      expect(snapshot.snapshots.value, isEmpty);
      expect(snapshot.capture, throwsStateError);
    });
  });

  group('GIVEN an IacSnapshotReport', () {
    test('WHEN converting to JSON THEN it contains logs and extension data',
        () async {
      // Arrange
      logger.logWarning(message: 'warn message');
      await Future.delayed(Duration.zero);
      InAppConsole.instance.registerExtension(
        _DataExtension('ext_a', () async => {'key': 'value'}),
      );
      final report = await snapshot.capture();

      // Act
      final json = jsonDecode(report.toJsonString()) as Map<String, dynamic>;

      // Assert
      expect(json['captured_at'], report.capturedAt.toIso8601String());
      expect(json['logs'], [
        {
          'timestamp': report.logs.single.timestamp.toIso8601String(),
          'type': 'warning',
          'label': 'Test',
          'message': 'warn message',
        },
      ]);
      expect(json['extensions'], {
        'ext_a': {'key': 'value'},
      });
    });
  });

  group('GIVEN pluralize', () {
    test('WHEN count is 1 THEN the noun is singular, otherwise plural', () {
      expect(pluralize(0, 'log'), '0 logs');
      expect(pluralize(1, 'error'), '1 error');
      expect(pluralize(2, 'extension'), '2 extensions');
    });
  });

  group('GIVEN the snapshot widget', () {
    testWidgets(
        'WHEN tapping Take Snapshot and the snapshot tile THEN the detail screen shows extension data',
        (tester) async {
      // Arrange
      InAppConsole.instance.registerExtension(
        _DataExtension('ext_a', () async => {'key': 'value'}),
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Builder(builder: snapshot.buildWidget),
          ),
        ),
      ));
      expect(find.text('No snapshots yet'), findsOneWidget);

      // Act
      await tester
          .tap(find.byKey(const ValueKey('iac_snapshot_capture_button')));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Snapshots (1)'), findsOneWidget);
      expect(find.text('0 logs · 1 extension'), findsOneWidget);

      // Act
      await tester.tap(find.text('0 logs · 1 extension'));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Extensions (1)'), findsOneWidget);
      expect(find.text('ext_a'), findsOneWidget);
    });
  });
}

class _DataExtension extends InAppConsoleExtension {
  _DataExtension(this._id, this._capture);

  final String _id;
  final Future<Map<String, dynamic>> Function() _capture;

  @override
  String get id => _id;

  @override
  String get name => _id;

  @override
  String get version => '1.0.0';

  @override
  Future<Map<String, dynamic>> captureData() => _capture();

  @override
  Widget buildWidget(BuildContext context) => const SizedBox();
}

class _ContextReader extends InAppConsoleExtension {
  InAppConsoleExtensionContext? context;

  @override
  String get id => '_context_reader';

  @override
  String get name => 'Context Reader';

  @override
  String get version => '1.0.0';

  @override
  void onInit(InAppConsoleExtensionContext extensionContext) {
    context = extensionContext;
  }

  @override
  Widget buildWidget(BuildContext context) => const SizedBox();
}

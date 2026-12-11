import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  final controller = StreamController<InAppLoggerData>.broadcast();

  @override
  List<InAppLoggerData> get history => const [];

  @override
  Stream<InAppLoggerData> get stream => controller.stream;

  @override
  List<InAppConsoleExtension> get extensions => const [];
}

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late File file;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('iac_stats_test');
    file = File('${directory.path}/iac_stats_logs.jsonl');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (_) async => directory.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
    directory.deleteSync(recursive: true);
  });

  /// Waits until [condition] holds, at most 10 seconds.
  Future<void> waitFor(FutureOr<bool> Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!await condition()) {
      if (DateTime.now().isAfter(deadline)) fail('Timed out');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  List<String> fileMessages() => file
      .readAsLinesSync()
      .where((line) => line.trim().isNotEmpty)
      .map(
          (line) => (jsonDecode(line) as Map<String, dynamic>)['msg'] as String)
      .toList();

  /// Logs 0–699 are info and 700–1199 warnings, so the latest 500 are exactly
  /// the warnings.
  void emitBurst(_FakeExtensionContext context) {
    for (var i = 0; i < 1200; i++) {
      context.controller.add(InAppLoggerData(
        message: 'log #$i',
        timestamp: DateTime.now(),
        type: i < 700 ? InAppLoggerType.info : InAppLoggerType.warning,
        label: 'Burst',
      ));
    }
  }

  group('GIVEN a LogStatisticsExtension persisting to a file', () {
    late _FakeExtensionContext context;
    late LogStatisticsExtension extension;

    setUp(() async {
      context = _FakeExtensionContext();
      extension = LogStatisticsExtension()..onInit(context);
      await waitFor(() => context.controller.hasListener);
    });

    tearDown(() => extension.onDispose());

    test(
        'WHEN 1,200 logs arrive in a burst THEN the latest 500 are kept and the file holds them in order',
        () async {
      // Act
      emitBurst(context);
      await waitFor(() async =>
          file.existsSync() && fileMessages().lastOrNull == 'log #1199');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      // Assert
      final data = await extension.captureData();
      expect(data['total'], 500);
      expect(data['warning'], 500);

      final messages = fileMessages();
      expect(messages.toSet().length, messages.length, reason: 'duplicates');
      expect(messages.length, lessThanOrEqualTo(1000));
      expect(
        messages.sublist(messages.length - 500),
        [for (var i = 700; i < 1200; i++) 'log #$i'],
      );
    });

    test('WHEN the app restarts THEN the latest 500 logs are restored',
        () async {
      // Arrange
      emitBurst(context);
      await waitFor(() async =>
          file.existsSync() && fileMessages().lastOrNull == 'log #1199');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      extension.onDispose();

      // Act
      final restarted = LogStatisticsExtension()
        ..onInit(_FakeExtensionContext());
      await waitFor(
          () async => (await restarted.captureData())['total'] == 500);

      // Assert
      final data = await restarted.captureData();
      expect(data['info'], 0);
      expect(data['warning'], 500);
      restarted.onDispose();
      extension = LogStatisticsExtension(); // disposed again in tearDown
    });

    test(
        'WHEN the history is cleared THEN the file is removed and later logs are persisted alone',
        () async {
      // Arrange
      emitBurst(context);
      await waitFor(() async =>
          file.existsSync() && fileMessages().lastOrNull == 'log #1199');

      // Act
      await extension.clearHistory();
      final clearedFileExists = file.existsSync();
      context.controller.add(InAppLoggerData(
        message: 'after clear',
        timestamp: DateTime.now(),
        type: InAppLoggerType.info,
      ));
      await waitFor(() async => file.existsSync());
      await Future<void>.delayed(const Duration(milliseconds: 200));

      // Assert
      expect(clearedFileExists, isFalse);
      expect(fileMessages(), ['after clear']);
      expect((await extension.captureData())['total'], 1);
    });
  });
}

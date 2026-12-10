import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';

/// Mirrors the console: every log is added to [history] and emitted.
class _FakeConsole implements InAppConsoleExtensionContext {
  final _controller = StreamController<InAppLoggerData>.broadcast();

  @override
  final List<InAppLoggerData> history = [];

  @override
  Stream<InAppLoggerData> get stream => _controller.stream;

  @override
  List<InAppConsoleExtension> get extensions => const [];

  void log(String message) {
    final data = InAppLoggerData(
      message: message,
      timestamp: DateTime.now(),
      type: InAppLoggerType.info,
    );
    history.add(data);
    _controller.add(data);
  }
}

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('iac_stats_lifecycle');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (_) async => directory.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
    directory.deleteSync(recursive: true);
  });

  Future<int> totalOf(LogStatisticsExtension extension) async =>
      (await extension.captureData())['total'] as int;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  List<String> fileMessages() => File('${directory.path}/iac_stats_logs.jsonl')
      .readAsLinesSync()
      .where((line) => line.trim().isNotEmpty)
      .map((line) => (jsonDecode(line) as Map)['msg'] as String)
      .toList();

  group('GIVEN a LogStatisticsExtension that was unregistered', () {
    test(
        'WHEN it is registered again THEN it counts and persists every log once, including those logged meanwhile',
        () async {
      // Arrange
      final console = _FakeConsole();
      final extension = LogStatisticsExtension()..onInit(console);
      await settle();
      console
        ..log('a')
        ..log('b');
      await settle();
      extension.onDispose();
      console.log('c');

      // Act
      extension.onInit(console);
      await settle();
      console.log('d');
      await settle();

      // Assert
      expect(await totalOf(extension), 4);
      expect(fileMessages(), ['a', 'b', 'c', 'd']);
      extension.onDispose();
    });
  });
}

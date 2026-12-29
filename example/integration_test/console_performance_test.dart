// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:example/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_platform_interface.dart';
import 'package:iac_snapshot_ext/iac_snapshot_ext.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'support/harness.dart';

/// Performance scenarios of the example app with the console and every
/// official extension. Each scenario prints `IAC_PERF` lines (frame timings,
/// UI isolate stalls, wall time, RSS delta) for the report.
///
/// Numbers from a debug build on a simulator are inflated; compare scenarios
/// with each other rather than with the 16.7 ms frame budget.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(initAppOnce);
  setUp(() => InAppConsole.kEnableConsole = true);

  IacPerformanceOverlayExtension perf() =>
      extensionOf<IacPerformanceOverlayExtension>();

  Future<void> hideOverlay() async {
    if (perf().overlayVisible.value) await perf().toggleOverlay();
  }

  Future<double> sampleCpu() async {
    var sum = 0.0;
    for (var i = 0; i < 3; i++) {
      sum += await IacPerformanceOverlayExtPlatform.instance.getCpuUsage() ?? 0;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return (sum / 3 * 10).round() / 10;
  }

  Future<bool> settles(WidgetTester tester) async {
    try {
      await tester.pumpAndSettle(const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      return true;
    } on FlutterError {
      return false;
    }
  }

  Future<File> statsFile() async =>
      File('${(await getApplicationDocumentsDirectory()).path}'
          '/iac_stats_logs.jsonl');

  /// Waits until the Log Statistics file stops changing; returns the time it
  /// kept changing.
  Future<int> waitStatsFileStable() async {
    final file = await statsFile();
    final sw = Stopwatch()..start();
    var last = -1;
    var stableMs = 0;
    while (stableMs < 1000 && sw.elapsed < const Duration(seconds: 180)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final length = file.existsSync() ? file.lengthSync() : 0;
      if (length == last) {
        stableMs += 200;
      } else {
        stableMs = 0;
        last = length;
      }
    }
    return sw.elapsedMilliseconds - stableMs;
  }

  Future<void> resetData(WidgetTester tester) async {
    console.clearLogs();
    final stats =
        console.getExtensions().whereType<LogStatisticsExtension>().toList();
    for (final s in stats) {
      await s.clearHistory();
    }
    await wait(tester, 300);
  }

  /// Launches the app with the overlay hidden and the Performance Overlay's
  /// frame loop stopped, so that frames come only from the scenario.
  Future<void> launchQuiet(WidgetTester tester) async {
    await launchApp(tester);
    await hideOverlay();
    perf().service.stop();
    await resetData(tester);
  }

  group('GIVEN the example app with the console and all official extensions',
      () {
    testWidgets('P1 WHEN the app is idle THEN frames rendered and CPU',
        (tester) async {
      await launchApp(tester);
      await hideOverlay();
      await wait(tester, 1000);

      final hidden =
          await measure(() => Future<void>.delayed(const Duration(seconds: 3)));
      reportPerf('P1a', 'Idle home screen, overlay hidden, console closed', {
        ...hidden,
        'cpu_pct': await sampleCpu(),
        'sampling': perf().service.isRunning,
      });
      final settlesHidden = await settles(tester);

      await perf().toggleOverlay();
      await wait(tester, 1500);
      final shown =
          await measure(() => Future<void>.delayed(const Duration(seconds: 3)));
      reportPerf('P1b', 'Idle home screen, overlay shown', {
        ...shown,
        'cpu_pct': await sampleCpu(),
        'sampling': perf().service.isRunning,
      });
      await hideOverlay();
      await wait(tester, 500);

      reportCheck('P1c', {
        'pumpAndSettle_overlay_hidden': settlesHidden,
        'sampling_after_hiding_overlay': perf().service.isRunning,
      });
    }, timeout: const Timeout(Duration(minutes: 3)));

    testWidgets('P2 WHEN 2,000 logs are written with the console closed',
        (tester) async {
      await launchQuiet(tester);
      var ingestMs = 0;
      final burst = await measure(() async {
        ingestMs = await emitLogs(tester, count: 2000, prefix: 'p2');
      });
      reportPerf('P2a', '2,000 logs in ~0.7 s, console closed', {
        ...burst,
        'ingest_ms': ingestMs,
      });

      var tailMs = 0;
      final tail = await measure(() async {
        tailMs = await waitStatsFileStable();
      });
      reportPerf('P2b', 'Log Statistics file writes after the burst', {
        ...tail,
        'io_tail_ms': tailMs,
        'file_lines': (await statsFile()).readAsLinesSync().length,
      });
    }, timeout: const Timeout(Duration(minutes: 5)));

    testWidgets('P3 WHEN 2,000 logs are written with the console screen open',
        (tester) async {
      await launchQuiet(tester);
      await openConsoleFromBubble(tester);
      await wait(tester, 1000);
      var ingestMs = 0;
      final burst = await measure(() async {
        ingestMs = await emitLogs(tester, count: 2000, prefix: 'p3');
        await wait(tester, 500);
      });
      reportPerf('P3', '2,000 logs in ~0.7 s, console screen open', {
        ...burst,
        'ingest_ms': ingestMs,
      });
      await backToHome(tester);
      await waitStatsFileStable();
    }, timeout: const Timeout(Duration(minutes: 5)));

    testWidgets(
        'P4 WHEN 600 distinct errors are written with the Log Statistics panel open',
        (tester) async {
      await launchQuiet(tester);
      var ingestMs = 0;
      final closed = await measure(() async {
        ingestMs = await emitLogs(tester,
            count: 600, batch: 20, prefix: 'p4', distinctErrors: true);
      });
      reportPerf('P4a', '600 distinct errors, console closed', {
        ...closed,
        'ingest_ms': ingestMs,
      });
      await waitStatsFileStable();
      await resetData(tester);

      await openExtensionPanel(tester, 'Log Statistics');
      final open = await measure(() async {
        ingestMs = await emitLogs(tester,
            count: 600, batch: 20, prefix: 'p4', distinctErrors: true);
        await wait(tester, 500);
      });
      reportPerf('P4b', '600 distinct errors, Log Statistics panel open', {
        ...open,
        'ingest_ms': ingestMs,
      });

      final toggle = await measure(() async {
        await tapText(tester, 'Pattern', settleMs: 800);
        await tapText(tester, 'TF-IDF', settleMs: 800);
      });
      reportPerf(
          'P4c', 'Switch grouping Pattern -> TF-IDF with 500 errors', toggle);
      await backToHome(tester);
      await waitStatsFileStable();
    }, timeout: const Timeout(Duration(minutes: 5)));

    testWidgets(
        'P5 WHEN 2,000 logs are written without Log Statistics registered',
        (tester) async {
      await launchQuiet(tester);
      InAppConsole.instance
          .unregisterExtension(extensionOf<LogStatisticsExtension>());
      var ingestMs = 0;
      final burst = await measure(() async {
        ingestMs = await emitLogs(tester, count: 2000, prefix: 'p5');
      });
      reportPerf('P5', '2,000 logs, console closed, Log Statistics removed', {
        ...burst,
        'ingest_ms': ingestMs,
      });
    }, timeout: const Timeout(Duration(minutes: 3)));

    testWidgets(
        'P6 WHEN the history holds 10,000 logs THEN the console opens, scrolls and searches',
        (tester) async {
      await launchQuiet(tester);
      var ingestMs = 0;
      final ingest = await measure(() async {
        ingestMs =
            await emitLogs(tester, count: 10000, batch: 200, prefix: 'p6');
      });
      reportPerf('P6a', 'Write 10,000 logs (no Log Statistics)', {
        ...ingest,
        'ingest_ms': ingestMs,
      });

      var openMs = 0;
      final open = await measure(() async {
        final sw = Stopwatch()..start();
        unawaited(InAppConsole.instance.openConsole(navigator.context));
        await waitUntil(
            tester, () => find.text('In App Console').evaluate().isNotEmpty);
        await wait(tester, 800);
        openMs = sw.elapsedMilliseconds;
      });
      reportPerf('P6b', 'Open the console with 10,000 logs',
          {...open, 'open_ms': openMs});

      final scroll = await measure(() async {
        final list = find.byType(CustomScrollView).last;
        for (var i = 0; i < 4; i++) {
          await tester.fling(list, const Offset(0, 2500), 6000);
          await wait(tester, 700);
        }
      });
      reportPerf('P6c', 'Fling the log list 4 times (10,000 logs)', scroll);

      await tapFinder(tester, find.byTooltip('Search logs'), settleMs: 600);
      final search = await measure(() async {
        const query = 'timeout';
        for (var i = 1; i <= query.length; i++) {
          await tester.enterText(
              find.byType(TextField).last, query.substring(0, i));
          await wait(tester, 150);
        }
        await wait(tester, 500);
      });
      reportPerf('P6d', "Type 'timeout' in search (10,000 logs, 1,000 traces)",
          search);
      await backToHome(tester);
    }, timeout: const Timeout(Duration(minutes: 6)));

    testWidgets(
        'P7 WHEN a snapshot is taken with 10,000 logs THEN capture, detail and copy',
        (tester) async {
      await launchQuiet(tester);
      await emitLogs(tester, count: 10000, batch: 200, prefix: 'p7');
      await wait(tester, 500);
      final snapshot = extensionOf<IacSnapshotExtension>()..clearSnapshots();

      var captureMs = 0;
      var jsonKb = 0;
      final capture = await measure(() async {
        final sw = Stopwatch()..start();
        final report = await snapshot.capture();
        captureMs = sw.elapsedMilliseconds;
        jsonKb = report.toJsonString().length ~/ 1024;
      });
      reportPerf('P7a', 'capture() with 10,000 logs', {
        ...capture,
        'capture_ms': captureMs,
        'json_kb': jsonKb,
      });

      await openExtensionPanel(tester, 'Snapshot');
      final detail = await measure(() async {
        await tapFinder(tester, find.textContaining(' · ').first,
            settleMs: 1500);
      });
      reportPerf('P7b', 'Open the snapshot detail (10,000 logs)', detail);

      final copy = await measure(() async {
        await tapFinder(tester, find.byTooltip('Copy JSON'), settleMs: 1000);
      });
      reportPerf('P7c', 'Copy JSON of the snapshot (10,000 logs)', copy);
      snapshot.clearSnapshots();
      await backToHome(tester);
    }, timeout: const Timeout(Duration(minutes: 6)));

    testWidgets(
        'P8 WHEN 300 routes have been visited THEN the Route Tracker panel opens',
        (tester) async {
      await launchQuiet(tester);

      Future<Map<String, Object?>> openPanel() async {
        await openConsoleFromBubble(tester);
        await tapFinder(tester, find.byTooltip('Extensions'), settleMs: 1000);
        final metrics = await measure(() async {
          await tapText(tester, 'Route Tracker', settleMs: 1200);
          final sheet = find.byType(DraggableScrollableSheet).last;
          for (var i = 0; i < 3; i++) {
            await tester.drag(sheet, const Offset(0, -1200));
            await wait(tester, 400);
          }
        });
        await backToHome(tester);
        return metrics;
      }

      final few = app.MicroFrontendApp.routeTracker.routeHistory.length;
      reportPerf('P8a', 'Open Route Tracker panel ($few history entries)',
          await openPanel());

      for (var i = 0; i < 300; i++) {
        unawaited(navigator.pushNamed('/shop'));
        await tester.pump();
        navigator.pop();
        await tester.pump();
      }
      await wait(tester, 1000);
      final many = app.MicroFrontendApp.routeTracker.routeHistory.length;
      reportPerf('P8b', 'Open Route Tracker panel ($many history entries)',
          await openPanel());
    }, timeout: const Timeout(Duration(minutes: 4)));

    testWidgets(
        'P9 WHEN 400 responses of 200 KB are captured THEN memory and the inspector',
        (tester) async {
      await launchQuiet(tester);
      final dio = app.MicroFrontendApp.paymentModule.dio;
      final original = dio.httpClientAdapter;
      dio.httpClientAdapter = _FakeAdapter(_bigJson(200 * 1024));
      addTearDown(() => dio.httpClientAdapter = original);
      final inspector = app.MicroFrontendApp.networkInspector..clearHistory();

      final load = await measure(() async {
        for (var i = 0; i < 400; i++) {
          await dio.get<dynamic>('/bulk/$i');
        }
        await wait(tester, 500);
      });
      reportPerf('P9a', '400 requests with 200 KB JSON responses', {
        ...load,
        'captured': inspector.history.length,
      });

      await openExtensionPanel(tester, 'Network Inspector');
      final list = await measure(() async {
        await tapFinder(tester, find.byType(ListTile).last, settleMs: 1200);
        await tester.fling(
            find.byType(Scrollable).last, const Offset(0, -3000), 6000);
        await wait(tester, 800);
      });
      reportPerf('P9b', 'Open the Network Inspector list', list);

      final detail = await measure(() async {
        await tapFinder(tester, find.textContaining('/bulk/').first,
            settleMs: 2000);
        await tester.fling(
            find.byType(Scrollable).last, const Offset(0, -3000), 6000);
        await wait(tester, 800);
      });
      reportPerf('P9c', 'Open and scroll a request with a 200 KB body', detail);
      await backToHome(tester);

      final rssBefore = ProcessInfo.currentRss;
      inspector.clearHistory();
      console.clearLogs();
      await wait(tester, 2000);
      reportCheck('P9d', {
        'rss_mb_before_clear': rssBefore ~/ (1024 * 1024),
        'rss_mb_after_clear': ProcessInfo.currentRss ~/ (1024 * 1024),
      });
    }, timeout: const Timeout(Duration(minutes: 5)));

    testWidgets(
        'P10 WHEN 5,000 requests are captured THEN the Network Inspector list, search and scrolling',
        (tester) async {
      await launchQuiet(tester);
      final dio = app.MicroFrontendApp.paymentModule.dio;
      final original = dio.httpClientAdapter;
      dio.httpClientAdapter = _FakeAdapter('{"ok":true}', delayMs: 0);
      addTearDown(() => dio.httpClientAdapter = original);
      final inspector = app.MicroFrontendApp.networkInspector..clearHistory();

      for (var i = 0; i < 5000; i++) {
        await dio.get<dynamic>('/orders/$i', queryParameters: {'page': i % 50});
      }
      await wait(tester, 500);
      reportCheck('P10a', {'captured': inspector.history.length});

      await openExtensionPanel(tester, 'Network Inspector');
      final open = await measure(() async {
        await tapFinder(tester, find.byType(ListTile).last, settleMs: 1200);
      });
      reportPerf(
          'P10b', 'Open the Network Inspector list (5,000 requests)', open);

      final search = await measure(() async {
        const query = 'orders/49';
        for (var i = 1; i <= query.length; i++) {
          await tester.enterText(
              find.byType(TextField).first, query.substring(0, i));
          await wait(tester, 150);
        }
        await wait(tester, 600);
      });
      reportPerf('P10c', "Type 'orders/49' in search (5,000 requests)", {
        ...search,
        'results': find.textContaining('/orders/49').evaluate().length,
      });

      await tester.enterText(find.byType(TextField).first, '');
      await wait(tester, 800);
      final scroll = await measure(() async {
        for (var i = 0; i < 4; i++) {
          await tester.fling(
              find.byType(Scrollable).last, const Offset(0, -3000), 6000);
          await wait(tester, 700);
        }
      });
      reportPerf(
          'P10d', 'Fling the request list 4 times (5,000 requests)', scroll);
      await backToHome(tester);
      inspector.clearHistory();
    }, timeout: const Timeout(Duration(minutes: 6)));
  });
}

String _bigJson(int bytes) {
  final items = <Map<String, Object>>[];
  var size = 0;
  var i = 0;
  while (size < bytes) {
    final item = {
      'id': i,
      'name': 'Product $i',
      'description': 'Lorem ipsum dolor sit amet, consectetur adipiscing $i',
      'price': i * 1.5,
    };
    size += jsonEncode(item).length;
    items.add(item);
    i++;
  }
  return jsonEncode({'items': items});
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body, {this.delayMs = 5});

  final String body;
  final int delayMs;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(Duration(milliseconds: delayMs));
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

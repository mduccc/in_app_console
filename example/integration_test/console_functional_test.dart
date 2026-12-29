// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:example/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext.dart';
import 'package:iac_snapshot_ext/iac_snapshot_ext.dart';
import 'package:iac_snapshot_ext/src/iac_snapshot_detail_screen.dart';
import 'package:iac_statistics_ext/iac_statistics_ext.dart';
import 'package:in_app_console/in_app_console.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'support/harness.dart';

/// Functional checks of the example app with the console and every official
/// extension: each scenario collects framework errors, uncaught asynchronous
/// errors and failed expectations, prints them as `IAC_ERROR` lines and fails
/// if any was raised.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(initAppOnce);
  setUp(() => InAppConsole.kEnableConsole = true);

  void expectNoErrors(List<CollectedError> errors) =>
      expect(errors, isEmpty, reason: errors.join('\n'));

  group('GIVEN the example app with the console and all official extensions',
      () {
    testWidgets(
        'WHEN the app starts THEN the startup logs and requests reach the console',
        (tester) async {
      final errors = await collectErrors('startup', () async {
        await launchApp(tester, settleMs: 500);
        final received = await waitUntil(
          tester,
          () =>
              console.history
                  .any((log) => log.message.contains('Session validation')) &&
              app.MicroFrontendApp.networkInspector.history.isNotEmpty,
          timeoutMs: 15000,
        );
        reportCheck('F1', {
          'received': received,
          'logs': console.history.length,
          'requests': app.MicroFrontendApp.networkInspector.history.length,
        });
        expect(received, isTrue);
      });
      expectNoErrors(errors);
    });

    testWidgets(
        'WHEN the console is used THEN live logs, search, filters and clear work',
        (tester) async {
      final errors = await collectErrors('console', () async {
        await launchApp(tester);
        await openConsoleFromBubble(tester);

        // A log written while the console is open appears in the list.
        app.MicroFrontendApp.chatModule.logger.logInfo('automation live log');
        app.MicroFrontendApp.paymentModule.logger
            .logError(message: 'automation live error');
        await wait(tester, 800);

        // Search
        await tapFinder(tester, find.byTooltip('Search logs'), settleMs: 500);
        await tester.enterText(find.byType(TextField).last, 'automation live');
        await wait(tester, 800);
        expect(find.textContaining('automation live log', findRichText: true),
            findsWidgets);
        expect(find.textContaining('Connecting to chat', findRichText: true),
            findsNothing);
        await tapFinder(tester, find.byTooltip('Search logs'), settleMs: 500);

        // Filter: errors only
        await tapFinder(tester, find.byTooltip('Filter logs'), settleMs: 800);
        await tapFinder(tester, find.text('INFO').last, settleMs: 300);
        await tapFinder(tester, find.text('WARN').last, settleMs: 300);
        navigator.pop();
        await wait(tester, 800);
        expect(find.textContaining('automation live log', findRichText: true),
            findsNothing);
        expect(find.textContaining('automation live error', findRichText: true),
            findsWidgets);
        await tapFinder(tester, find.byTooltip('Filter logs'), settleMs: 800);
        await tapFinder(tester, find.text('INFO').last, settleMs: 300);
        await tapFinder(tester, find.text('WARN').last, settleMs: 300);
        navigator.pop();
        await wait(tester, 800);

        // Log detail
        await tapFinder(
          tester,
          find.textContaining('automation live error', findRichText: true).last,
          settleMs: 1000,
        );
        navigator.pop();
        await wait(tester, 800);

        // Clear, then a new log appears again.
        await tapFinder(tester, find.byTooltip('Clear logs'), settleMs: 800);
        expect(find.text('No logs yet'), findsOneWidget);
        expect(console.history, isEmpty);
        app.MicroFrontendApp.chatModule.logger.logInfo('after clear log');
        await wait(tester, 800);
        expect(find.textContaining('after clear log', findRichText: true),
            findsWidgets);
        await backToHome(tester);
      });
      expectNoErrors(errors);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'WHEN every screen and extension panel is opened at text scale $scale THEN no error is reported',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final errors = <CollectedError>[];
        await launchApp(tester);

        errors.addAll(await collectErrors('home@$scale', () async {
          final list = find.byType(Scrollable).first;
          for (var i = 0; i < 4; i++) {
            await tester.drag(list, const Offset(0, -700));
            await wait(tester, 400);
          }
          await tapText(tester, 'Shop');
          await tapText(tester, 'Browse Category');
          await tapText(tester, 'View Product');
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('console@$scale', () async {
          await openConsoleFromBubble(tester);
          await tapFinder(tester, find.byTooltip('Filter logs'), settleMs: 800);
          navigator.pop();
          await wait(tester, 600);
          await tapFinder(
            tester,
            find.textContaining('Session validation', findRichText: true).last,
            settleMs: 1000,
          );
          await backToHome(tester);
        }));

        for (final extension in console.getExtensions()) {
          errors.addAll(await collectErrors('${extension.id}@$scale', () async {
            await backToHome(tester);
            await openExtensionPanel(tester, extension.name);
            final sheet = find.byType(DraggableScrollableSheet).last;
            for (var i = 0; i < 3; i++) {
              await tester.drag(sheet, const Offset(0, -900));
              await wait(tester, 500);
            }
            await backToHome(tester);
          }));
        }

        reportCheck('F3@$scale', {'errors': errors.length});
        expectNoErrors(errors);
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'WHEN the main action of each extension is used at text scale $scale THEN it works',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final errors = <CollectedError>[];
        await launchApp(tester);

        errors.addAll(await collectErrors('statistics@$scale', () async {
          await openExtensionPanel(tester, 'Log Statistics');
          await tapText(tester, 'Pattern', settleMs: 600);
          await tapText(tester, 'TF-IDF', settleMs: 600);
          final data =
              await extensionOf<LogStatisticsExtension>().captureData();
          expect(data['total'], greaterThan(0));
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('network@$scale', () async {
          await openExtensionPanel(tester, 'Network Inspector');
          await tapFinder(tester, find.byType(ListTile).last, settleMs: 1200);
          expect(find.text('Search URL...'), findsOneWidget);
          await tester.enterText(find.byType(TextField).last, 'users');
          await wait(tester, 600);
          await tapFinder(tester, find.textContaining('/users').first,
              settleMs: 1200);
          await tapFinder(tester, find.byTooltip('Copy as CURL'),
              settleMs: 600);
          final clip = await Clipboard.getData(Clipboard.kTextPlain);
          expect(clip?.text, startsWith('curl'));
          final scroll = find.byType(Scrollable).last;
          await tester.drag(scroll, const Offset(0, -1500));
          await wait(tester, 500);
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('device_info@$scale', () async {
          await openExtensionPanel(tester, 'Device Info');
          expect(find.textContaining('iOS'), findsWidgets);
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('route_tracker@$scale', () async {
          await tapText(tester, 'Shop');
          await tapText(tester, 'Browse Category');
          await tapText(tester, 'View Product');
          await openExtensionPanel(tester, 'Route Tracker');
          expect(find.textContaining('/shop/product'), findsWidgets);
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('performance@$scale', () async {
          final perf = extensionOf<IacPerformanceOverlayExtension>();
          final before = perf.overlayVisible.value;
          await openExtensionPanel(tester, 'Performance Overlay');
          await tapFinder(tester, find.byType(Switch).last, settleMs: 1500);
          expect(perf.overlayVisible.value, !before);
          await tapFinder(tester, find.byType(Switch).last, settleMs: 800);
          expect(perf.overlayVisible.value, before);
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('snapshot@$scale', () async {
          final snapshot = extensionOf<IacSnapshotExtension>()
            ..clearSnapshots();
          await openExtensionPanel(tester, 'Snapshot');
          await tapFinder(
            tester,
            find.byKey(const ValueKey('iac_snapshot_capture_button')),
            settleMs: 3000,
          );
          expect(snapshot.snapshots.value, hasLength(1));
          await tapFinder(tester, find.textContaining(' · ').first,
              settleMs: 1500);
          expect(find.byType(IacSnapshotDetailScreen), findsOneWidget);
          await tapFinder(tester, find.byTooltip('Copy JSON'), settleMs: 600);
          final clip = await Clipboard.getData(Clipboard.kTextPlain);
          final json = jsonDecode(clip!.text!) as Map<String, dynamic>;
          expect(json.keys, containsAll(['captured_at', 'logs', 'extensions']));
          snapshot.clearSnapshots();
          await backToHome(tester);
        }));

        errors.addAll(await collectErrors('export_logs@$scale', () async {
          await openExtensionPanel(tester, 'Export Logs');
          await backToHome(tester);
        }));

        reportCheck('F4@$scale', {'errors': errors.length});
        expectNoErrors(errors);
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    testWidgets(
        'WHEN snapshots are taken during a log burst THEN every report is complete and valid JSON',
        (tester) async {
      final errors = await collectErrors('snapshot_during_burst', () async {
        await launchApp(tester);
        final snapshot = extensionOf<IacSnapshotExtension>()..clearSnapshots();
        final burst = emitLogs(tester,
            count: 1500, batch: 30, intervalMs: 8, prefix: 'concurrent');
        final reports = <IacSnapshotReport>[];
        for (var i = 0; i < 5; i++) {
          reports.add(await snapshot.capture());
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        await burst;
        final counts = reports.map((r) => r.logs.length).toList();
        final keys = reports.map((r) => r.extensionData.length).toList();
        var validJson = true;
        for (final report in reports) {
          try {
            jsonDecode(report.toJsonString());
          } catch (_) {
            validJson = false;
          }
        }
        reportCheck('F5', {
          'log_counts': counts,
          'extension_counts': keys,
          'valid_json': validJson,
        });
        expect(validJson, isTrue);
        for (var i = 1; i < counts.length; i++) {
          expect(counts[i], greaterThanOrEqualTo(counts[i - 1]));
        }
        expect(keys.toSet(), {5});
        snapshot.clearSnapshots();
      });
      expectNoErrors(errors);
    }, timeout: const Timeout(Duration(minutes: 3)));

    testWidgets(
        'WHEN 1,200 logs are written THEN Log Statistics keeps and persists the latest 500 in order',
        (tester) async {
      final errors = await collectErrors('statistics_persistence', () async {
        await launchApp(tester);
        final stats = extensionOf<LogStatisticsExtension>();
        await stats.clearHistory();
        await wait(tester, 500);
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/iac_stats_logs.jsonl');

        final sw = Stopwatch()..start();
        await emitLogs(tester, count: 1200, prefix: 'persist');
        final ingestMs = sw.elapsedMilliseconds;

        // Wait until the file stops changing.
        var last = -1;
        var stableMs = 0;
        while (stableMs < 1500 && sw.elapsed < const Duration(seconds: 120)) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
          final length = file.existsSync() ? file.lengthSync() : 0;
          if (length == last) {
            stableMs += 250;
          } else {
            stableMs = 0;
            last = length;
          }
        }
        final settleMs = sw.elapsedMilliseconds - stableMs;

        String message(int k) => k % 10 == 0
            ? 'persist #$k request timeout'
            : k % 10 == 1
                ? 'persist #$k slow response'
                : 'persist #$k processed item';
        final expected = [for (var k = 700; k < 1200; k++) message(k)];

        final lines = file.existsSync()
            ? file
                .readAsLinesSync()
                .where((line) => line.trim().isNotEmpty)
                .toList()
            : <String>[];
        final persisted = <String>[];
        var malformed = 0;
        for (final line in lines) {
          try {
            final msg = (jsonDecode(line) as Map)['msg'] as String;
            if (msg.startsWith('persist #')) persisted.add(msg);
          } catch (_) {
            malformed++;
          }
        }
        final duplicates = persisted.length - persisted.toSet().length;
        final missing = expected.toSet().difference(persisted.toSet()).length;
        // The file may hold up to 1,000 lines before it is compacted; the
        // latest 500 logs must be its last lines, in order.
        final latest = persisted.length < expected.length
            ? persisted
            : persisted.sublist(persisted.length - expected.length);
        final inOrder = latest.length == expected.length &&
            List.generate(expected.length, (i) => latest[i] == expected[i])
                .every((ok) => ok);
        final total = (await stats.captureData())['total'];

        reportCheck('F6', {
          'ingest_ms': ingestMs,
          'file_settle_ms': settleMs,
          'file_lines': lines.length,
          'malformed_lines': malformed,
          'persisted_burst_lines': persisted.length,
          'missing_of_latest_500': missing,
          'duplicates': duplicates,
          'in_order': inOrder,
          'capture_total': total,
        });
        expect(lines.length, inInclusiveRange(500, 1000),
            reason: 'lines in iac_stats_logs.jsonl');
        expect(malformed, 0, reason: 'malformed lines');
        expect(missing, 0, reason: 'latest 500 logs missing from the file');
        expect(duplicates, 0, reason: 'duplicated lines');
        expect(inOrder, isTrue, reason: 'file order');
        expect(total, 500, reason: 'captureData total');
      });
      expectNoErrors(errors);
    }, timeout: const Timeout(Duration(minutes: 4)));

    testWidgets(
        'WHEN each extension is unregistered and registered again THEN it keeps working without errors',
        (tester) async {
      await launchApp(tester);
      final errors = <CollectedError>[];
      for (final extension in List.of(console.getExtensions())) {
        errors
            .addAll(await collectErrors('lifecycle:${extension.id}', () async {
          InAppConsole.instance.unregisterExtension(extension);
          await wait(tester, 600);
          expect(console.getExtensions(), isNot(contains(extension)));
          InAppConsole.instance.registerExtension(extension);
          await wait(tester, 1200);
          expect(console.getExtensions(), contains(extension));

          switch (extension) {
            case final LogStatisticsExtension stats:
              // The total is capped at 500, so count from an empty history.
              await stats.clearHistory();
              app.MicroFrontendApp.authModule.logger.logInfo('lifecycle log');
              await wait(tester, 800);
              expect((await stats.captureData())['total'], 1,
                  reason: 'statistics still receive logs');
            case final IacNetworkInspectorExt network:
              final before = network.history.length;
              try {
                await app.MicroFrontendApp.authModule.dio.get('/users/2');
              } on Exception catch (_) {}
              await wait(tester, 500);
              expect(network.history.length, greaterThan(before),
                  reason: 'requests are still captured');
            case final IacPerformanceOverlayExtension perf:
              final before = perf.overlayVisible.value;
              await perf.toggleOverlay();
              await wait(tester, 1500);
              await perf.toggleOverlay();
              await wait(tester, 500);
              expect(perf.overlayVisible.value, before);
            case final IacSnapshotExtension snapshot:
              final report = await snapshot.capture();
              expect(report.extensionData, isNotEmpty);
              snapshot.clearSnapshots();
            default:
              await extension.captureData();
          }

          await openExtensionPanel(tester, extension.name);
          await backToHome(tester);
        }));
      }
      reportCheck('F7', {'errors': errors.length});
      expectNoErrors(errors);
    }, timeout: const Timeout(Duration(minutes: 4)));
  });
}

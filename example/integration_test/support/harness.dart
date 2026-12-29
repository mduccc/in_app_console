// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:example/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_console/in_app_console.dart';
// ignore: implementation_imports
import 'package:in_app_console/src/core/console/in_app_console_internal.dart';

/// The console, with the internal API (history, extensions).
InAppConsoleInternal get console =>
    InAppConsole.instance as InAppConsoleInternal;

/// The registered extension of type [T].
T extensionOf<T extends InAppConsoleExtension>() =>
    console.getExtensions().whereType<T>().single;

NavigatorState get navigator => app.MicroFrontendApp.navigatorKey.currentState!;

bool _initialized = false;

/// Registers the example app's loggers and extensions once per process, as
/// `main()` of the example does.
void initAppOnce() {
  InAppConsole.kEnableConsole = true;
  if (_initialized) return;
  _initialized = true;
  app.MicroFrontendApp.initialize();
}

/// Pumps the example app and waits until its startup work (session
/// validation, chat connection) has settled.
Future<void> launchApp(WidgetTester tester, {int settleMs = 4000}) async {
  await tester.pumpWidget(const app.MyApp());
  await wait(tester, settleMs);
}

/// Pumps, waits [ms] of real time, pumps again.
Future<void> wait(WidgetTester tester, int ms) async {
  await tester.pump();
  await Future<void>.delayed(Duration(milliseconds: ms));
  await tester.pump();
}

/// Waits until [condition] holds, polling every 50 ms, at most [timeoutMs].
Future<bool> waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  int timeoutMs = 30000,
}) async {
  final sw = Stopwatch()..start();
  while (!condition()) {
    if (sw.elapsedMilliseconds > timeoutMs) return false;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  await tester.pump();
  return true;
}

Future<void> tapText(WidgetTester tester, String text, {int settleMs = 1200}) =>
    tapFinder(tester, find.text(text).last, settleMs: settleMs);

Future<void> tapFinder(WidgetTester tester, Finder finder,
    {int settleMs = 1200}) async {
  await tester.ensureVisible(finder);
  await wait(tester, 300);
  await tester.tap(finder);
  await wait(tester, settleMs);
}

/// Pops every route above the home screen.
Future<void> backToHome(WidgetTester tester) async {
  navigator.popUntil((route) => route.isFirst);
  await wait(tester, 800);
}

/// Opens the console through the floating bubble.
Future<void> openConsoleFromBubble(WidgetTester tester) async {
  await tapFinder(tester, find.byIcon(Icons.bug_report), settleMs: 1200);
  expect(find.text('In App Console'), findsWidgets);
}

/// Opens the panel of the extension named [name] from the console.
Future<void> openExtensionPanel(WidgetTester tester, String name) async {
  if (find.byTooltip('Extensions').evaluate().isEmpty) {
    await openConsoleFromBubble(tester);
  }
  await tapFinder(tester, find.byTooltip('Extensions'), settleMs: 1000);
  await tapText(tester, name, settleMs: 1500);
}

// ─── Error collection ────────────────────────────────────────────────────────

/// A framework or uncaught asynchronous error raised while a scenario ran.
class CollectedError {
  CollectedError(this.scenario, this.kind, this.message, this.location);

  final String scenario;
  final String kind;
  final String message;
  final String location;

  Map<String, Object?> toJson() => {
        'scenario': scenario,
        'kind': kind,
        'message': message,
        'location': location,
      };

  @override
  String toString() => '[$scenario] $kind: $message @ $location';
}

String _firstAppFrame(String text) {
  final frames = text.split('\n').where((line) =>
      line.contains('package:in_app_console/') ||
      line.contains('package:iac_') ||
      line.contains('package:example/'));
  return frames.isEmpty ? '' : frames.first.trim();
}

String _errorLocation(FlutterErrorDetails details) {
  final text = details.toString();
  final lines = text.split('\n');
  final i = lines.indexWhere(
      (line) => line.contains('The relevant error-causing widget was'));
  if (i >= 0 && i + 1 < lines.length) {
    return '${lines[i + 1].trim()} ${i + 2 < lines.length ? lines[i + 2].trim() : ''}'
        .trim();
  }
  return _firstAppFrame(details.stack?.toString() ?? '');
}

/// Runs [body] while collecting every [FlutterError] and every uncaught
/// asynchronous error instead of failing at the first one, then prints them
/// as `IAC_ERROR` lines and returns them.
Future<List<CollectedError>> collectErrors(
  String scenario,
  Future<void> Function() body,
) async {
  final errors = <CollectedError>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(CollectedError(
      scenario,
      'FlutterError',
      details.exceptionAsString().split('\n').first,
      _errorLocation(details),
    ));
  };
  final done = Completer<void>();
  runZonedGuarded(() async {
    try {
      await body();
    } catch (error, stack) {
      errors.add(CollectedError(
          scenario,
          'Failure',
          error.toString().split('\n').take(3).join(' '),
          _firstAppFrame('$stack')));
    } finally {
      done.complete();
    }
  }, (error, stack) {
    errors.add(CollectedError(scenario, 'Uncaught',
        error.toString().split('\n').first, _firstAppFrame('$stack')));
  });
  await done.future;
  FlutterError.onError = previous;
  for (final error in errors) {
    print('IAC_ERROR ${jsonEncode(error.toJson())}');
  }
  return errors;
}

// ─── Performance probes ──────────────────────────────────────────────────────

double _ms(Duration d) => d.inMicroseconds / 1000;

double _percentile(List<double> sorted, double p) =>
    sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * p).round()];

double _round(double v) => (v * 10).round() / 10;

/// Records frame timings and main-isolate stalls between [start] and [stop].
///
/// A 4 ms periodic timer acts as a heartbeat: a gap between two ticks larger
/// than the period means the UI isolate was busy for that long (frame work,
/// synchronous computation, message handling).
class PerfProbe {
  final _frames = <FrameTiming>[];
  final _gaps = <int>[];
  final _wall = Stopwatch();
  final _beat = Stopwatch();
  Timer? _heartbeat;
  int _lastBeat = 0;
  int _rssStart = 0;

  void _onTimings(List<FrameTiming> timings) => _frames.addAll(timings);

  void start() {
    _rssStart = ProcessInfo.currentRss;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _wall.start();
    _beat.start();
    _heartbeat = Timer.periodic(const Duration(milliseconds: 4), (_) {
      final now = _beat.elapsedMicroseconds;
      _gaps.add(now - _lastBeat);
      _lastBeat = now;
    });
  }

  /// Stops recording. Frame timings are flushed by the engine in batches
  /// (every 100 ms in debug mode), so the probe waits for the last batch.
  Future<Map<String, Object?>> stop() async {
    _wall.stop();
    _heartbeat?.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);

    final build = _frames.map((f) => _ms(f.buildDuration)).toList()..sort();
    final raster = _frames.map((f) => _ms(f.rasterDuration)).toList()..sort();
    const budget = 1000 / 60;
    final janky = _frames
        .where((f) =>
            _ms(f.buildDuration) > budget || _ms(f.rasterDuration) > budget)
        .length;
    final gapsMs = _gaps.map((g) => g / 1000).toList()..sort();
    final blocked = gapsMs
        .where((g) => g > budget)
        .fold<double>(0, (sum, g) => sum + g - 4);
    final wallMs = _wall.elapsedMilliseconds;
    return {
      'wall_ms': wallMs,
      'frames': _frames.length,
      'fps': wallMs == 0 ? 0 : _round(_frames.length * 1000 / wallMs),
      'janky_frames': janky,
      'build_p50_ms': _round(_percentile(build, .5)),
      'build_p90_ms': _round(_percentile(build, .9)),
      'build_max_ms': _round(build.isEmpty ? 0 : build.last),
      'raster_p90_ms': _round(_percentile(raster, .9)),
      'raster_max_ms': _round(raster.isEmpty ? 0 : raster.last),
      'ui_max_stall_ms': _round(gapsMs.isEmpty ? 0 : gapsMs.last),
      'ui_stalls_over_50ms': gapsMs.where((g) => g > 50).length,
      'ui_blocked_pct':
          wallMs == 0 ? 0 : _round(blocked * 100 / wallMs.toDouble()),
      'rss_delta_mb':
          _round((ProcessInfo.currentRss - _rssStart) / (1024 * 1024)),
    };
  }
}

/// Runs [body] under a [PerfProbe] and returns the probe's metrics.
Future<Map<String, Object?>> measure(Future<void> Function() body) async {
  final probe = PerfProbe()..start();
  await body();
  return probe.stop();
}

/// Prints one result line, `IAC_PERF {json}`, for the report.
void reportPerf(String id, String scenario, Map<String, Object?> metrics) {
  print('IAC_PERF ${jsonEncode({'id': id, 'scenario': scenario, ...metrics})}');
}

/// Prints one result line, `IAC_CHECK {json}`, for the report.
void reportCheck(String id, Map<String, Object?> data) {
  print('IAC_CHECK ${jsonEncode({'id': id, ...data})}');
}

// ─── Log generation ──────────────────────────────────────────────────────────

/// Emits [count] logs in batches of [batch], one batch every [intervalMs],
/// through the example's module loggers, and waits until the console history
/// holds all of them.
Future<int> emitLogs(
  WidgetTester tester, {
  required int count,
  int batch = 50,
  int intervalMs = 16,
  String prefix = 'load',
  bool distinctErrors = false,
}) async {
  final loggers = [
    app.MicroFrontendApp.authModule.logger,
    app.MicroFrontendApp.paymentModule.logger,
    app.MicroFrontendApp.profileModule.logger,
    app.MicroFrontendApp.chatModule.logger,
  ];
  final target = console.history.length + count;
  final sw = Stopwatch()..start();
  var emitted = 0;
  while (emitted < count) {
    final n = (count - emitted).clamp(0, batch);
    for (var i = 0; i < n; i++) {
      final k = emitted + i;
      final logger = loggers[k % loggers.length];
      if (distinctErrors) {
        logger.logError(
          message: 'Order ${k * 7919} failed: gateway node${k % 97} '
              'returned code E${k * 31 % 1000} for account a$k',
          error: StateError('declined $k'),
        );
      } else if (k % 10 == 0) {
        logger.logError(
          message: '$prefix #$k request timeout',
          error: TimeoutException('timeout $k'),
          stackTrace: StackTrace.current,
        );
      } else if (k % 10 == 1) {
        logger.logWarning(message: '$prefix #$k slow response');
      } else {
        logger.logInfo('$prefix #$k processed item');
      }
    }
    emitted += n;
    await Future<void>.delayed(Duration(milliseconds: intervalMs));
  }
  await waitUntil(tester, () => console.history.length >= target,
      timeoutMs: 120000);
  return sw.elapsedMilliseconds;
}

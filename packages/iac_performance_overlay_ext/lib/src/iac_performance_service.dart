import 'dart:async';

import 'package:flutter/scheduler.dart';

import '../iac_performance_overlay_ext_platform_interface.dart';
import 'iac_performance_data.dart';

/// Tracks FPS, CPU, and memory in real time.
///
/// FPS is measured by driving a continuous post-frame callback loop so that
/// idle frames are still counted — identical to Flutter's own PerformanceOverlay
/// approach. Without this, Flutter stops rendering when the app is static and
/// the counter would incorrectly read 0–1 fps.
///
/// Because that loop keeps the app rendering, sampling runs only while
/// [stream] has listeners (the overlay is visible or the panel is open): it
/// starts with the first listener and stops when the last one cancels. Use
/// [sample] to read the metrics when nothing is listening.
class IacPerformanceService {
  late final _controller = StreamController<IacPerformanceData>.broadcast(
    onListen: start,
    onCancel: stop,
  );

  Stream<IacPerformanceData> get stream => _controller.stream;

  IacPerformanceData _latest = IacPerformanceData.zero;
  IacPerformanceData get latest => _latest;

  /// Whether the frame loop and the CPU/memory polling are running.
  bool get isRunning => _running;

  Timer? _pollTimer;
  bool _running = false;
  bool _sampledSinceStart = false;
  bool _frameCallbackScheduled = false;
  int _frameCount = 0;

  void start() {
    if (_running) return;
    _running = true;
    _sampledSinceStart = false;
    _frameCount = 0;
    _scheduleNextFrame();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), _onTick);
  }

  void stop() {
    _running = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void dispose() {
    stop();
    _controller.close();
  }

  /// Returns up-to-date metrics: the latest sample while sampling runs,
  /// otherwise a new sample taken over one second (then sampling stops
  /// again). Returns [latest] if no sample arrives within [timeout].
  Future<IacPerformanceData> sample({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (_running && _sampledSinceStart) return _latest;
    if (_controller.isClosed) return _latest;

    final next = Completer<IacPerformanceData>();
    final subscription = stream.listen((data) {
      if (!next.isCompleted) next.complete(data);
    });
    try {
      return await next.future.timeout(timeout, onTimeout: () => _latest);
    } finally {
      await subscription.cancel();
    }
  }

  // ---------------------------------------------------------------------------
  // FPS — continuous frame loop
  // ---------------------------------------------------------------------------

  void _scheduleNextFrame() {
    // A single pending callback: a stop and restart before it fires must not
    // start a second loop.
    if (_frameCallbackScheduled) return;
    _frameCallbackScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback(_onFrame);
    SchedulerBinding.instance.scheduleFrame();
  }

  void _onFrame(Duration _) {
    _frameCallbackScheduled = false;
    if (!_running) return;
    _frameCount++;
    _scheduleNextFrame();
  }

  // ---------------------------------------------------------------------------
  // CPU + memory — polled once per second
  // ---------------------------------------------------------------------------

  Future<void> _onTick(Timer _) async {
    final fps = _frameCount.toDouble();
    _frameCount = 0;

    final platform = IacPerformanceOverlayExtPlatform.instance;
    double cpuUsage = 0;
    Map<String, int>? memInfo;
    try {
      cpuUsage = await platform.getCpuUsage() ?? 0;
      memInfo = await platform.getMemoryInfo();
    } catch (_) {
      // Metrics unavailable on this platform: report zeros.
    }

    _latest = IacPerformanceData(
      fps: fps,
      cpuUsage: cpuUsage,
      usedMemory: memInfo?['usedMem'] ?? 0,
      totalMemory: memInfo?['totalMem'] ?? 0,
    );
    _sampledSinceStart = true;

    if (!_controller.isClosed) {
      _controller.add(_latest);
    }
  }
}

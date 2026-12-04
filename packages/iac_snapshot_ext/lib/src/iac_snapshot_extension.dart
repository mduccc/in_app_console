import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_console/in_app_console.dart';

import 'iac_snapshot_report.dart';
import 'iac_snapshot_widget.dart';

/// An [InAppConsoleExtension] that captures the console log history and the
/// data shared by other extensions into a single [IacSnapshotReport].
///
/// - Data owned by the console (log history, registered extensions) is read
///   via [InAppConsoleExtensionContext].
/// - Data owned by another extension is read from that extension via
///   [InAppConsoleExtension.captureData]. Extensions returning an empty map
///   are omitted from the report.
///
/// Example:
/// ```dart
/// InAppConsole.instance.registerExtension(IacSnapshotExtension());
/// ```
class IacSnapshotExtension extends InAppConsoleExtension {
  IacSnapshotExtension({
    this.maxSnapshots = 10,
    this.captureTimeout = const Duration(seconds: 3),
  }) : assert(maxSnapshots > 0, 'maxSnapshots must be greater than 0');

  /// Maximum number of snapshots kept in memory. When exceeded, the oldest
  /// snapshot is dropped.
  final int maxSnapshots;

  /// Maximum time to wait for each extension's `captureData()`.
  final Duration captureTimeout;

  InAppConsoleExtensionContext? _extensionContext;

  final ValueNotifier<List<IacSnapshotReport>> _snapshots =
      ValueNotifier(const []);

  /// Snapshots taken so far, newest first.
  ValueListenable<List<IacSnapshotReport>> get snapshots => _snapshots;

  @override
  String get id => 'iac_snapshot_ext';

  @override
  String get name => 'Snapshot';

  @override
  String get version => '1.0.0';

  @override
  String get description =>
      'Capture logs and extension data into a single report';

  @override
  Widget get icon => const Icon(Icons.camera_alt_outlined, color: Colors.black);

  @override
  void onInit(InAppConsoleExtensionContext extensionContext) {
    _extensionContext = extensionContext;
  }

  @override
  void onDispose() {
    _extensionContext = null;
    _snapshots.value = const [];
  }

  /// Captures a new snapshot, stores it at the top of [snapshots] and
  /// returns it.
  ///
  /// Throws a [StateError] if the extension is not registered with
  /// [InAppConsole].
  Future<IacSnapshotReport> capture() async {
    final context = _extensionContext;
    if (context == null) {
      throw StateError(
        'IacSnapshotExtension must be registered with InAppConsole before capturing.',
      );
    }

    final capturedAt = DateTime.now();
    final logs = List<InAppLoggerData>.unmodifiable(context.history);
    final others = context.extensions.where((ext) => ext.id != id);
    final entries = await Future.wait(others.map(_captureExtension));

    final report = IacSnapshotReport(
      capturedAt: capturedAt,
      logs: logs,
      extensionData: Map.unmodifiable(
        Map.fromEntries(entries.where((entry) => entry.value.isNotEmpty)),
      ),
    );

    _snapshots.value =
        List.unmodifiable([report, ..._snapshots.value].take(maxSnapshots));
    return report;
  }

  /// Removes all snapshots from memory.
  void clearSnapshots() {
    _snapshots.value = const [];
  }

  Future<MapEntry<String, Map<String, dynamic>>> _captureExtension(
    InAppConsoleExtension extension,
  ) async {
    try {
      final data = await extension.captureData().timeout(captureTimeout);
      return MapEntry(extension.id, _freeze(data));
    } catch (error) {
      return MapEntry(extension.id, {'error': error.toString()});
    }
  }

  /// Deep-copies [data] through a JSON round trip, so later changes made by
  /// the owning extension do not alter the snapshot, and values that are not
  /// JSON-encodable are converted.
  static Map<String, dynamic> _freeze(Map<String, dynamic> data) {
    final encoded = jsonEncode(
      data,
      toEncodable: IacSnapshotReport.toEncodableFallback,
    );
    return jsonDecode(encoded) as Map<String, dynamic>;
  }

  @override
  Widget buildWidget(BuildContext context) {
    return IacSnapshotWidget(extension: this);
  }
}

import 'dart:convert';

import 'package:in_app_console/in_app_console.dart';

/// A point-in-time diagnostic report produced by
/// [IacSnapshotExtension.capture].
///
/// It contains a copy of the console log history and the data shared by
/// other extensions via [InAppConsoleExtension.captureData] at the moment the
/// snapshot was taken.
class IacSnapshotReport {
  const IacSnapshotReport({
    required this.capturedAt,
    required this.logs,
    required this.extensionData,
  });

  /// The moment the snapshot was taken.
  final DateTime capturedAt;

  /// Copy of the console log history at [capturedAt], oldest first.
  final List<InAppLoggerData> logs;

  /// Data shared by other extensions, keyed by extension id.
  ///
  /// Extensions that returned an empty map are omitted. When an extension's
  /// `captureData()` throws or times out, its value is `{'error': '<reason>'}`.
  final Map<String, Map<String, dynamic>> extensionData;

  /// Number of logs of the given [type].
  int countOf(InAppLoggerType type) =>
      logs.where((log) => log.type == type).length;

  /// JSON representation of this report.
  Map<String, dynamic> toJson() => {
        'captured_at': capturedAt.toIso8601String(),
        'logs': logs.map(_logToJson).toList(),
        'extensions': extensionData,
      };

  /// Indented JSON string of this report.
  String toJsonString() =>
      const JsonEncoder.withIndent('  ', toEncodableFallback).convert(toJson());

  static Map<String, dynamic> _logToJson(InAppLoggerData log) => {
        'timestamp': log.timestamp.toIso8601String(),
        'type': log.type.name,
        if (log.label != null) 'label': log.label,
        'message': log.message,
        if (log.error != null) 'error': log.error.toString(),
        if (log.stackTrace != null) 'stack_trace': log.stackTrace.toString(),
      };

  /// Converts a value that is not JSON-encodable into an encodable one.
  static Object? toEncodableFallback(dynamic value) =>
      value is DateTime ? value.toIso8601String() : value.toString();
}

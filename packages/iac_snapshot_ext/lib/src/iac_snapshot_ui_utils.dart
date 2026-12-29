import 'package:material_ui/material_ui.dart';
import 'package:in_app_console/in_app_console.dart';

String _two(int value) => value.toString().padLeft(2, '0');

/// Formats [time] as `HH:mm:ss`.
String formatTime(DateTime time) =>
    '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';

/// Formats [time] as `yyyy-MM-dd HH:mm:ss`.
String formatDateTime(DateTime time) =>
    '${time.year}-${_two(time.month)}-${_two(time.day)} ${formatTime(time)}';

/// `1 log`, `2 logs`, `0 logs`.
String pluralize(int count, String noun) =>
    '$count $noun${count == 1 ? '' : 's'}';

/// Color of a log type, consistent with the console screen.
Color logTypeColor(InAppLoggerType type) {
  switch (type) {
    case InAppLoggerType.info:
      return Colors.green;
    case InAppLoggerType.warning:
      return Colors.orange;
    case InAppLoggerType.error:
      return Colors.red;
  }
}

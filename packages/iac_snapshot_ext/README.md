# Snapshot Extension for In-App Console

A Flutter package that adds diagnostic snapshots to the [in_app_console](https://pub.dev/packages/in_app_console) package. One tap freezes the console log history and the data shared by other extensions into a single report, which you can inspect in the console or copy as JSON.

## What does it do?

- Captures a point-in-time `IacSnapshotReport` containing:
  - a copy of the console log history
  - the data shared by every other registered extension via `InAppConsoleExtension.captureData()`, keyed by extension id
- Keeps the latest snapshots in memory (newest first, capped by `maxSnapshots`)
- Shows each snapshot's summary, extension data and logs, and copies the full report as JSON

Each extension's `captureData()` is isolated: if it throws or exceeds `captureTimeout`, its entry contains `{'error': '<reason>'}` and the rest of the snapshot is still captured. Extensions that return an empty map (the default) are omitted.

## Register the extension

```dart
InAppConsole.instance.registerExtension(IacSnapshotExtension());
```

Optional configuration:

```dart
IacSnapshotExtension(
  maxSnapshots: 10,                          // snapshots kept in memory
  captureTimeout: const Duration(seconds: 3), // per-extension captureData() timeout
);
```

## Capture programmatically

```dart
final snapshotExtension = IacSnapshotExtension();
InAppConsole.instance.registerExtension(snapshotExtension);

// Later, e.g. when an unexpected error occurs:
final report = await snapshotExtension.capture();
debugPrint(report.toJsonString());
```

## Share data from your own extension

Override `captureData()` and return JSON-encodable values (`String`, `num`, `bool`, `null`, `List`, `Map<String, dynamic>`):

```dart
class MyExtension extends InAppConsoleExtension {
  // ...

  @override
  Future<Map<String, dynamic>> captureData() async => {
        'current_user': _userId,
        'feature_flags': _flags,
      };
}
```

Values that are not JSON-encodable are converted (`DateTime` to ISO-8601, other objects via `toString()`).

## Report format

```json
{
  "captured_at": "2026-12-04T21:30:00.000",
  "logs": [
    {
      "timestamp": "2026-12-04T21:29:58.120",
      "type": "error",
      "label": "Payment",
      "message": "Payment failed",
      "error": "Exception: timeout"
    }
  ],
  "extensions": {
    "com.example.my_extension": {
      "current_user": "42",
      "feature_flags": ["new_checkout"]
    }
  }
}
```

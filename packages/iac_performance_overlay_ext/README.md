# Performance Overlay Extension for In-App Console

A Flutter plugin that adds a real-time performance overlay to the [in_app_console](https://pub.dev/packages/in_app_console) package. Monitor FPS, CPU usage, and memory consumption directly on top of your app.

## What does it do?

This extension provides a draggable floating overlay that displays live performance metrics — frames per second, app CPU usage as a percentage of total device capacity, and app memory used versus total device RAM. An ON/OFF toggle in the console panel controls the overlay visibility, and the setting is persisted across app launches via `shared_preferences`.

## Screenshot

<img src="https://raw.githubusercontent.com/mduccc/in_app_console/fd305f4687f6ca2033e940e2359556061eaed384/packages/iac_performance_overlay_ext/screenshot/iac_performance_overlay_ext.png" width=35%>

## Register the extension

```dart
final performanceExt = IacPerformanceOverlayExtension();

// Register the extension with the console
InAppConsole.instance.registerExtension(performanceExt);

// Wrap your app in MaterialApp.builder to show the overlay
MaterialApp(
  navigatorKey: _navigatorKey,
  builder: (context, child) => IacPerformanceOverlayWidget(
    service: performanceExt.service,
    overlayVisible: performanceExt.overlayVisible,
    child: InAppConsoleBubble(
      navigatorKey: _navigatorKey,
      child: child!,
    ),
  ),
  ...
);
```

## Shared data

Implements `captureData()`, so other extensions (e.g. [iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext)) can read:

| Key | Description |
| --- | --- |
| `fps` | Frames per second |
| `cpu_usage_percent` | CPU usage (0–100) |
| `used_memory_bytes`, `total_memory_bytes` | App memory in use and total device memory |
| `overlay_visible` | Whether the overlay is shown |

Metrics are sampled only while the overlay is visible or the panel is open, so the extension does not keep the app rendering otherwise. When neither is open, `captureData()` first takes a new sample, which takes about one second.

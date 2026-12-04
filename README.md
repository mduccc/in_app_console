## Table of Contents

- [Table of Contents](#table-of-contents)
- [Overview](#overview)
- [Designed for Micro-frontend architecture](#designed-for-micro-frontend-architecture)
- [Screenshots](#screenshots)
- [Usage](#usage)
  - [1. Add dependency](#1-add-dependency)
  - [2. Import the package](#2-import-the-package)
  - [3. Create logger and add to console](#3-create-logger-and-add-to-console)
  - [4. Log messages](#4-log-messages)
  - [5. Show console screen](#5-show-console-screen)
  - [6. Use the floating bubble (optional)](#6-use-the-floating-bubble-optional)
- [Extension System](#extension-system)
  - [Using Extensions](#using-extensions)
    - [Official Extensions](#official-extensions)
  - [Creating Custom Extensions](#creating-custom-extensions)
  - [Extension Lifecycle](#extension-lifecycle)
  - [Extension Guidelines](#extension-guidelines)
- [Roadmap](#roadmap)

---

## Overview

In-app console for real-time log viewing. Bridges developers and testers with unified logging across micro-frontend modules. Extensible with custom plugins.

## Designed for Micro-frontend architecture
```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│              Flutter App with Micro-frontend architecture                           │
├─────────────────────────────────────────────────────────────────────────────────────┤
│ [Auth Module]     [Payment Module]     [Profile Module]     [Chat Module]           │
│     Logger            Logger             Logger             Logger                  │
│ setLabel('Auth')  setLabel('Payment')  setLabel('Profile')  setLabel('Chat')        │
│      │                 │                  │                 │                      │
│      └─────────────────┼──────────────────┼─────────────────┘                      │
│                        │                  │                                        │
│                        ▼                  ▼                                        │
├─────────────────────────────────────────────────────────────────────────────────────┤
│                       [Platform Application]                                       │
│                        InAppConsole (Central)                                      │
│                                                                                     │
│    Registered Loggers with Tags: [Auth, Payment, Profile, Chat]                    │
│                                                                                     │
│    Unified History with Tags:                                                      │
│    • [Auth] User login                                                             │
│    • [Payment] Payment failed                                                      │
│    • [Profile] Profile updated                                                     │
│    • [Chat] Message sent                                                           │
│                              │                                                     │
│                              ▼                                                     │
├─────────────────────────────────────────────────────────────────────────────────────┤
│                         Console UI Screen                                          │
│                                                                                     │
│    Tagged Log Display:                                                             │
│    14:23 [Auth] User login successful                                              │
│    14:24 [Payment] Payment gateway timeout                                         │
│    14:25 [Profile] Profile image uploaded                                          │
│    14:26 [Chat] Message sent                                                       │
│                                                                                     │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

## Screenshots

<img src="https://raw.githubusercontent.com/mduccc/in_app_console/fd305f4687f6ca2033e940e2359556061eaed384/screenshots/list.png" alt="Log List" width="30%"/> <img src="https://raw.githubusercontent.com/mduccc/in_app_console/fd305f4687f6ca2033e940e2359556061eaed384/screenshots/detail.png" alt="Log Detail" width="30%"/><img src="https://raw.githubusercontent.com/mduccc/in_app_console/fd305f4687f6ca2033e940e2359556061eaed384/screenshots/extension_list.png" alt="Extensions List" width="30%"/>
## Usage

### 1. Add dependency
```yaml
dependencies:
  in_app_console: ^3.2.0
```

### 2. Import the package
Add the following import to your Dart files where you want to use the in-app console:

```dart
import 'package:in_app_console/in_app_console.dart';
```

### 3. Create logger and add to console
```dart
/// Create logger
final logger = InAppLogger();
logger.setLabel('Chat module'); // Optional: set a label

// Enable console (typically only in debug/development mode)
InAppConsole.kEnableConsole = true;

/// Add logger to console
InAppConsole.instance.addLogger(logger);
```

### 4. Log messages
```dart
// Info logs
logger.logInfo('User logged in successfully');

// Warning logs
logger.logWarning(message: 'Low storage space');

// Error logs
logger.logError(
  message: 'Failed to load data',
  error: error,
  stackTrace: stackTrace,
);
```

Labels appear in the filter sheet for per-module filtering.

### 5. Show console screen
```dart
// Using InAppConsole helper method
InAppConsole.instance.openConsole(context);
```

### 6. Use the floating bubble (optional)

`InAppConsoleBubble` is a draggable floating button that opens the console on tap and auto-snaps to the nearest edge on release. It is hidden when `InAppConsole.kEnableConsole` is `false`.

Place it in `MaterialApp.builder` with the same `navigatorKey`:

```dart
final _navigatorKey = GlobalKey<NavigatorState>();

MaterialApp(
  navigatorKey: _navigatorKey,
  builder: (context, child) => InAppConsoleBubble(
    navigatorKey: _navigatorKey,
    child: child!,
  ),
)
```

## Extension System

The in-app console supports a powerful extension system that allows you to add custom functionality without modifying the core package. Extensions can add features like log statistics, log export, network inspection, database viewing, or any custom tooling you need.

### Using Extensions

#### Official Extensions

Several official extensions are available on pub.dev:

- **[iac_export_logs_ext](https://pub.dev/packages/iac_export_logs_ext)** - Export console logs to files
- **[iac_network_inspector_ext](https://pub.dev/packages/iac_network_inspector_ext)** - Inspect HTTP/HTTPS network requests made via Dio
- **[iac_statistics_ext](https://pub.dev/packages/iac_statistics_ext)** - View log statistics and analytics
- **[iac_device_info_ext](https://pub.dev/packages/iac_device_info_ext)** - Display device information (platform, OS version, model, RAM, architecture)
- **[iac_route_tracker_ext](https://pub.dev/packages/iac_route_tracker_ext)** - Track navigation routes, route stack, and payloads
- **[iac_performance_overlay_ext](https://pub.dev/packages/iac_performance_overlay_ext)** - Monitor FPS, CPU usage, and memory consumption via a draggable floating overlay
- **[iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext)** - Capture logs and data shared by other extensions into a single point-in-time report, copyable as JSON

To use an extension, add it to your `pubspec.yaml` and register it with the console:

```dart
// Register extension
InAppConsole.instance.registerExtension(LogStatisticsExtension());

// Unregister when no longer needed (optional)
final extension = LogStatisticsExtension();
InAppConsole.instance.registerExtension(extension);
// Later...
InAppConsole.instance.unregisterExtension(extension);
```

Extensions are displayed in the Extensions screen, accessible from the console UI. Each extension provides its own UI widget and functionality.

### Creating Custom Extensions

You can create custom extensions by implementing the `InAppConsoleExtension` abstract class:

```dart
import 'package:flutter/material.dart';
import 'package:in_app_console/in_app_console.dart';

/// Sample extension that displays log statistics and analytics.
class LogStatisticsExtension extends InAppConsoleExtension {
  @override
  String get id => 'com.example.log_statistics';

  @override
  String get name => 'Log Statistics';

  @override
  String get version => '1.0.0';

  @override
  String get description => 'View log statistics and analytics';

  @override
  Widget get icon => const Icon(Icons.analytics_outlined);

  late InAppConsoleExtensionContext _extensionContext;

  @override
  void onInit(InAppConsoleExtensionContext extensionContext) {
    // Initialize resources, set up listeners
    _extensionContext = extensionContext;
    debugPrint('[$name] Extension initialized');
  }

  @override
  void onDispose() {
    // Clean up resources
    debugPrint('[$name] Extension disposed');
  }

  @override
  Widget buildWidget(BuildContext context) {
    final logs = _extensionContext.history;

    // Calculate statistics
    final totalLogs = logs.length;
    final infoCount = logs.where((log) => log.type == InAppLoggerType.info).length;
    final warningCount = logs.where((log) => log.type == InAppLoggerType.warning).length;
    final errorCount = logs.where((log) => log.type == InAppLoggerType.error).length;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Log Statistics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 16),
            Text('Total Logs: $totalLogs'),
            Text('Info: $infoCount'),
            Text('Warnings: $warningCount'),
            Text('Errors: $errorCount'),
          ],
        ),
      ),
    );
  }
}
```

### Extension Lifecycle

1. **Registration**: Call `InAppConsole.instance.registerExtension(extension)`
2. **Initialization**: `onInit()` is called when the extension is registered
3. **Rendering**: `buildWidget()` is called to render the extension's UI
4. **Cleanup**: `onDispose()` is called when the extension is unregistered

### Extension Guidelines

- **Unique IDs**: Use reverse domain notation (e.g., `com.yourcompany.extension_name`)
- **Custom Icons**: Provide a custom icon widget (Icon, Image, etc.) to visually identify your extension
- **Widget Building**: Keep extensions performant and avoid heavy operations in `buildWidget()`
- **Access Console Data**: Use the `InAppConsoleExtensionContext` provided in `onInit()` to access data owned by the console: `extensionContext.stream`, `extensionContext.history` and `extensionContext.extensions`
- **Share Extension Data**: Override `captureData()` to expose a JSON-encodable copy of your extension's own data; other extensions read it via `extensionContext.extensions` (e.g. [iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext))
- **Context Access**: Use the provided `BuildContext` in `buildWidget()` for theming and navigation

## Roadmap

~~Support plugging extensions into the in-app console~~ **Completed in v2.0.0**

Extension packages:
- [x] **[iac_export_logs_ext](https://pub.dev/packages/iac_export_logs_ext)** **Published** - Export console logs to files
- [x] **[iac_network_inspector_ext](https://pub.dev/packages/iac_network_inspector_ext)** **Published** - Inspect HTTP/HTTPS network requests made via Dio, view request/response details, and copy as CURL
- [x] **[iac_statistics_ext](https://pub.dev/packages/iac_statistics_ext)** **Published** - View log statistics and analytics
- [x] **[iac_device_info_ext](https://pub.dev/packages/iac_device_info_ext)** **Published** - Display device information (platform, OS version, model, RAM, architecture)
- [x] **[iac_route_tracker_ext](https://pub.dev/packages/iac_route_tracker_ext)** **Published** - Track navigation routes, route stack, and payloads
- [x] **[iac_performance_overlay_ext](https://pub.dev/packages/iac_performance_overlay_ext)** **Published** - Monitor FPS, CPU usage, and memory consumption via a draggable floating overlay
- [x] **[iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext)** - One-tap diagnostic snapshot that freezes the console logs and the data shared by other extensions at the captured moment into a single report, copyable as JSON

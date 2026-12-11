# Network Inspector Extension for In-App Console

A Flutter plugin that adds network inspection functionality to the [in_app_console](https://pub.dev/packages/in_app_console) package. Inspect HTTP/HTTPS network requests made via Dio directly within your Flutter app UI.

## What does it do?

This extension captures and displays all network requests from your Dio instances, allowing you to view request/response details, headers, timing, and copy requests as CURL commands.

## Screenshots

<img src="https://github.com/mduccc/in_app_console/blob/fd305f4687f6ca2033e940e2359556061eaed384/packages/iac_network_inspector_ext/screenshots/preview.png?raw=true" width=35%> <img src="https://github.com/mduccc/in_app_console/blob/fd305f4687f6ca2033e940e2359556061eaed384/packages/iac_network_inspector_ext/screenshots/list.png?raw=true" width=35%>

<img src="https://github.com/mduccc/in_app_console/blob/fd305f4687f6ca2033e940e2359556061eaed384/packages/iac_network_inspector_ext/screenshots/detail.png?raw=true" width=35%>

## Register the extension

```dart
// Create the network inspector extension
final networkInspector = IacNetworkInspectorExt();

// Register the extension
InAppConsole.instance.registerExtension(networkInspector);

// Add your Dio instances with tags
networkInspector.addDio(DioWrapper(
  dio: yourDioInstance,
  tag: 'Payment API',
));
```

The inspector keeps every request, with its headers and body. The list shows only the requests on screen and filters as you type, and the detail screen lays out a body line by line, so both stay smooth with a long history. To keep only the latest requests and drop older ones:

```dart
final networkInspector = IacNetworkInspectorExt(maxHistory: 500);
```

## Shared data

Implements `captureData()`, so other extensions (e.g. [iac_snapshot_ext](https://pub.dev/packages/iac_snapshot_ext)) can read:

| Key | Description |
| --- | --- |
| `total_requests`, `failed_requests` | Request totals |
| `requests` | Latest 50 requests, oldest first: `tag`, `method`, `url`, `status_code`, `duration_ms`, `sent_time`, `error` |

Headers and bodies are excluded because they may contain credentials or personal data.

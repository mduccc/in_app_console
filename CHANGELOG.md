## 4.0.0

* **BREAKING:** classes that `implements` (rather than `extends`) `InAppConsoleExtension` or `InAppConsoleExtensionContext` must implement the new member (`captureData()` or `extensions`). Classes that `extends` `InAppConsoleExtension` need no change
* **BREAKING:** official extensions must be upgraded together with this version: `iac_performance_overlay_ext` to `^2.0.0`, the others to `^3.0.0` (`iac_snapshot_ext` is new and starts at `1.0.0`)
* Added `InAppConsoleExtension.captureData()` — optional, returns a `Future<Map<String, dynamic>>` (JSON-encodable, default `{}`) so an extension can share its own data with other extensions
* Added `InAppConsoleExtensionContext.extensions` — read-only list of registered extensions, in registration order
* Fix the console freezing when opened with a long history (e.g. 8 s with 10,000 logs): the log list is now anchored at its bottom and lays out only the visible logs, instead of scrolling to the end, which laid out every log
* Documented that an extension can be registered again after it was unregistered: `onInit` is called again on the same instance, so `onDispose` should keep the instance usable

## 3.1.1

* Copy icon in log list animates to a checkmark for 2 seconds after copying, then resets
* Removed snackbar notification on copy

## 3.1.0

* Added label filter — filter logs by module label via the filter sheet
* Filter sheet replaces inline filter chips; badge shows active filter count
* Added `labels` getter to `InAppConsoleInternal`
* UI redesign across console, detail, and extensions screens

## 3.0.1
* Added `iac_performance_overlay_ext` to official extensions list in README

## 3.0.0
* Added `InAppConsoleBubble` — a draggable floating button that opens the console on tap
  * Auto-snaps to the nearest horizontal edge on release
  * Hidden automatically when `InAppConsole.kEnableConsole` is `false`
  * Configurable size (`bubbleSize`) and edge margin (`edgeMargin`)
* Update minimum Dart SDK version requirement to `3.5`

## 2.0.2

### Improvements
* Adjusted extension details sheet size for better UX (initialChildSize: 0.85, maxChildSize: 0.85)
* Code cleanup: removed unused imports across multiple files

### Documentation
* Updated README with extension package information and examples
* Updated LICENSE copyright year to 2025

## 2.0.1
* Removed "Widget Preview" label and preview container wrapper

## 2.0.0

### Breaking Changes
* **BREAKING:** Renamed `clearHistory()` to `clearLogs()` - Update your code to use the new method name

### New Features
* Added extension system for custom functionality via `InAppConsoleExtension`
* Added `registerExtension()` and `unregisterExtension()` methods
* Added `InAppConsoleExtensionContext` for extension data access

### Improvements
* UI improvements and bug fixes

## 1.1.0
* Added `InAppConsole.kEnableConsole` flag
* Changed `error` property data type:
```
void logError({
    required String message,
    Error? error,
    StackTrace? stackTrace,
  });
```

to 

```
void logError({
    required String message,
    Object? error,
    StackTrace? stackTrace,
  });
```

## 1.0.1
* Refactor logging method names in README and implementation files to use 'logWarning' for consistency across the codebase.

## 1.0.0
* Add meta data.
  
## 0.0.1

* Initial release.

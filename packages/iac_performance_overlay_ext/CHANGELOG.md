## 2.0.0

* **BREAKING:** Requires in_app_console `^4.0.0`
* **BREAKING:** Registering the extension no longer starts `IacPerformanceService`: `latest` is updated only while `stream` has a listener or after calling `start()`; use `sample()` to read the metrics otherwise
* Implement `captureData()` — shares the latest FPS, CPU and memory metrics and overlay visibility with other extensions (e.g. `iac_snapshot_ext`)
* Added `IacPerformanceData.toJson()`
* Fix the extension keeping the app rendering continuously once registered: metrics are now sampled only while the overlay is visible or the panel is open
* `captureData()` takes a new sample (about one second) when neither the overlay nor the panel is sampling
* Added `IacPerformanceService.isRunning` and `IacPerformanceService.sample()`
* Fix the extension failing when registered again after being unregistered (`ValueNotifier` used after being disposed); unregistering now hides the overlay
* Fix layout overflow of the metrics with large text sizes

## 1.1.1

* Bump in_app_console dependency to ^3.1.1

## 1.1.0

* UI redesign

## 1.0.0

* Initial release: real-time FPS, CPU usage, and memory overlay with in-console panel.

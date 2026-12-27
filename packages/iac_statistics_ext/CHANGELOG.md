## 3.0.0

* **BREAKING:** Requires in_app_console `^4.0.0`
* Implement `captureData()` — shares log counts by type, the most frequent warning/error groups and module health with other extensions (e.g. `iac_snapshot_ext`)
* Added `LogAnalytics.topErrorGroups()`
* Fix `iac_stats_logs.jsonl` being corrupted and logs being lost during log bursts: file writes are now queued and batched, and the file is compacted to the latest 500 logs once it reaches 1,000 lines (previously every log after the 500th rewrote the whole file concurrently with other writes)
* Fix the in-memory history growing beyond 500 logs
* Fix the extension failing when registered again after being unregistered (`Bad state: Cannot add new events after calling close`); logs written while it was unregistered are now recorded once
* The panel recomputes the statistics at most every 500 ms while logs keep arriving, instead of on every log, which caused jank during log bursts
* Fix layout overflow with large text sizes

## 2.1.1

* Bump in_app_console dependency to ^3.1.1

## 2.1.0

* Persistent log history — saved to device storage, survives restarts, capped at 500 entries
* Added Log Timeline — bar chart of activity over time, auto-scales bucket size
* Added Top Repeated Issues — groups errors/warnings by similarity (TF-IDF or Pattern algorithm, switchable)
* Added Module Health — ranks modules by error ratio, colour-coded
* Added Overview section with total/info/warning/error counts
* UI redesign

## 2.0.1

* Bump patch version.

## 2.0.0

* Update `in_app_console` dependency to `^3.0.0`.

## 1.0.2

* Corrected extension version string to match package version.

## 1.0.1

* Fixed repository URL in pubspec.yaml to include correct packages directory path.
* Updated in_app_console dependency to ^2.0.2.

## 1.0.0

* Initial release.

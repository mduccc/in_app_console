## 1.0.0

* Initial release
* Capture console logs and data shared by other extensions via `InAppConsoleExtension.captureData()` into a single `IacSnapshotReport`
* Per-extension timeout and error isolation — a failing extension never breaks the snapshot
* In-memory snapshot list (newest first, capped by `maxSnapshots`)
* Snapshot detail screen with summary, extension data and logs; copy the report as JSON

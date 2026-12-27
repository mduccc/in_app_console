## 3.0.0

* **BREAKING:** Requires in_app_console `^4.0.0`
* Implement `captureData()` — shares request totals and a summary of the latest 50 requests with other extensions (e.g. `iac_snapshot_ext`); headers and bodies are excluded
* Fix request `sentTime`, which recorded the time the response arrived instead of the time the request was sent
* Added `IacNetworkInspectorExt(maxHistory: ...)` to keep only the latest requests; every request is kept by default, as before
* The request list stays smooth with thousands of requests: it is updated as requests arrive instead of copying and filtering the whole history on every rebuild, and the search filters once typing pauses, narrowing the previous results as the query grows
* Fix the Tag and Method filters not offering the tags and methods of requests captured while the list is open
* The detail screen formats a body once, in another isolate when it may be large, and lays it out line by line, so that opening a large body no longer blocks the UI; added a Copy body button
* Fix requests no longer being captured after the extension is registered again
* Fix layout overflow of the filters and the request list with large text sizes

## 2.1.1

* Bump in_app_console dependency to ^3.1.1

## 2.1.0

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

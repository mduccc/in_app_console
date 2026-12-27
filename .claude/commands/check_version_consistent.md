---
description: Check that package versions are consistent and that each version bump matches its changes since pub.dev (breaking changes included)
---

Check two separate things and report both. Consistent numbers can still be the wrong numbers: 3.2.0 once passed the consistency check 22/22 although it was breaking and had to become 4.0.0.

## 1. Consistency

Run `bash scripts/check_version_consistent.sh` from the repository root.

- Exit code 0: confirm that all versions are consistent.
- Non-zero: list every ❌ line and explain what needs to be fixed (which file and what value it should be updated to).

## 2. Bump level against pub.dev

Run `bash scripts/check_breaking_change.sh` from the repository root (needs network, about 10 seconds). It compares with the versions **published on pub.dev**, not with git tags or the previous commit, and analyzes the published extensions against the local `in_app_console`.

- List every ❌ line with the version the package should have.
- "could not download" or "could not analyze" means the check did not run for that package. Report it as not checked, not as passed.

The script cannot see every breaking change. For each package whose `lib/` changed, diff it against the published sources (path printed at the end of the output) and choose the level:

| Level | When |
|---|---|
| major | A public member is removed, renamed or has an incompatible signature; a member is added to a public abstract class that others can `implements` (e.g. `InAppConsoleExtension`, `InAppConsoleExtensionContext`), even with a default body, because the default only reaches classes that `extends` it; documented behavior changes so that existing code gets a different result; an extension requires a new `in_app_console` major |
| minor | Public API is added and existing code is unaffected |
| patch | Bug fixes, UI or dependency updates only, with no new public API |

Only symbols exported from `lib/<package>.dart` are public API. A package that is not on pub.dev yet keeps its first version.

## 3. Report

Give a table with package, published version, local version, correct version and reason. For each breaking change, state who breaks and how: which upgrade path (e.g. upgrading only `in_app_console` while `pubspec.lock` keeps an old extension) and the resulting error.

Do not change any version unless the user asks. When renumbering, update for each package `pubspec.yaml`, the top `CHANGELOG.md` entry (mark breaking changes with `**BREAKING:**`) and `String get version`; also the `in_app_console` constraint in every extension and in `README.md`, and the current version in `CLAUDE.md`. Then run both scripts again.

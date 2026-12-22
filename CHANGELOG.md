# Changelog

## Unreleased

### Added

- The visit form lists the five most recent shops, so a repeat visit takes four taps and no typing.
- The visits page shows how many visits from earlier days are still waiting for demo sync.
- A "Clear search and filters" button appears when no visits match.
- Dark theme that follows the device setting.

### Changed

- Visit outcomes are shown as three one-tap options instead of a dropdown.
- Save stays at the bottom of the form, above the keyboard. On very short screens it scrolls with the form.
- Tapping anywhere on a visit card opens it for editing.
- Visits waiting for sync and visits that need a follow-up stand out on the list.
- Retry shows progress and the result, and is disabled when nothing is waiting.
- The "Waiting for sync" filter is now called "Waiting".
- The list refreshes once per sync pass instead of after every synced visit.

### Fixed

- A new visit is no longer hidden by an active search or filter.
- Form errors clear as soon as the field is corrected, and a failed Save scrolls to the first field to fix.
- Leaving an edited visit asks "Discard changes?" instead of "Discard this visit?".
- The visit count is correct for a single visit, while loading, and when filtered.
- Each edit button names its shop for screen readers.

### Internal

- `LocalApiClient` implements `SyncGateway` directly. Removed `ApiClient`, `ApiRoutes` and `VisitSyncGateway`.
- Added tests for day boundaries and reopening the SQLite database, failed saves, retry results and the four-tap flow.

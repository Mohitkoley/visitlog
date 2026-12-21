# VisitLog

A small Flutter app for logging shop visits without a network connection. Visits are saved in SQLite before sync is attempted, and today's visits show their sync status.

## Run

Install Flutter and the platform tools, start an Android emulator or iOS simulator, then run:

```sh
flutter run
```

Select the mobile device if prompted. To check the project, run `flutter analyze` and `flutter test`.

## Sync demonstration

Sync copies each visit to a separate table in the same local SQLite database; there is no server or network request. Open **Demo options** in the top-right menu and select **Simulate sync failure** to leave visits pending. Turn it off there or tap **Retry** to retry. The app also retries on launch, resume, after a save, and every 30 seconds while active. Older pending visits are retried too. The demo setting resets when the app restarts.

A synced label means the local demonstration copy succeeded, not that a remote service has received or backed up the visit. Data persists across app restarts, but uninstalling the app removes its database. Background sync is not supported.

## Next improvement

Replace the stub with a real endpoint that uses the stable visit ID as an idempotency key, so retries cannot create duplicates after an uncertain response.

## Architecture

The visit domain defines the model and storage/sync contracts. `core/database` opens SQLite; the visit repository and mapper extensions handle persistence. `core/network` defines the API client contract and routes; the visit sync gateway uses the local API client, which simulates a remote service in SQLite. The `/visits` route and its payload are a demo contract, not a connected HTTP endpoint. A Riverpod `Notifier` manages immutable screen state and lifecycle, and `SyncService` serializes retries. Presentation screens compose smaller widgets, with visit cards built lazily. Riverpod disposes the notifier when it is no longer observed, cancelling its timer and observer and stops starting new sync work; an already accepted visit is still marked synced.

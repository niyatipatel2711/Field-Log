# FieldLog

A two-screen Flutter app for recording shop visits on Android and iOS. Built with Codex using Flutter 3.44.9 and Dart 3.12.2.

## Run

Start an Android emulator or iPhone simulator, or connect a device. With Flutter and the corresponding platform toolchain installed, run this in the project root.

```sh
flutter run
```

Flutter resolves dependencies on first run. No API key or server is needed. If several devices are connected, choose one at the prompt.

## Try it offline

1. Turn on **Simulate offline** on Today’s visits.
2. Tap **Log visit**, enter a shop, select an outcome and optionally add a note. Save it and check the **Pending** status.
3. Tap **Retry** while offline. The saved visit stays in the list.
4. Turn off the switch to see **Synced**. Alternatively, force close while pending and relaunch on the same device. The demo switch resets on launch so the pending visit retries automatically.

The endpoint is an in-memory stub. The switch models a connection failure even when the phone has service. Airplane mode alone does not affect this stub. Only the phone stores a durable copy.

## How a save works

- `lib/log_visit.dart` validates the form and keeps the draft open if a write fails.
- `lib/sqlite_store.dart` uses sqflite to store visits in `field_log.db` in application support. Each visit has a UUID primary key, a timestamp and a sync flag. Acknowledgements update only that flag. When the database is created, a transaction imports the previous version's JSON files once and leaves them untouched. Upgrade in place to keep the same app data.
- `lib/visits_cubit.dart` treats unsynced records as the queue. A single pass sends pending visits from every date. It commits the acknowledgement before showing Synced and merges it by ID so a concurrent save survives. Retries use the same UUID. A production endpoint would need to deduplicate that ID.
- `lib/main.dart` shows today in local time, newest first. It triggers sync on launch, resume and every ten seconds in the foreground. Saving, reconnecting and tapping Retry also trigger a pass. Visits added during a pass wait for the next one.

## Checks

```sh
flutter analyze
flutter test
flutter test integration_test/storage_test.dart
```

The last command needs a device or simulator and checks migration and persistence after reopening SQLite. The other tests cover restart recovery across dates, overlapping sync calls, form validation, failed local writes, simulated reconnection and automatic retry after an acknowledgement cannot be saved.

## What I would change next

Query only today's visits and outstanding uploads instead of loading the entire database at startup. Refresh that selection when the local date changes. Background sync, photos and a screen recording are outside this version.

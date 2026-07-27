# Order Manager (Offline-First)

A 4-screen order management app: list (with filtering), detail, status update,
and settings. Built against a mock API so sync logic can be tested
deterministically without a real backend.

_Built for Digital Heroes Training Task — digitalheroesco.com_

## Screens
- **Order list** — filterable by status, shows a sync-status dot per row (green
  = synced, orange = pending, red = conflict), pull-to-refresh triggers sync.
- **Order detail / status update** — change status via chips; surfaces a
  conflict banner if the record needs resolution.
- **Settings** — pending-sync count, manual "Sync now".

## State management: ChangeNotifier + InheritedNotifier (Flutter SDK only)

No third-party state package — this app uses only what ships in the Flutter
SDK itself (`flutter/foundation.dart`, `flutter/widgets.dart`):

- **`OrderStore`** is a `ChangeNotifier` holding the order list, loading/error
  state, and the active filter. All mutations happen here; it calls
  `notifyListeners()` after any change.
- **`OrderScope`** is an `InheritedNotifier<OrderStore>` — the built-in
  Flutter mechanism for exposing a `ChangeNotifier` to descendants and
  rebuilding them automatically when it changes. `OrderScope.of(context)`
  plays the same role `ref.watch(...)` would in Riverpod, but it's core
  Flutter, not a package.
- Screens wrap their build output in `AnimatedBuilder(animation: store, ...)`
  to rebuild only when the store notifies, rather than the whole widget
  subtree re-running unrelated logic.

**Why not ad hoc `setState`:** the brief explicitly rules that out — and it
functionally can't work here anyway, since the sync queue needs to notify
multiple screens (list, detail, settings) about the same state, not just the
widget that triggered a change. `ChangeNotifier` is the minimum structure
that solves that without pulling in a package.

**What's still an external package, and why:** `sqflite` (local database),
`connectivity_plus` (network status), `uuid` (ID generation). None of these
are state management — they're OS-level capabilities Flutter's SDK doesn't
provide on its own, so "only Flutter" applies to the app's architecture
pattern, not to talking to the device's storage or network.

## Offline-first design

**Write path:** every mutation (`addOrder`, `updateStatus`) writes to the
local SQLite db first and updates the UI immediately. Sync to the server is
best-effort and asynchronous — the user is never blocked on network.

**Local persistence:** `sqflite`, not just an in-memory cache — the brief
requires surviving app restarts while offline, not just backgrounding.

**Sync queue:** any record with `syncStatus != synced` is "pending." On
connectivity change (via `connectivity_plus`) or manual trigger, `SyncService`
drains the queue oldest-edit-first, so a device offline for a day replays its
history in the order it happened rather than in DB scan order.

**Conflict handling — the part I spent the most time on:**
The mock API tracks a server-side version per order. A push fails with
`SyncConflictException` if the server's version is ahead of what the client
last saw (meaning someone/something else changed it first). The app does
*not* silently resolve this with last-write-wins — a warehouse worker's
"delivered" update getting silently dropped because someone else touched the
record is exactly the kind of bug that kills trust in an offline-first tool.
Instead:
- The record is marked `SyncStatus.conflict` and kept visible with a red
  indicator — never lost, never silently overwritten.
- `SyncService.syncPending` accepts an optional `onConflict` callback so the
  UI can prompt the user to pick "keep mine" or "keep server's" — the
  resolution path is wired but the picker UI itself is a natural next screen,
  not built out for this submission (see "What I'd add next").

**Why client-generated UUIDs, not server IDs:** an order created offline
needs a stable ID immediately, before the server has ever seen it, so the
detail screen can navigate to it and so a duplicate push doesn't create two
records.

## Tests

`test/sync_service_test.dart` covers, directly against `LocalDb` + `MockApi`
(no widget pump needed):
- single pending order syncs successfully
- failed network call leaves the order pending (not lost, not marked synced)
- multiple pending orders replay oldest-first
- conflict detection + `keepLocal` resolution
- conflict detection + `keepServer` resolution
- unresolved conflict is preserved, not dropped

Run with:
```
flutter test
```
(uses `sqflite_common_ffi` so the DB tests run on desktop/CI, not just device)

## What I'd add next
- Conflict-resolution picker UI (logic is done; screen isn't)
- Exponential backoff on repeated sync failures instead of immediate retry
- Batch push instead of one-request-per-order once queue depth is nontrivial

## AI use disclosure
I used Claude to scaffold the initial file structure and generate the first
draft of the sync/conflict logic and its test cases, then reworked the
conflict policy myself — the first draft used silent last-write-wins, which
I rejected for the reason described above and rewrote to surface conflicts
instead. I also cut Bloc in favor of Riverpod after comparing both against
this app's actual needs rather than taking the first suggestion.

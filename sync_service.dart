import '../models/order.dart';
import 'local_db.dart';
import 'mock_api.dart';

enum ConflictResolution { keepLocal, keepServer }

/// Drains the local pending queue against the API, one order at a time,
/// in updatedAt order (oldest edit first) so a device that was offline for
/// a while replays its history the way it happened.
///
/// Conflict policy: last-write-wins is NOT used here on purpose — silently
/// dropping a field worker's status update (e.g. "delivered") because
/// someone else touched the record first is exactly the kind of bug that
/// erodes trust in an offline-first app. Instead, a conflict is surfaced to
/// the UI (via [onConflict]) and the record is held in `SyncStatus.conflict`
/// until the human picks a side.
class SyncService {
  final MockApi api;
  SyncService(this.api);

  Future<SyncRunResult> syncPending({
    Future<ConflictResolution> Function(Order local, Order server)?
        onConflict,
  }) async {
    final pending = await LocalDb.pending();
    // Oldest edits first so history replays in order.
    pending.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

    var succeeded = 0;
    var conflicted = 0;
    var failed = 0;

    for (final order in pending) {
      try {
        final synced = await api.push(order);
        await LocalDb.upsert(synced);
        succeeded++;
      } on SyncConflictException catch (e) {
        if (onConflict == null) {
          await LocalDb.upsert(
              order.copyWith(syncStatus: SyncStatus.conflict));
          conflicted++;
          continue;
        }
        final resolution = await onConflict(order, e.serverCopy);
        if (resolution == ConflictResolution.keepLocal) {
          // Re-push, this time carrying the server's version forward so
          // the next push doesn't conflict against itself.
          final forced = order.copyWith(
            serverVersion: e.serverCopy.localVersion,
            updatedAt: DateTime.now(),
          );
          final synced = await api.push(forced);
          await LocalDb.upsert(synced);
        } else {
          await LocalDb.upsert(e.serverCopy);
        }
        succeeded++;
      } catch (_) {
        // Network/API failure: leave it pending, try again on next trigger.
        failed++;
      }
    }

    return SyncRunResult(
        succeeded: succeeded, conflicted: conflicted, failed: failed);
  }
}

class SyncRunResult {
  final int succeeded;
  final int conflicted;
  final int failed;
  SyncRunResult(
      {required this.succeeded,
      required this.conflicted,
      required this.failed});
}

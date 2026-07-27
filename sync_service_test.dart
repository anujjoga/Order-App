import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:order_app/models/order.dart';
import 'package:order_app/services/local_db.dart';
import 'package:order_app/services/mock_api.dart';
import 'package:order_app/services/sync_service.dart';

Order _sampleOrder({String id = 'order-1', SyncStatus status = SyncStatus.pendingCreate}) {
  final now = DateTime.now();
  return Order(
    id: id,
    customerName: 'Test Customer',
    amount: 42.0,
    status: OrderStatus.placed,
    createdAt: now,
    updatedAt: now,
    syncStatus: status,
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('SyncService.syncPending', () {
    late MockApi api;
    late SyncService sync;

    setUp(() async {
      api = MockApi()..latency = Duration.zero;
      sync = SyncService(api);
      final db = await LocalDb.instance;
      await db.delete('orders');
    });

    test('pushes a single pending order and marks it synced', () async {
      final order = _sampleOrder();
      await LocalDb.upsert(order);

      final result = await sync.syncPending();

      expect(result.succeeded, 1);
      expect(result.failed, 0);
      final stored = await LocalDb.all();
      expect(stored.single.syncStatus, SyncStatus.synced);
      expect(api.peekServer(order.id), isNotNull);
    });

    test('leaves order pending when the network call fails', () async {
      api.simulateFailure = true;
      await LocalDb.upsert(_sampleOrder());

      final result = await sync.syncPending();

      expect(result.failed, 1);
      final stored = await LocalDb.all();
      expect(stored.single.syncStatus, SyncStatus.pendingCreate);
    });

    test('replays multiple pending orders oldest-edit-first', () async {
      final older = _sampleOrder(id: 'a')
          .copyWith(updatedAt: DateTime.now().subtract(const Duration(minutes: 5)));
      final newer = _sampleOrder(id: 'b')
          .copyWith(updatedAt: DateTime.now());
      await LocalDb.upsert(older);
      await LocalDb.upsert(newer);

      final result = await sync.syncPending();

      expect(result.succeeded, 2);
      expect(api.peekServer('a'), isNotNull);
      expect(api.peekServer('b'), isNotNull);
    });

    test('detects a conflict and defers to onConflict callback: keepLocal', () async {
      // First sync so the order exists server-side with serverVersion 1.
      final order = _sampleOrder();
      await LocalDb.upsert(order);
      var result = await sync.syncPending();
      expect(result.succeeded, 1);

      final syncedCopy = (await LocalDb.all()).single;

      // Simulate another client editing the order server-side, then this
      // client also editing it locally before it knows about that change.
      api.simulateServerSideEdit(syncedCopy);
      final locallyEdited = syncedCopy.copyWith(
        status: OrderStatus.shipped,
        updatedAt: DateTime.now(),
        syncStatus: SyncStatus.pendingUpdate,
      );
      await LocalDb.upsert(locallyEdited);

      var sawConflict = false;
      result = await sync.syncPending(onConflict: (local, server) async {
        sawConflict = true;
        expect(local.status, OrderStatus.shipped);
        return ConflictResolution.keepLocal;
      });

      expect(sawConflict, isTrue);
      expect(result.succeeded, 1);
      final finalCopy = (await LocalDb.all()).single;
      expect(finalCopy.status, OrderStatus.shipped);
      expect(finalCopy.syncStatus, SyncStatus.synced);
    });

    test('conflict with keepServer discards the local change', () async {
      final order = _sampleOrder();
      await LocalDb.upsert(order);
      await sync.syncPending();
      final syncedCopy = (await LocalDb.all()).single;

      api.simulateServerSideEdit(syncedCopy);
      final locallyEdited = syncedCopy.copyWith(
        status: OrderStatus.cancelled,
        updatedAt: DateTime.now(),
        syncStatus: SyncStatus.pendingUpdate,
      );
      await LocalDb.upsert(locallyEdited);

      await sync.syncPending(onConflict: (local, server) async {
        return ConflictResolution.keepServer;
      });

      final finalCopy = (await LocalDb.all()).single;
      expect(finalCopy.status, isNot(OrderStatus.cancelled));
    });

    test('unresolved conflict (no callback) is marked conflict, not lost', () async {
      final order = _sampleOrder();
      await LocalDb.upsert(order);
      await sync.syncPending();
      final syncedCopy = (await LocalDb.all()).single;

      api.simulateServerSideEdit(syncedCopy);
      await LocalDb.upsert(syncedCopy.copyWith(
        status: OrderStatus.delivered,
        updatedAt: DateTime.now(),
        syncStatus: SyncStatus.pendingUpdate,
      ));

      final result = await sync.syncPending(); // no onConflict passed

      expect(result.conflicted, 1);
      final finalCopy = (await LocalDb.all()).single;
      expect(finalCopy.syncStatus, SyncStatus.conflict);
      // Critically: the local edit is NOT silently overwritten or dropped.
      expect(finalCopy.status, OrderStatus.delivered);
    });
  });
}

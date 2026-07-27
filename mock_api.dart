import 'dart:math';
import '../models/order.dart';

/// Stands in for a real backend. Holds its own copy of each order plus a
/// server-side version counter, so we can simulate two devices editing the
/// same order and exercise conflict handling in tests without a real server.
class MockApi {
  final Map<String, Order> _serverOrders = {};
  final Random _random = Random();
  bool simulateFailure = false;
  Duration latency = const Duration(milliseconds: 150);

  Future<Order> push(Order localOrder) async {
    await Future.delayed(latency);
    if (simulateFailure) {
      throw Exception('network unavailable');
    }

    final existing = _serverOrders[localOrder.id];

    // Conflict: server has a version newer than what the client last saw.
    if (existing != null &&
        localOrder.serverVersion != null &&
        existing.localVersion > localOrder.serverVersion!) {
      throw SyncConflictException(serverCopy: existing);
    }

    final newVersion = (existing?.localVersion ?? 0) + 1;
    final saved = localOrder.copyWith(
      serverVersion: newVersion,
      syncStatus: SyncStatus.synced,
    )..localVersion = newVersion;
    _serverOrders[localOrder.id] = saved;
    return saved;
  }

  /// Simulates another client (or the backend itself) modifying an order
  /// server-side, independent of the local app. Used only by tests to
  /// manufacture a conflict deterministically.
  void simulateServerSideEdit(Order order) {
    final bumped = order.copyWith()..localVersion = order.localVersion + 1;
    _serverOrders[order.id] = bumped;
  }

  Order? peekServer(String id) => _serverOrders[id];
}

class SyncConflictException implements Exception {
  final Order serverCopy;
  SyncConflictException({required this.serverCopy});
}

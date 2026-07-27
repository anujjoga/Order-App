import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:uuid/uuid.dart';
import '../models/order.dart';
import '../services/local_db.dart';
import '../services/mock_api.dart';
import '../services/sync_service.dart';

/// Single source of truth for order state, using ChangeNotifier — part of
/// Flutter's own `foundation` library, no external state package required.
/// Exposed to the widget tree via [OrderScope] (an InheritedNotifier) below.
class OrderStore extends ChangeNotifier {
  final MockApi api = MockApi();
  late final SyncService _sync = SyncService(api);

  List<Order> orders = [];
  bool isLoading = true;
  String? error;
  OrderStatus? statusFilter;

  OrderStore() {
    _load();
    _watchConnectivity();
  }

  List<Order> get visibleOrders => statusFilter == null
      ? orders
      : orders.where((o) => o.status == statusFilter).toList();

  Future<void> _load() async {
    try {
      orders = await LocalDb.all();
      isLoading = false;
      error = null;
    } catch (e) {
      error = e.toString();
      isLoading = false;
    }
    notifyListeners();
  }

  void _watchConnectivity() {
    Connectivity().onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) triggerSync();
    });
  }

  void setFilter(OrderStatus? status) {
    statusFilter = status;
    notifyListeners();
  }

  Future<void> addOrder(String customerName, double amount) async {
    final order = Order(
      id: const Uuid().v4(),
      customerName: customerName,
      amount: amount,
      status: OrderStatus.placed,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await LocalDb.upsert(order);
    await _load();
    triggerSync();
  }

  Future<void> updateStatus(String id, OrderStatus newStatus) async {
    final current = orders.firstWhere((o) => o.id == id);
    final updated = current.copyWith(
      status: newStatus,
      updatedAt: DateTime.now(),
      localVersion: current.localVersion + 1,
      syncStatus: SyncStatus.pendingUpdate,
    );
    await LocalDb.upsert(updated);
    await _load();
    triggerSync();
  }

  Future<void> triggerSync() async {
    await _sync.syncPending();
    await _load();
  }
}

/// Makes an [OrderStore] available to descendants and rebuilds them when it
/// changes — the built-in Flutter mechanism (InheritedNotifier) for exactly
/// this job, no external dependency needed.
class OrderScope extends InheritedNotifier<OrderStore> {
  const OrderScope({super.key, required OrderStore store, required super.child})
      : super(notifier: store);

  static OrderStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OrderScope>();
    assert(scope != null, 'No OrderScope found in context');
    return scope!.notifier!;
  }
}

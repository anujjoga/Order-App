/// Sync lifecycle for a locally-held record.
/// - synced: matches server, nothing pending
/// - pendingCreate / pendingUpdate: local change not yet pushed
/// - conflict: server version changed since we last pulled, AND we have a
///   local pending change. Needs resolution before it can sync.
enum SyncStatus { synced, pendingCreate, pendingUpdate, conflict }

enum OrderStatus { placed, processing, shipped, delivered, cancelled }

class Order {
  final String id; // client-generated UUID (see README: why not server ID)
  final String customerName;
  final double amount;
  OrderStatus status;
  final DateTime createdAt;
  DateTime updatedAt;
  int localVersion; // increments on every local edit
  int? serverVersion; // last version we know the server had, null if never synced
  SyncStatus syncStatus;

  Order({
    required this.id,
    required this.customerName,
    required this.amount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.localVersion = 0,
    this.serverVersion,
    this.syncStatus = SyncStatus.pendingCreate,
  });

  Order copyWith({
    OrderStatus? status,
    DateTime? updatedAt,
    int? localVersion,
    int? serverVersion,
    SyncStatus? syncStatus,
  }) {
    return Order(
      id: id,
      customerName: customerName,
      amount: amount,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      localVersion: localVersion ?? this.localVersion,
      serverVersion: serverVersion ?? this.serverVersion,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'customerName': customerName,
        'amount': amount,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'localVersion': localVersion,
        'serverVersion': serverVersion,
        'syncStatus': syncStatus.name,
      };

  factory Order.fromMap(Map<String, dynamic> map) => Order(
        id: map['id'] as String,
        customerName: map['customerName'] as String,
        amount: (map['amount'] as num).toDouble(),
        status: OrderStatus.values.byName(map['status'] as String),
        createdAt: DateTime.parse(map['createdAt'] as String),
        updatedAt: DateTime.parse(map['updatedAt'] as String),
        localVersion: map['localVersion'] as int,
        serverVersion: map['serverVersion'] as int?,
        syncStatus: SyncStatus.values.byName(map['syncStatus'] as String),
      );
}

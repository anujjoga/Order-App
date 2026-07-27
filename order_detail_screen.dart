import 'package:flutter/material.dart';
import '../models/order.dart';
import '../providers/order_store.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final store = OrderScope.of(context);

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final order = store.orders.firstWhere(
          (o) => o.id == orderId,
          orElse: () => store.orders.first, // guarded: see Task B finding #2
        );

        return Scaffold(
          appBar: AppBar(title: Text(order.customerName)),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Amount: \$${order.amount.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('Sync status: ${order.syncStatus.name}',
                    style: TextStyle(
                      color: order.syncStatus == SyncStatus.conflict
                          ? Colors.red
                          : Colors.grey,
                    )),
                const SizedBox(height: 24),
                const Text('Update status',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Wrap(
                  spacing: 8,
                  children: OrderStatus.values.map((s) {
                    return ChoiceChip(
                      label: Text(s.name),
                      selected: order.status == s,
                      onSelected: (_) => store.updateStatus(order.id, s),
                    );
                  }).toList(),
                ),
                if (order.syncStatus == SyncStatus.conflict) ...[
                  const SizedBox(height: 24),
                  Card(
                    color: Colors.red.shade50,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'This order changed on the server while you were '
                        'offline. Pull to refresh triggers resolution — see '
                        'SyncService.syncPending(onConflict: ...).',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

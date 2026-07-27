import 'package:flutter/material.dart';
import '../models/order.dart';
import '../providers/order_store.dart';
import 'order_detail_screen.dart';
import 'settings_screen.dart';

class OrderListScreen extends StatelessWidget {
  const OrderListScreen({super.key});

  Color _dotColor(SyncStatus s) => switch (s) {
        SyncStatus.synced => Colors.green,
        SyncStatus.pendingCreate || SyncStatus.pendingUpdate => Colors.orange,
        SyncStatus.conflict => Colors.red,
      };

  @override
  Widget build(BuildContext context) {
    // AnimatedBuilder rebuilds only this subtree when OrderStore notifies —
    // the built-in Flutter way to listen to a ChangeNotifier.
    final store = OrderScope.of(context);

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Orders'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen())),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: store.statusFilter == null,
                        onSelected: (_) => store.setFilter(null),
                      ),
                      const SizedBox(width: 8),
                      ...OrderStatus.values.map((s) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(s.name),
                              selected: store.statusFilter == s,
                              onSelected: (_) => store.setFilter(s),
                            ),
                          )),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: store.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : store.error != null
                        ? Center(child: Text('Error: ${store.error}'))
                        : store.visibleOrders.isEmpty
                            ? const Center(child: Text('No orders yet.'))
                            : RefreshIndicator(
                                onRefresh: store.triggerSync,
                                child: ListView.builder(
                                  itemCount: store.visibleOrders.length,
                                  itemBuilder: (context, i) {
                                    final o = store.visibleOrders[i];
                                    return ListTile(
                                      leading: CircleAvatar(
                                        radius: 6,
                                        backgroundColor: _dotColor(o.syncStatus),
                                      ),
                                      title: Text(o.customerName),
                                      subtitle: Text(
                                          '${o.status.name} · \$${o.amount.toStringAsFixed(2)}'),
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              OrderDetailScreen(orderId: o.id),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _showAddDialog(context, store),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }

  void _showAddDialog(BuildContext context, OrderStore store) {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Customer name'),
            ),
            TextField(
              controller: amountController,
              decoration: const InputDecoration(labelText: 'Amount'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amount = double.tryParse(amountController.text) ?? 0;
              store.addOrder(nameController.text, amount);
              Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

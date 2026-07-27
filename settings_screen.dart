import 'package:flutter/material.dart';
import '../services/local_db.dart';
import '../providers/order_store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? pendingCount;

  @override
  void initState() {
    super.initState();
    _refreshCount();
  }

  Future<void> _refreshCount() async {
    final pending = await LocalDb.pending();
    if (mounted) setState(() => pendingCount = pending.length);
  }

  @override
  Widget build(BuildContext context) {
    final store = OrderScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: const Text('Pending sync items'),
            trailing: Text('${pendingCount ?? '…'}'),
          ),
          const Divider(),
          FilledButton.icon(
            icon: const Icon(Icons.sync),
            label: const Text('Sync now'),
            onPressed: () async {
              await store.triggerSync();
              _refreshCount();
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Built for Digital Heroes Training Task',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

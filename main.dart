import 'package:flutter/material.dart';
import 'providers/order_store.dart';
import 'screens/order_list_screen.dart';

void main() {
  runApp(OrderApp(store: OrderStore()));
}

class OrderApp extends StatelessWidget {
  final OrderStore store;
  const OrderApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return OrderScope(
      store: store,
      child: MaterialApp(
        title: 'Order Manager',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const OrderListScreen(),
      ),
    );
  }
}

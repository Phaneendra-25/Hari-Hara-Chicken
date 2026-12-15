import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'models.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        backgroundColor: brand,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('orders').where('uid', isEqualTo: uid).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs.toList()
            ..sort((a, b) {
              final x = a.data()['createdAt'] as Timestamp?;
              final y = b.data()['createdAt'] as Timestamp?;
              return (y?.millisecondsSinceEpoch ?? 1 << 50).compareTo(x?.millisecondsSinceEpoch ?? 1 << 50);
            });
          if (docs.isEmpty) return const Center(child: Text('No orders yet. Place your first order! 🍗'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (c, i) {
              final d = docs[i].data();
              final status = (d['status'] ?? 'placed') as String;
              final items = (d['items'] as List? ?? [])
                  .map((e) => '${e['name']} (${fmtQty((e['qty'] as num).toDouble(), e['unit'])})')
                  .join(', ');
              return Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('#${docs[i].id.substring(0, 6).toUpperCase()}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Chip(
                        label: Text(statusLabels[status] ?? status,
                            style: const TextStyle(color: Colors.white, fontSize: 12)),
                        backgroundColor: statusColor(status),
                        visualDensity: VisualDensity.compact,
                      ),
                    ]),
                    Text(fmtDate(d['createdAt']), style: const TextStyle(color: Colors.black45, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(items),
                    const SizedBox(height: 6),
                    Text('Total: ${rupees(d['total'] ?? 0)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: brand)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

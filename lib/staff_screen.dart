import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

/// Visible only to users whose Firestore doc has role = "admin" or "agent".
/// Shows all orders; lets staff update status and share customer details
/// (name, phone, address, map link) with a delivery agent via WhatsApp etc.
class StaffScreen extends StatelessWidget {
  const StaffScreen({super.key});

  String _mapsLink(Map<String, dynamic> d) =>
      d['lat'] != null ? 'https://maps.google.com/?q=${d['lat']},${d['lng']}' : '';

  String _shareText(String id, Map<String, dynamic> d) {
    final items = (d['items'] as List? ?? [])
        .map((e) => '• ${e['name']} - ${fmtQty((e['qty'] as num).toDouble(), e['unit'])}')
        .join('\n');
    return '🍗 Hari Hara Fresh Chicken - Delivery\n'
        'Order #${id.substring(0, 6).toUpperCase()}\n\n'
        'Customer: ${d['name']}\n'
        'Phone: ${d['phone']}\n'
        'Address: ${d['address']}\n'
        'Map: ${_mapsLink(d)}\n\n'
        '$items\n\n'
        'Collect: ${rupees(d['total'] ?? 0)} (${d['payment'] ?? 'COD'})';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Delivery & Orders'), backgroundColor: brand, foregroundColor: Colors.white),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .limit(100)
            .snapshots(),
        builder: (c, s) {
          if (s.hasError) return Center(child: Text('Error: ${s.error}'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No orders yet'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (c, i) {
              final doc = docs[i];
              final d = doc.data();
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
                      Text('#${doc.id.substring(0, 6).toUpperCase()}  •  ${d['name']}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(rupees(d['total'] ?? 0),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: brand)),
                    ]),
                    Text(fmtDate(d['createdAt']), style: const TextStyle(color: Colors.black45, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(items),
                    const SizedBox(height: 6),
                    Text('📍 ${d['address']}'),
                    Text('📞 ${d['phone']}'),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      DropdownButton<String>(
                        value: statusLabels.containsKey(status) ? status : 'placed',
                        items: [
                          for (final e in statusLabels.entries)
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) => doc.reference.update({'status': v}),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('Send to agent'),
                        onPressed: () => Share.share(_shareText(doc.id, d)),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.call, size: 18),
                        label: const Text('Call'),
                        onPressed: () => launchUrl(Uri.parse('tel:${d['phone']}')),
                      ),
                      if (d['lat'] != null)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.map, size: 18),
                          label: const Text('Map'),
                          onPressed: () => launchUrl(Uri.parse(_mapsLink(d)),
                              mode: LaunchMode.externalApplication),
                        ),
                    ]),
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
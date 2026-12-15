import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';

/// Daily offers posted by the shop (Firestore collection "offers").
class OffersScreen extends StatelessWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Today\'s Offers'), backgroundColor: brand, foregroundColor: Colors.white),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('offers')
            .orderBy('createdAt', descending: true)
            .limit(30)
            .snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No offers right now. Check back soon!'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (c, i) {
              final d = docs[i].data();
              final code = d['code'] as String?;
              return Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(d['body'] ?? ''),
                    if (code != null && code.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ActionChip(
                        avatar: const Icon(Icons.copy, size: 16),
                        label: Text('Use code $code'),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text('$code copied')));
                        },
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(fmtDate(d['createdAt']), style: const TextStyle(color: Colors.black45, fontSize: 12)),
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

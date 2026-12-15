import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'cart_screen.dart';
import 'cart_state.dart';
import 'models.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hari Hara Fresh Chicken'),
        backgroundColor: brand,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('items').snapshots(),
        builder: (c, s) {
          List<Item> items;
          if (s.hasData && s.data!.docs.isNotEmpty) {
            items = s.data!.docs.map((d) => Item.fromDoc(d.id, d.data())).toList()
              ..sort((a, b) => a.order.compareTo(b.order));
          } else if (s.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else {
            items = defaultItems;
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
            itemCount: items.length + 1,
            itemBuilder: (c, i) => i == 0 ? const _Banner() : _ItemCard(items[i - 1]),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: cart.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.shopping_cart),
              label: Text('View cart • ${cart.count} items • ${rupees(cart.subtotal)}'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const CartScreen())),
            ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [brand, Color(0xFFE53935)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(children: [
          Text('🚚', style: TextStyle(fontSize: 36)),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Fresh chicken, cut to order.\nFree delivery above ₹500!',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

class _ItemCard extends StatelessWidget {
  final Item item;
  const _ItemCard(this.item);

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final q = cart.qtyOf(item.id);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFFFFEBEE),
            child: Text(item.emoji, style: const TextStyle(fontSize: 28)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (item.nameTe.isNotEmpty)
                Text(item.nameTe, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 2),
              Text('${rupees(item.price)} / ${item.unit}',
                  style: const TextStyle(color: brand, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (!item.available)
            const Text('Sold out', style: TextStyle(color: Colors.grey))
          else if (q == 0)
            OutlinedButton(onPressed: () => cart.add(item), child: const Text('ADD'))
          else
            Column(children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    icon: const Icon(Icons.remove_circle_outline), onPressed: () => cart.remove(item)),
                IconButton(
                    icon: const Icon(Icons.add_circle, color: brand), onPressed: () => cart.add(item)),
              ]),
              Text(fmtQty(q, item.unit), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
        ]),
      ),
    );
  }
}

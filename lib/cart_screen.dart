import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import 'cart_state.dart';
import 'models.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final name = TextEditingController();
  final address = TextEditingController();
  final coupon = TextEditingController();
  double? lat, lng;
  bool locBusy = false, placing = false;

  User get user => FirebaseAuth.instance.currentUser!;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    try {
      final d = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final m = d.data();
      if (m == null || !mounted) return;
      setState(() {
        name.text = m['name'] ?? '';
        address.text = m['address'] ?? '';
        lat = (m['lat'] as num?)?.toDouble();
        lng = (m['lng'] as num?)?.toDouble();
      });
    } catch (_) {}
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> useLocation() async {
    setState(() => locBusy = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        _snack('Location permission denied. Please allow it in settings.');
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      lat = p.latitude;
      lng = p.longitude;
      _snack('Location captured. Please type your full address with house no. and landmark.');
    } catch (_) {
      _snack('Could not get location. Check GPS and try again.');
    } finally {
      if (mounted) setState(() => locBusy = false);
    }
  }

  Future<void> applyCoupon() async {
    final cart = context.read<CartState>();
    final code = coupon.text.trim().toUpperCase();
    if (code.isEmpty) return;
    try {
      final s = await FirebaseFirestore.instance.collection('coupons').doc(code).get();
      final d = s.data();
      if (d == null || d['active'] != true) {
        _snack('Invalid or expired coupon');
        return;
      }
      final minOrder = (d['minOrder'] ?? 0).toDouble();
      if (cart.subtotal < minOrder) {
        _snack('Add items worth ${rupees(minOrder)} or more to use $code');
        return;
      }
      cart.applyCoupon(
          code, (d['percent'] ?? 0).toDouble(), (d['maxDiscount'] ?? 0).toDouble(), minOrder);
      _snack('Coupon $code applied 🎉');
    } catch (_) {
      _snack('Could not check coupon. Try again.');
    }
  }

  Future<void> placeOrder() async {
    final cart = context.read<CartState>();
    if (name.text.trim().isEmpty || address.text.trim().length < 8) {
      _snack('Please enter your name and full delivery address');
      return;
    }
    if (lat == null) {
      _snack('Please tap "Use my current location" so we can find you');
      return;
    }
    setState(() => placing = true);
    try {
      final db = FirebaseFirestore.instance;
      await db.collection('orders').add({
        'uid': user.uid,
        'name': name.text.trim(),
        'phone': user.phoneNumber,
        'address': address.text.trim(),
        'lat': lat,
        'lng': lng,
        'items': cart.lines
            .map((e) => {
                  'id': e.key.id,
                  'name': e.key.name,
                  'qty': e.value,
                  'unit': e.key.unit,
                  'price': e.key.price,
                })
            .toList(),
        'subtotal': cart.subtotal,
        'discount': cart.discount,
        'coupon': cart.couponCode,
        'deliveryFee': cart.deliveryFee,
        'total': cart.total,
        'payment': 'Cash on Delivery',
        'status': 'placed',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await db.collection('users').doc(user.uid).set({
        'name': name.text.trim(),
        'phone': user.phoneNumber,
        'address': address.text.trim(),
        'lat': lat,
        'lng': lng,
      }, SetOptions(merge: true));
      cart.clear();
      if (!mounted) return;
      Navigator.pop(context);
      _snack('Order placed! We will confirm shortly 🍗');
    } catch (_) {
      _snack('Could not place order. Check internet and try again.');
      if (mounted) setState(() => placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Your cart'), backgroundColor: brand, foregroundColor: Colors.white),
      body: cart.isEmpty
          ? const Center(child: Text('Your cart is empty'))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final e in cart.lines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text(e.key.emoji, style: const TextStyle(fontSize: 28)),
                  title: Text(e.key.name),
                  subtitle: Text('${fmtQty(e.value, e.key.unit)} × ${rupees(e.key.price)}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => cart.remove(e.key)),
                    Text(rupees(e.key.price * e.value),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.add_circle, color: brand), onPressed: () => cart.add(e.key)),
                  ]),
                ),
              const Divider(),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: coupon,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                        labelText: 'Coupon code', prefixIcon: Icon(Icons.discount), border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: brand),
                    onPressed: applyCoupon,
                    child: const Text('Apply')),
              ]),
              if (cart.couponCode != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    label: Text('${cart.couponCode} applied  −${rupees(cart.discount)}'),
                    onDeleted: cart.clearCoupon,
                  ),
                ),
              const SizedBox(height: 16),
              const Text('Delivery details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Your name', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: address,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Full address (house no, street, landmark)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: locBusy ? null : useLocation,
                icon: locBusy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(lat == null ? Icons.my_location : Icons.check_circle,
                        color: lat == null ? null : Colors.green),
                label: Text(lat == null ? 'Use my current location' : 'Location captured (tap to update)'),
              ),
              const Divider(height: 32),
              _row('Subtotal', rupees(cart.subtotal)),
              if (cart.discount > 0) _row('Discount', '−${rupees(cart.discount)}', color: Colors.green),
              _row('Delivery', cart.deliveryFee == 0 ? 'FREE' : rupees(cart.deliveryFee)),
              _row('Total', rupees(cart.total), bold: true),
              const SizedBox(height: 4),
              const Text('Payment: Cash on Delivery', style: TextStyle(color: Colors.black54)),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: brand),
                  onPressed: placing ? null : placeOrder,
                  child: placing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text('Place order • ${rupees(cart.total)}'),
                ),
              ),
            ]),
    );
  }

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, fontSize: bold ? 18 : null)),
          Text(v,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : null, fontSize: bold ? 18 : null, color: color)),
        ]),
      );
}
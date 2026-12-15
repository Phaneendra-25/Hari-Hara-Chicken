import 'package:flutter/material.dart';

const brand = Color(0xFFB71C1C);

class Item {
  final String id, name, nameTe, unit, emoji;
  final double price;
  final bool available;
  final int order;
  const Item({
    required this.id,
    required this.name,
    required this.nameTe,
    required this.price,
    this.unit = 'kg',
    this.emoji = '🍗',
    this.available = true,
    this.order = 99,
  });

  factory Item.fromDoc(String id, Map<String, dynamic> d) => Item(
        id: id,
        name: d['name'] ?? '',
        nameTe: d['nameTe'] ?? '',
        price: (d['price'] ?? 0).toDouble(),
        unit: d['unit'] ?? 'kg',
        emoji: d['emoji'] ?? '🍗',
        available: d['available'] ?? true,
        order: (d['order'] ?? 99).toInt(),
      );
}

/// Shown until you add items in Firestore. Prices are PLACEHOLDERS.
const defaultItems = <Item>[
  Item(id: 'chicken', name: 'Normal Chicken', nameTe: 'చికెన్', price: 220, order: 1),
  Item(id: 'skinless', name: 'Skinless Chicken', nameTe: 'స్కిన్‌లెస్ చికెన్', price: 240, order: 2),
  Item(id: 'boneless', name: 'Boneless Chicken', nameTe: 'బోన్‌లెస్ చికెన్', price: 380, order: 3),
  Item(id: 'live', name: 'Live Chicken', nameTe: 'లైవ్ చికెన్', price: 160, emoji: '🐓', order: 4),
  Item(id: 'naatu', name: 'Naatu Kodi', nameTe: 'నాటు కోడి', price: 450, emoji: '🐔', order: 5),
  Item(id: 'layer', name: 'Layer Chicken', nameTe: 'లేయర్ చికెన్', price: 180, order: 6),
  Item(id: 'liver', name: 'Liver & Gizzard', nameTe: 'లివర్ & గిజార్డ్', price: 140, emoji: '🥩', order: 7),
  Item(id: 'eggs', name: 'Eggs', nameTe: 'గుడ్లు', price: 84, unit: 'dozen', emoji: '🥚', order: 8),
  Item(id: 'legs', name: 'Leg Pieces', nameTe: 'లెగ్ పీసెస్', price: 260, emoji: '🍗', order: 9),
  Item(id: 'wings', name: 'Wings', nameTe: 'వింగ్స్', price: 200, emoji: '🍖', order: 10),
];

String fmtQty(double q, String unit) =>
    '${q == q.roundToDouble() ? q.toInt() : q} $unit';

String rupees(num v) => '₹${v.toStringAsFixed(0)}';

String fmtDate(dynamic ts) {
  if (ts == null) return '';
  final d = ts.toDate() as DateTime;
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day}/${d.month}/${d.year}  $h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
}

const statusLabels = {
  'placed': 'Order placed',
  'confirmed': 'Confirmed',
  'out_for_delivery': 'Out for delivery',
  'delivered': 'Delivered',
  'cancelled': 'Cancelled',
};

Color statusColor(String s) => switch (s) {
      'delivered' => Colors.green,
      'out_for_delivery' => Colors.blue,
      'confirmed' => Colors.orange,
      'cancelled' => Colors.grey,
      _ => brand,
    };

/// The only statuses an order may move to from [s]. Empty = locked.
List<String> nextStatuses(String s) => switch (s) {
      'placed' => ['confirmed', 'cancelled'],
      'confirmed' => ['out_for_delivery', 'cancelled'],
      'out_for_delivery' => ['delivered'],
      _ => [],
    };

bool isFinalStatus(String s) => s == 'delivered' || s == 'cancelled';
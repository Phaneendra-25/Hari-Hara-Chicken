import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'admin_dashboard.dart';

import 'models.dart';

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Board'),
          backgroundColor: brand,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.insights), text: 'Dashboard'),
              Tab(icon: Icon(Icons.currency_rupee), text: 'Prices'),
              Tab(icon: Icon(Icons.store), text: 'Branches'),
            ],
          ),
        ),
        body: const TabBarView(
            children: [AdminDashboard(), _PricesTab(), _BranchesTab()]),
      ),
    );
  }
}

// =============================================================== PRICES
class _PricesTab extends StatefulWidget {
  const _PricesTab();
  @override
  State<_PricesTab> createState() => _PricesTabState();
}

class _PricesTabState extends State<_PricesTab> {
  final _db = FirebaseFirestore.instance;
  final _ctrls = <String, TextEditingController>{};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(Item i) => _ctrls.putIfAbsent(
      i.id, () => TextEditingController(text: i.price.toStringAsFixed(0)));

  List<Item> _changed(List<Item> items) => items.where((i) {
        final v = double.tryParse(_ctrl(i).text.trim());
        return v != null && v != i.price;
      }).toList();

  Future<void> _save(List<Item> items) async {
    final batch = _db.batch();
    var n = 0;
    for (final i in items) {
      final v = double.tryParse(_ctrl(i).text.trim());
      if (v == null || v <= 0) {
        _snack(context, 'Enter a valid price for ${i.name}');
        return;
      }
      if (v != i.price) {
        batch.update(_db.collection('items').doc(i.id), {'price': v});
        n++;
      }
    }
    if (n == 0) return;
    setState(() => _saving = true);
    try {
      await batch.commit();
      if (mounted) _snack(context, '$n price${n == 1 ? '' : 's'} updated');
    } catch (_) {
      if (mounted) _snack(context, 'Could not save. Is your role set to admin?');
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _seed() async {
    final b = _db.batch();
    for (final i in defaultItems) {
      b.set(_db.collection('items').doc(i.id), {
        'name': i.name,
        'nameTe': i.nameTe,
        'price': i.price,
        'unit': i.unit,
        'emoji': i.emoji,
        'available': i.available,
        'order': i.order,
      });
    }
    try {
      await b.commit();
    } catch (_) {
      if (mounted) _snack(context, 'Could not add items. Is your role set to admin?');
    }
  }

  Future<void> _addItem(int count) async {
    final name = TextEditingController();
    final te = TextEditingController();
    final price = TextEditingController();
    final unit = TextEditingController(text: 'kg');
    final emoji = TextEditingController(text: '🍗');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New item'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: te, decoration: const InputDecoration(labelText: 'Telugu name (optional)')),
            TextField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Price (₹)')),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'Unit (kg / dozen)')),
            TextField(controller: emoji, decoration: const InputDecoration(labelText: 'Emoji')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brand),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final p = double.tryParse(price.text.trim());
    if (name.text.trim().isEmpty || p == null || p <= 0) {
      _snack(context, 'Name and a valid price are required');
      return;
    }
    try {
      await _db.collection('items').add({
        'name': name.text.trim(),
        'nameTe': te.text.trim(),
        'price': p,
        'unit': unit.text.trim().isEmpty ? 'kg' : unit.text.trim(),
        'emoji': emoji.text.trim().isEmpty ? '🍗' : emoji.text.trim(),
        'available': true,
        'order': count + 1,
      });
    } catch (_) {
      if (mounted) _snack(context, 'Could not add item');
    }
  }

  Future<void> _delete(Item i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${i.name}?'),
        content: const Text('Customers will no longer see this item.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brand),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await _db.collection('items').doc(i.id).delete();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _db.collection('items').snapshots(),
      builder: (c, s) {
        if (s.hasError) return const Center(child: Text('Could not load items'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final items = s.data!.docs.map((d) => Item.fromDoc(d.id, d.data())).toList()
          ..sort((a, b) => a.order.compareTo(b.order));

        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🍗', style: TextStyle(fontSize: 56)),
                const SizedBox(height: 12),
                const Text(
                  'No items in the database yet.\nCustomers are seeing placeholder prices.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: brand),
                  onPressed: _seed,
                  child: const Text('Add the 10 default items'),
                ),
              ]),
            ),
          );
        }

        final changed = _changed(items);
        return Column(children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              itemCount: items.length + 1,
              itemBuilder: (c, idx) {
                if (idx == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      const Expanded(
                        child: Text(
                          'Change prices, then tap Save.\nThe switch marks sold-out instantly.',
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _addItem(items.length),
                        icon: const Icon(Icons.add),
                        label: const Text('Add item'),
                      ),
                    ]),
                  );
                }
                final i = items[idx - 1];
                final dirty = changed.any((x) => x.id == i.id);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: dirty ? brand : Colors.transparent, width: 1.5),
                  ),
                  child: Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                          color: Color(0xFFFFEBEE), shape: BoxShape.circle),
                      child: Text(i.emoji, style: const TextStyle(fontSize: 24)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(i.name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('per ${i.unit}',
                            style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      ]),
                    ),
                    SizedBox(
                      width: 92,
                      child: TextField(
                        controller: _ctrl(i),
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          prefixText: '₹',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    Column(children: [
                      Switch(
                        value: i.available,
                        onChanged: (v) =>
                            _db.collection('items').doc(i.id).update({'available': v}),
                      ),
                      Text(i.available ? 'In stock' : 'Sold out',
                          style: const TextStyle(fontSize: 10)),
                    ]),
                    PopupMenuButton<String>(
                      onSelected: (_) => _delete(i),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'del', child: Text('Delete item')),
                      ],
                    ),
                  ]),
                );
              },
            ),
          ),
          if (changed.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: brand),
                    onPressed: _saving ? null : () => _save(items),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save),
                    label: Text('Save ${changed.length} price change${changed.length == 1 ? '' : 's'}'),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

// ============================================================ BRANCHES
class _BranchesTab extends StatelessWidget {
  const _BranchesTab();

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('branches');

  void _openForm(BuildContext context, [DocumentSnapshot<Map<String, dynamic>>? doc]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BranchForm(doc: doc),
    );
  }

  Future<void> _delete(BuildContext context, String id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete $name?'),
        content: const Text('This branch will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brand),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await _col.doc(id).delete();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _col.orderBy('name').snapshots(),
      builder: (c, s) {
        if (s.hasError) {
          return const Center(
              child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Could not load branches.\nHave you added the branches rule in Firestore?',
                textAlign: TextAlign.center),
          ));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final docs = s.data!.docs;
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: [
            Row(children: [
              const Expanded(
                child: Text('Your shop locations',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: () => _openForm(context),
                icon: const Icon(Icons.add),
                label: const Text('Add branch'),
              ),
            ]),
            if (docs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Column(children: [
                  Text('🏪', style: TextStyle(fontSize: 48)),
                  SizedBox(height: 8),
                  Text('No branches yet. Tap "Add branch".'),
                ]),
              ),
            for (final d in docs)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Icon(Icons.store, color: brand, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.data()['name'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(d.data()['address'] ?? '',
                          style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      if ((d.data()['phone'] ?? '').toString().isNotEmpty ||
                          (d.data()['timings'] ?? '').toString().isNotEmpty)
                        Text(
                          [d.data()['phone'], d.data()['timings']]
                              .where((e) => (e ?? '').toString().isNotEmpty)
                              .join('  •  '),
                          style: const TextStyle(fontSize: 12),
                        ),
                    ]),
                  ),
                  Column(children: [
                    Switch(
                      value: d.data()['isOpen'] ?? true,
                      onChanged: (v) => _col.doc(d.id).update({'isOpen': v}),
                    ),
                    Text((d.data()['isOpen'] ?? true) ? 'Open' : 'Closed',
                        style: const TextStyle(fontSize: 10)),
                  ]),
                  Column(children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _openForm(context, d),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () =>
                          _delete(context, d.id, (d.data()['name'] ?? 'branch').toString()),
                    ),
                  ]),
                ]),
              ),
          ],
        );
      },
    );
  }
}

class _BranchForm extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>>? doc;
  const _BranchForm({this.doc});
  @override
  State<_BranchForm> createState() => _BranchFormState();
}

class _BranchFormState extends State<_BranchForm> {
  late final Map<String, dynamic> d = widget.doc?.data() ?? {};
  late final name = TextEditingController(text: d['name'] ?? '');
  late final address = TextEditingController(text: d['address'] ?? '');
  late final phone = TextEditingController(text: d['phone'] ?? '');
  late final timings = TextEditingController(text: d['timings'] ?? '6:00 AM - 9:00 PM');
  late final lat = TextEditingController(text: d['lat']?.toString() ?? '');
  late final lng = TextEditingController(text: d['lng']?.toString() ?? '');
  bool busy = false;
  String? err;

  @override
  void dispose() {
    for (final c in [name, address, phone, timings, lat, lng]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() => err = 'Location permission denied');
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      setState(() {
        lat.text = p.latitude.toStringAsFixed(6);
        lng.text = p.longitude.toStringAsFixed(6);
        err = null;
      });
    } catch (_) {
      setState(() => err = 'Could not get your location. Is GPS on?');
    }
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty || address.text.trim().isEmpty) {
      setState(() => err = 'Branch name and address are required');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final data = {
      'name': name.text.trim(),
      'address': address.text.trim(),
      'phone': phone.text.trim(),
      'timings': timings.text.trim(),
      'lat': double.tryParse(lat.text.trim()),
      'lng': double.tryParse(lng.text.trim()),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final col = FirebaseFirestore.instance.collection('branches');
    try {
      if (widget.doc == null) {
        await col.add({...data, 'isOpen': true, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await col.doc(widget.doc!.id).update(data);
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          err = 'Could not save. Is your role set to admin?';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gap = const SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.doc == null ? 'Add branch' : 'Edit branch',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          gap,
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Branch name', border: OutlineInputBorder())),
          gap,
          TextField(
              controller: address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder())),
          gap,
          TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder())),
          gap,
          TextField(
              controller: timings,
              decoration: const InputDecoration(labelText: 'Timings', border: OutlineInputBorder())),
          gap,
          Row(children: [
            Expanded(
              child: TextField(
                  controller: lat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Latitude', border: OutlineInputBorder())),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                  controller: lng,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Longitude', border: OutlineInputBorder())),
            ),
          ]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _useMyLocation,
              icon: const Icon(Icons.my_location),
              label: const Text("I'm at the branch now: use my location"),
            ),
          ),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(err!, style: const TextStyle(color: Colors.red)),
            ),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brand),
              onPressed: busy ? null : _save,
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save branch'),
            ),
          ),
        ]),
      ),
    );
  }
} 
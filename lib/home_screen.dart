import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import 'app_logo.dart';
import 'cart_screen.dart';
import 'cart_state.dart';
import 'models.dart';
import 'support.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final search = TextEditingController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final now = DateTime.now();

    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('items').snapshots(),
        builder: (c, s) {
          List<Item>? items; // null = still loading
          if (s.hasData && s.data!.docs.isNotEmpty) {
            items = s.data!.docs.map((d) => Item.fromDoc(d.id, d.data())).toList()
              ..sort((a, b) => a.order.compareTo(b.order));
          } else if (s.connectionState != ConnectionState.waiting) {
            items = defaultItems;
          }

          final q = query.trim().toLowerCase();
          final shown = (items ?? <Item>[])
              .where((i) =>
                  q.isEmpty ||
                  i.name.toLowerCase().contains(q) ||
                  i.nameTe.contains(query.trim()))
              .toList();

          return CustomScrollView(
            slivers: [
              const _Header(),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: TextField(
                    controller: search,
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Search chicken, eggs...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                search.clear();
                                setState(() => query = '');
                              }),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: _Banner()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Today's Rates",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: brand.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('${now.day} ${_months[now.month - 1]}',
                            style: const TextStyle(
                                color: brand, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              ),
              if (items == null)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  sliver: SliverList.builder(
                    itemCount: 5,
                    itemBuilder: (c, i) => const _Skeleton(),
                  ),
                )
              else if (shown.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Column(children: [
                      const Text('🔍', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 8),
                      Text('No items match "$query"',
                          style: const TextStyle(color: Colors.black54)),
                    ]),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 110),
                  sliver: SliverList.builder(
                    itemCount: shown.length,
                    itemBuilder: (c, i) => KeyedSubtree(
                      key: ValueKey(shown[i].id),
                      child: _ItemCard(shown[i])
                          .animate(
                              delay: Duration(milliseconds: 40 * (i > 10 ? 10 : i)))
                          .fadeIn(duration: 350.ms)
                          .slideY(begin: 0.15, curve: Curves.easeOut),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: AnimatedSwitcher(
        duration: 250.ms,
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: cart.isEmpty
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                key: const ValueKey('cart'),
                backgroundColor: brand,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.shopping_cart),
                label: Text(
                    'View cart • ${cart.count} items • ${rupees(cart.subtotal)}'),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const CartScreen())),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------- header
class _Header extends StatelessWidget {
  const _Header();

  static const double _expanded = 210;

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign out?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: brand),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      expandedHeight: _expanded,
      backgroundColor: brand,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Support',
          icon: const Icon(Icons.support_agent),
          onPressed: () => showSupportSheet(context),
        ),
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout),
          onPressed: () => _signOut(context),
        ),
      ],
      flexibleSpace: LayoutBuilder(builder: (context, cons) {
        final top = MediaQuery.of(context).padding.top;
        final minH = kToolbarHeight + top;
        // 1 = fully expanded, 0 = collapsed
        final t = ((cons.maxHeight - minH) / (_expanded + top - minH))
            .clamp(0.0, 1.0);

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [brand, Color(0xFFE53935)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(children: [
            // expanded: logo above the name
            Positioned.fill(
              child: Opacity(
                opacity: t,
                child: Padding(
                  padding: EdgeInsets.only(top: top),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black26,
                                blurRadius: 14,
                                offset: Offset(0, 6))
                          ],
                        ),
                        child: const AppLogo(size: 64),
                      )
                          .animate()
                          .scale(duration: 700.ms, curve: Curves.elasticOut)
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .moveY(
                              begin: -4,
                              end: 4,
                              duration: 1800.ms,
                              curve: Curves.easeInOut),
                      const SizedBox(height: 10),
                      const Text('Hari Hara Fresh Chicken',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold))
                          .animate()
                          .fadeIn(delay: 300.ms)
                          .slideY(begin: 0.4),
                    ],
                  ),
                ),
              ),
            ),
            // collapsed: small logo + name in a normal bar
            Positioned(
              left: 16,
              top: top,
              height: kToolbarHeight,
              child: Opacity(
                opacity: 1 - t,
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: const AppLogo(size: 24),
                  ),
                  const SizedBox(width: 10),
                  const Text('Hari Hara Fresh Chicken',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
        );
      }),
    );
  }
}

// ---------------------------------------------------------------- banner
class _Banner extends StatelessWidget {
  const _Banner();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [brand, Color(0xFFE53935)]),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
                color: brand.withOpacity(0.3),
                blurRadius: 16,
                offset: const Offset(0, 6))
          ],
        ),
        child: Row(children: [
          const Text('🚚', style: TextStyle(fontSize: 36))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveX(begin: -5, end: 5, duration: 900.ms, curve: Curves.easeInOut),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Fresh chicken, cut to order.\nFree delivery above ₹500!',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      ).animate().fadeIn(duration: 500.ms).slideX(begin: -0.1);
}

// ---------------------------------------------------------------- skeleton
class _Skeleton extends StatelessWidget {
  const _Skeleton();
  @override
  Widget build(BuildContext context) => Container(
        height: 84,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
      )
          .animate(onPlay: (c) => c.repeat())
          .shimmer(duration: 1200.ms, color: Colors.red.shade50);
}

// ---------------------------------------------------------------- item card
class _ItemCard extends StatelessWidget {
  final Item item;
  const _ItemCard(this.item);

  Widget _action(BuildContext context, CartState cart, double q) {
    if (!item.available) {
      return Container(
        key: const ValueKey('sold'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.grey.shade200, borderRadius: BorderRadius.circular(20)),
        child: const Text('Sold out',
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
      );
    }
    if (q == 0) {
      return FilledButton.tonal(
        key: const ValueKey('add'),
        style: FilledButton.styleFrom(
          foregroundColor: brand,
          backgroundColor: brand.withOpacity(0.12),
          padding: const EdgeInsets.symmetric(horizontal: 22),
        ),
        onPressed: () => cart.add(item),
        child: const Text('ADD', style: TextStyle(fontWeight: FontWeight.bold)),
      );
    }
    return Container(
      key: const ValueKey('stepper'),
      decoration: BoxDecoration(
          color: brand, borderRadius: BorderRadius.circular(22)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove, color: Colors.white, size: 20),
          onPressed: () => cart.remove(item),
        ),
        AnimatedSwitcher(
          duration: 180.ms,
          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
          child: Text(fmtQty(q, item.unit),
              key: ValueKey(q),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add, color: Colors.white, size: 20),
          onPressed: () => cart.add(item),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final q = cart.qtyOf(item.id);
    final inCart = q > 0;

    return Opacity(
      opacity: item.available ? 1 : 0.55,
      child: AnimatedContainer(
        duration: 250.ms,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: inCart ? brand.withOpacity(0.5) : Colors.transparent,
              width: 1.5),
          boxShadow: const [
            BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4))
          ],
        ),
        child: Row(children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
                color: Color(0xFFFFEBEE), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(item.emoji, style: const TextStyle(fontSize: 30)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (item.nameTe.isNotEmpty)
                Text(item.nameTe,
                    style: const TextStyle(color: Colors.black54, fontSize: 12)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: brand.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8)),
                child: Text('${rupees(item.price)} / ${item.unit}',
                    style: const TextStyle(
                        color: brand, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ]),
          ),
          AnimatedSwitcher(
            duration: 200.ms,
            transitionBuilder: (child, a) =>
                ScaleTransition(scale: a, child: child),
            child: _action(context, cart, q),
          ),
        ]),
      ),
    );
  }
}
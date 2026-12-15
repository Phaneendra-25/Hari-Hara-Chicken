import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'models.dart';

// ---- If numbers show 0, change these to match your orders documents ----
const _dateField = 'createdAt';
const _totalFields = ['total', 'grandTotal', 'amount', 'totalAmount'];
const _activeStatuses = {'placed', 'confirmed', 'out_for_delivery'};
// ------------------------------------------------------------------------

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

double _total(Map<String, dynamic> d) {
  for (final f in _totalFields) {
    final v = d[f];
    if (v is num) return v.toDouble();
  }
  return 0;
}

String _short(double v) =>
    v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final since = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 29));
    _stream = FirebaseFirestore.instance
        .collection('orders')
        .where(_dateField, isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .orderBy(_dateField, descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (c, s) {
        if (s.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                  'Could not load orders.\nCheck that your account has role = admin.',
                  textAlign: TextAlign.center),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final weekStart = today.subtract(const Duration(days: 6));

        int todayN = 0, weekN = 0, pendingN = 0;
        double todaySum = 0, weekSum = 0, monthSum = 0, pendingSum = 0;
        final perDay = List<double>.filled(7, 0);
        final pending = <Map<String, dynamic>>[];

        for (final doc in s.data!.docs) {
          final d = doc.data();
          final ts = d[_dateField];
          if (ts is! Timestamp) continue;
          final dt = ts.toDate();
          final status = (d['status'] ?? 'placed').toString();
          final amt = _total(d);

          if (status == 'cancelled') continue;

          monthSum += amt;
          if (!dt.isBefore(today)) {
            todayN++;
            todaySum += amt;
          }
          if (!dt.isBefore(weekStart)) {
            weekN++;
            weekSum += amt;
            final idx = DateTime(dt.year, dt.month, dt.day)
                .difference(weekStart)
                .inDays;
            if (idx >= 0 && idx < 7) perDay[idx] += amt;
          }
          if (_activeStatuses.contains(status)) {
            pendingN++;
            pendingSum += amt;
            pending.add(d);
          }
        }

        final maxDay = perDay.reduce((a, b) => a > b ? a : b);

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                _StatCard(
                    icon: Icons.today,
                    label: 'Today',
                    value: rupees(todaySum),
                    sub: '$todayN order${todayN == 1 ? '' : 's'}',
                    color: Colors.green),
                _StatCard(
                    icon: Icons.date_range,
                    label: 'This week',
                    value: rupees(weekSum),
                    sub: '$weekN order${weekN == 1 ? '' : 's'}',
                    color: Colors.blue),
                _StatCard(
                    icon: Icons.hourglass_bottom,
                    label: 'Pending',
                    value: rupees(pendingSum),
                    sub: '$pendingN to deliver',
                    color: Colors.orange),
                _StatCard(
                    icon: Icons.calendar_month,
                    label: 'Last 30 days',
                    value: rupees(monthSum),
                    sub: 'total sales',
                    color: brand),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Last 7 days',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 14),
                SizedBox(
                  height: 150,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: _Bar(
                            value: perDay[i],
                            fraction: maxDay == 0 ? 0 : perDay[i] / maxDay,
                            label: _dayNames[
                                weekStart.add(Duration(days: i)).weekday - 1],
                            highlight: i == 6,
                          ),
                        ),
                    ],
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Text('Pending orders ($pendingN)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            if (pending.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('🎉 No pending orders')),
              ),
            for (final d in pending.take(15))
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Icon(Icons.receipt_long,
                      color: statusColor((d['status'] ?? 'placed').toString())),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        (d['name'] ?? d['customerName'] ?? d['phone'] ?? 'Customer')
                            .toString(),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${fmtDate(d[_dateField])}  •  ${statusLabels[d['status']] ?? d['status'] ?? ''}',
                        style: const TextStyle(color: Colors.black54, fontSize: 12),
                      ),
                    ]),
                  ),
                  Text(rupees(_total(d)),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
              ),
            if (pending.length > 15)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Center(
                    child: Text('+ ${pending.length - 15} more in the Delivery tab',
                        style: const TextStyle(color: Colors.black54))),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value, sub;
  final Color color;
  const _StatCard(
      {required this.icon,
      required this.label,
      required this.value,
      required this.sub,
      required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.12), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(color: Colors.black54, fontSize: 13)),
            ]),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            ),
            Text(sub, style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ],
        ),
      );
}

class _Bar extends StatelessWidget {
  final double value, fraction;
  final String label;
  final bool highlight;
  const _Bar(
      {required this.value,
      required this.fraction,
      required this.label,
      required this.highlight});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(value == 0 ? '' : _short(value),
              style: const TextStyle(fontSize: 10, color: Colors.black54)),
          const SizedBox(height: 2),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (c, f, _) => Container(
              height: 4 + 96 * f,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: highlight ? brand : brand.withOpacity(0.35),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      );
}
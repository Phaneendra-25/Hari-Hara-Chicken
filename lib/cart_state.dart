import 'package:flutter/foundation.dart';
import 'models.dart';

class CartState extends ChangeNotifier {
  final Map<String, double> _qty = {};
  final Map<String, Item> _items = {};

  String? couponCode;
  double _percent = 0, _maxDiscount = 0, _minOrder = 0;

  static const freeDeliveryAbove = 500.0;
  static const deliveryCharge = 30.0;

  double step(Item i) => i.unit == 'kg' ? 0.5 : 1;
  double qtyOf(String id) => _qty[id] ?? 0;

  void add(Item i) {
    _items[i.id] = i;
    _qty[i.id] = qtyOf(i.id) + step(i);
    notifyListeners();
  }

  void remove(Item i) {
    final q = qtyOf(i.id) - step(i);
    if (q <= 0) {
      _qty.remove(i.id);
    } else {
      _qty[i.id] = q;
    }
    notifyListeners();
  }

  List<MapEntry<Item, double>> get lines =>
      _qty.entries.map((e) => MapEntry(_items[e.key]!, e.value)).toList();

  bool get isEmpty => _qty.isEmpty;
  int get count => _qty.length;

  double get subtotal => lines.fold(0.0, (s, e) => s + e.key.price * e.value);

  double get discount {
    if (couponCode == null || subtotal < _minOrder) return 0;
    var d = subtotal * _percent / 100;
    if (_maxDiscount > 0 && d > _maxDiscount) d = _maxDiscount;
    return d;
  }

  double get deliveryFee =>
      subtotal == 0 ? 0 : (subtotal - discount >= freeDeliveryAbove ? 0 : deliveryCharge);

  double get total => subtotal - discount + deliveryFee;

  void applyCoupon(String code, double percent, double maxDiscount, double minOrder) {
    couponCode = code;
    _percent = percent;
    _maxDiscount = maxDiscount;
    _minOrder = minOrder;
    notifyListeners();
  }

  void clearCoupon() {
    couponCode = null;
    notifyListeners();
  }

  void clear() {
    _qty.clear();
    couponCode = null;
    notifyListeners();
  }
}

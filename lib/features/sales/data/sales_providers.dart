import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/services/cart_calculator.dart';

final cartCalculatorProvider = Provider<CartCalculator>((ref) {
  return const CartCalculator();
});

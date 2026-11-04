import 'package:meta/meta.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';

@immutable
class StockReceiptItemInput {
  const StockReceiptItemInput({
    required this.productId,
    this.packageId,
    required this.qty,
    required this.unitCost,
  });

  final int productId;
  final int? packageId;
  final Qty qty;
  final Money unitCost;

  /// Line total in piasters = roundDiv(qty.milli * unitCost.piasters, 1000).
  Money get lineTotal => unitCost.mulQty(qty);

  StockReceiptItemInput copyWith({
    int? productId,
    int? packageId,
    Qty? qty,
    Money? unitCost,
  }) {
    return StockReceiptItemInput(
      productId: productId ?? this.productId,
      packageId: packageId ?? this.packageId,
      qty: qty ?? this.qty,
      unitCost: unitCost ?? this.unitCost,
    );
  }
}

@immutable
class StockReceiptInput {
  const StockReceiptInput({
    this.supplierId,
    this.note,
    required this.items,
  });

  final int? supplierId;
  final String? note;
  final List<StockReceiptItemInput> items;

  /// Sum of all line totals.
  Money get totalCost => items.fold<Money>(
        const Money.zero(),
        (sum, item) => sum + item.lineTotal,
      );
}

@immutable
class StockReceiptItemWithDetails {
  const StockReceiptItemWithDetails({
    required this.item,
    required this.product,
    this.package,
    required this.unit,
  });

  final StockReceiptItem item;
  final Product product;
  final ProductPackage? package;
  final Unit unit;

  Qty get qty => Qty(item.qtyMilli);
  Qty get baseQty => Qty(item.baseQtyMilli);
  Money get unitCost => Money(item.unitCost);
  Money get lineTotal => Money(item.lineTotal);
  String get displayUnitName => package?.name ?? unit.name;
}

@immutable
class StockReceiptWithDetails {
  const StockReceiptWithDetails({
    required this.receipt,
    this.supplier,
    required this.user,
    required this.items,
  });

  final StockReceipt receipt;
  final Supplier? supplier;
  final User user;
  final List<StockReceiptItemWithDetails> items;

  Money get totalCost => Money(receipt.totalCost);
}

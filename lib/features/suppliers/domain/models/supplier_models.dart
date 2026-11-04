import 'package:meta/meta.dart';
import '../../../../core/db/app_database.dart';

@immutable
class SupplierInput {
  const SupplierInput({
    required this.name,
    this.phone,
    this.address,
    this.notes,
    this.isActive = true,
  });

  final String name;
  final String? phone;
  final String? address;
  final String? notes;
  final bool isActive;

  SupplierInput copyWith({
    String? name,
    String? phone,
    String? address,
    String? notes,
    bool? isActive,
  }) {
    return SupplierInput(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
    );
  }
}

@immutable
class SupplierWithStats {
  const SupplierWithStats({
    required this.supplier,
    required this.receiptsCount,
    required this.totalPurchasesPiasters,
    this.lastReceiptAt,
  });

  final Supplier supplier;
  final int receiptsCount;
  final int totalPurchasesPiasters;
  final DateTime? lastReceiptAt;
}

import 'package:meta/meta.dart';
import '../../../../core/db/app_database.dart';

@immutable
class CategoryWithCount {
  const CategoryWithCount({
    required this.category,
    required this.productCount,
  });

  final Category category;
  final int productCount;

  int get id => category.id;
  String get uuid => category.uuid;
  String get name => category.name;
  int get sortOrder => category.sortOrder;
  bool get isActive => category.isActive;
  DateTime get createdAt => category.createdAt;
  DateTime get updatedAt => category.updatedAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryWithCount &&
          runtimeType == other.runtimeType &&
          category == other.category &&
          productCount == other.productCount;

  @override
  int get hashCode => Object.hash(category, productCount);
}

@immutable
class UnitWithCount {
  const UnitWithCount({
    required this.unit,
    required this.productCount,
  });

  final Unit unit;
  final int productCount;

  int get id => unit.id;
  String get name => unit.name;
  bool get allowFraction => unit.allowFraction;
  bool get isSystem => unit.isSystem;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnitWithCount &&
          runtimeType == other.runtimeType &&
          unit == other.unit &&
          productCount == other.productCount;

  @override
  int get hashCode => Object.hash(unit, productCount);
}

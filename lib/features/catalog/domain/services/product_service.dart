import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../data/product_repository.dart';
import '../models/product_models.dart';
import 'barcode_normalizer.dart';

class ProductService {
  ProductService({
    required ProductRepository productRepository,
    required AuditService auditService,
    required PermissionService permissionService,
  })  : _repo = productRepository,
        _audit = auditService,
        _perms = permissionService;

  final ProductRepository _repo;
  final AuditService _audit;
  final PermissionService _perms;

  /// Creates a new product with all its barcodes, optional opening stock, and audit log.
  Future<ProductWithDetails> createProduct(
    ProductInput input, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);
    _validateProductInput(input);

    // Validate barcode uniqueness across product barcodes and package barcodes
    final allBarcodes = <String>[
      ...input.barcodes,
      for (final p in input.packages)
        if (p.barcode != null && p.barcode!.trim().isNotEmpty) p.barcode!,
    ];
    await _validateBarcodesUnique(allBarcodes);

    final productId = await _repo.createProduct(input, userId: userId);

    // Audit log
    await _audit.log(
      userId: userId,
      action: 'product.create',
      entity: 'product',
      entityId: productId,
      details: {
        'name': input.name.trim(),
        'sell_price': input.sellPrice,
        'cost_price': input.costPrice,
        if (input.openingStockMilli != null && input.openingStockMilli! > 0)
          'opening_stock_milli': input.openingStockMilli,
      },
    );

    final created = await _repo.getProductById(productId);
    if (created == null) {
      throw const NotFoundException(entity: 'product', message: 'تعذر استرجاع المنتج بعد إضافته');
    }
    return created;
  }

  /// Quickly creates a product (e.g. from POS unknown barcode dialog or quick-add sheet).
  ///
  /// Permission rules:
  /// - Manager and Owner are always allowed.
  /// - Cashier is allowed if and only if [allowCashierQuickAdd] setting is enabled.
  /// - Otherwise throws [UnauthorizedException].
  Future<ProductWithDetails> quickCreate(
    QuickProductInput input, {
    required int userId,
    required UserRole userRole,
    bool allowCashierQuickAdd = true,
  }) async {
    final isManagerOrHigher = userRole == UserRole.manager || userRole == UserRole.owner;
    if (!isManagerOrHigher) {
      if (!allowCashierQuickAdd) {
        throw const PermissionDeniedException(
          permission: 'allow_cashier_quick_add',
          message: 'خاصية الإضافة السريعة للكاشير غير مفعّلة، يرجى طلب موافقة المدير',
        );
      }
    }

    final trimmedName = input.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'product_name_required',
        message: 'اسم المنتج مطلوب',
      );
    }

    if (input.sellPrice <= 0) {
      throw const ValidationException(
        field: 'sellPrice',
        key: 'product_sell_price_positive',
        message: 'سعر البيع يجب أن يكون أكبر من صفر',
      );
    }

    if (input.costPrice < 0) {
      throw const ValidationException(
        field: 'costPrice',
        key: 'product_cost_price_negative',
        message: 'سعر الشراء لا يمكن أن يكون سالباً',
      );
    }

    // Resolve unit: if not provided, find default 'قطعة' or first unit
    final int resolvedUnitId;
    if (input.unitId != null) {
      resolvedUnitId = input.unitId!;
    } else {
      final defaultUnit = await _repo.getDefaultUnit();
      if (defaultUnit == null) {
        throw const BusinessRuleException(
          key: 'no_units_available',
          message: 'لا توجد وحدات قياس مسجلة في النظام',
        );
      }
      resolvedUnitId = defaultUnit.id;
    }

    // Resolve category: if not provided, find default 'عام' or first category
    int? resolvedCategoryId = input.categoryId;
    if (resolvedCategoryId == null) {
      final defaultCategory = await _repo.getDefaultCategory();
      resolvedCategoryId = defaultCategory?.id;
    }

    // Process barcode if provided
    final List<String> barcodes = [];
    final trimmedBarcode = input.barcode?.trim();
    if (trimmedBarcode != null && trimmedBarcode.isNotEmpty) {
      final normalized = BarcodeNormalizer.normalize(trimmedBarcode);
      barcodes.add(normalized);
      await _validateBarcodesUnique(barcodes);
    }

    final productInput = ProductInput(
      name: trimmedName,
      unitId: resolvedUnitId,
      sellPrice: input.sellPrice,
      costPrice: input.costPrice,
      categoryId: resolvedCategoryId,
      trackStock: input.trackStock,
      openingStockMilli: input.openingStockMilli,
      barcodes: barcodes,
      primaryBarcode: barcodes.isNotEmpty ? barcodes.first : null,
    );

    final productId = await _repo.createProduct(productInput, userId: userId);

    await _audit.log(
      userId: userId,
      action: 'product.quick_create',
      entity: 'product',
      entityId: productId,
      details: {
        'name': trimmedName,
        'sell_price': input.sellPrice,
        'cost_price': input.costPrice,
        if (barcodes.isNotEmpty) 'barcode': barcodes.first,
        if (input.openingStockMilli != null && input.openingStockMilli! > 0)
          'opening_stock_milli': input.openingStockMilli,
        'created_by_role': userRole.name,
      },
    );

    final created = await _repo.getProductById(productId);
    if (created == null) {
      throw const NotFoundException(
        entity: 'product',
        message: 'تعذر استرجاع المنتج بعد إضافته',
      );
    }
    return created;
  }

  /// Updates an existing product, auditing any sell price changes.
  Future<ProductWithDetails> updateProduct(
    int productId,
    ProductInput input, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);
    _validateProductInput(input);

    final existing = await _repo.getProductById(productId);
    if (existing == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج المراد تعديله غير موجود');
    }

    // Validate barcode uniqueness across OTHER products (including package barcodes)
    final allBarcodes = <String>[
      ...input.barcodes,
      for (final p in input.packages)
        if (p.barcode != null && p.barcode!.trim().isNotEmpty) p.barcode!,
    ];
    await _validateBarcodesUnique(allBarcodes, excludeProductId: productId);

    // Check for price changes and record audit before/with update
    if (existing.sellPrice != input.sellPrice) {
      await _audit.log(
        userId: userId,
        action: 'product.price_change',
        entity: 'product',
        entityId: productId,
        details: {
          'name': input.name.trim(),
          'old_sell_price': existing.sellPrice,
          'new_sell_price': input.sellPrice,
          if (existing.costPrice != input.costPrice) ...{
            'old_cost_price': existing.costPrice,
            'new_cost_price': input.costPrice,
          },
        },
      );
    }

    await _repo.updateProduct(productId, input, userId: userId);

    await _audit.log(
      userId: userId,
      action: 'product.update',
      entity: 'product',
      entityId: productId,
      details: {
        'name': input.name.trim(),
        'sell_price': input.sellPrice,
      },
    );

    final updated = await _repo.getProductById(productId);
    if (updated == null) {
      throw const NotFoundException(entity: 'product', message: 'تعذر استرجاع المنتج بعد تعديله');
    }
    return updated;
  }

  /// Deactivates a product.
  Future<void> deactivateProduct(
    int productId, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);

    final existing = await _repo.getProductById(productId);
    if (existing == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج غير موجود');
    }

    await _repo.setProductActive(productId, false);

    await _audit.log(
      userId: userId,
      action: 'product.deactivate',
      entity: 'product',
      entityId: productId,
      details: {'name': existing.name},
    );
  }

  /// Activates a product.
  Future<void> activateProduct(
    int productId, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);

    final existing = await _repo.getProductById(productId);
    if (existing == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج غير موجود');
    }

    await _repo.setProductActive(productId, true);

    await _audit.log(
      userId: userId,
      action: 'product.activate',
      entity: 'product',
      entityId: productId,
      details: {'name': existing.name},
    );
  }

  /// Quick-add API for fast creation directly from POS sale screen or scanner.
  Future<ProductWithDetails> quickAddProduct({
    required String name,
    required int sellPrice,
    required int unitId,
    required int userId,
    int costPrice = 0,
    String? barcode,
    int? categoryId,
    int? openingStockMilli,
    UserRole userRole = UserRole.manager,
  }) async {
    final cleanBarcode = barcode != null ? BarcodeNormalizer.normalize(barcode) : null;
    final barcodes = cleanBarcode != null && cleanBarcode.isNotEmpty ? [cleanBarcode] : <String>[];

    final input = ProductInput(
      name: name,
      sellPrice: sellPrice,
      costPrice: costPrice,
      unitId: unitId,
      categoryId: categoryId,
      barcodes: barcodes,
      primaryBarcode: cleanBarcode,
      openingStockMilli: openingStockMilli,
      trackStock: true,
      isActive: true,
    );

    return createProduct(input, userId: userId, userRole: userRole);
  }

  void _ensurePermission(UserRole role, Permission permission) {
    if (!_perms.hasPermission(role: role, permission: permission)) {
      throw PermissionDeniedException(
        permission: permission.name,
        message: 'ليس لديك صلاحية لإجراء هذه العملية',
      );
    }
  }

  void _validateProductInput(ProductInput input) {
    final trimmedName = input.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'name_empty',
        message: 'اسم المنتج مطلوب',
      );
    }
    if (trimmedName.length > 120) {
      throw const ValidationException(
        field: 'name',
        key: 'name_too_long',
        message: 'اسم المنتج يجب ألا يتجاوز 120 حرفاً',
      );
    }
    if (input.sellPrice < 0) {
      throw const ValidationException(
        field: 'sellPrice',
        key: 'price_negative',
        message: 'سعر البيع لا يمكن أن يكون سالباً',
      );
    }
    if (input.costPrice < 0) {
      throw const ValidationException(
        field: 'costPrice',
        key: 'cost_negative',
        message: 'سعر التكلفة لا يمكن أن يكون سالباً',
      );
    }
    if (input.wholesalePrice != null && input.wholesalePrice! < 0) {
      throw const ValidationException(
        field: 'wholesalePrice',
        key: 'wholesale_negative',
        message: 'سعر الجملة لا يمكن أن يكون سالباً',
      );
    }
    if (input.minStockMilli < 0) {
      throw const ValidationException(
        field: 'minStock',
        key: 'min_stock_negative',
        message: 'الحد الأدنى للمخزون لا يمكن أن يكون سالباً',
      );
    }
    if (input.openingStockMilli != null && input.openingStockMilli! < 0) {
      throw const ValidationException(
        field: 'openingStock',
        key: 'opening_stock_negative',
        message: 'الرصيد الافتتاحي لا يمكن أن يكون سالباً',
      );
    }
    for (final pkg in input.packages) {
      final pkgName = pkg.name.trim();
      if (pkgName.isEmpty) {
        throw const ValidationException(
          field: 'package.name',
          key: 'package_name_empty',
          message: 'اسم العبوة مطلوب',
        );
      }
      if (pkgName.length > 80) {
        throw const ValidationException(
          field: 'package.name',
          key: 'package_name_too_long',
          message: 'اسم العبوة يجب ألا يتجاوز 80 حرفاً',
        );
      }
      if (pkg.factorMilli <= 0) {
        throw const ValidationException(
          field: 'package.factorMilli',
          key: 'package_factor_invalid',
          message: 'معامل التحويل للعبوة يجب أن يكون أكبر من صفر',
        );
      }
      if (pkg.sellPrice != null && pkg.sellPrice! < 0) {
        throw const ValidationException(
          field: 'package.sellPrice',
          key: 'package_sell_price_negative',
          message: 'سعر بيع العبوة لا يمكن أن يكون سالباً',
        );
      }
      if (pkg.wholesalePrice != null && pkg.wholesalePrice! < 0) {
        throw const ValidationException(
          field: 'package.wholesalePrice',
          key: 'package_wholesale_price_negative',
          message: 'سعر جملة العبوة لا يمكن أن يكون سالباً',
        );
      }
    }
  }

  /// Adds a package to an existing product.
  Future<ProductPackage> createPackage(
    int productId,
    ProductPackageInput input, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);

    final product = await _repo.getProductById(productId);
    if (product == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج غير موجود');
    }

    if (input.name.trim().isEmpty) {
      throw const ValidationException(
        field: 'package.name',
        key: 'package_name_empty',
        message: 'اسم العبوة مطلوب',
      );
    }
    if (input.factorMilli <= 0) {
      throw const ValidationException(
        field: 'package.factorMilli',
        key: 'package_factor_invalid',
        message: 'معامل التحويل للعبوة يجب أن يكون أكبر من صفر',
      );
    }
    if (input.sellPrice != null && input.sellPrice! < 0) {
      throw const ValidationException(
        field: 'package.sellPrice',
        key: 'package_sell_price_negative',
        message: 'سعر بيع العبوة لا يمكن أن يكون سالباً',
      );
    }
    if (input.wholesalePrice != null && input.wholesalePrice! < 0) {
      throw const ValidationException(
        field: 'package.wholesalePrice',
        key: 'package_wholesale_price_negative',
        message: 'سعر جملة العبوة لا يمكن أن يكون سالباً',
      );
    }

    if (input.barcode != null && input.barcode!.trim().isNotEmpty) {
      await _validateBarcodesUnique([input.barcode!], excludeProductId: productId);
    }

    final packageId = await _repo.createPackage(productId, input);

    await _audit.log(
      userId: userId,
      action: 'package.create',
      entity: 'product_package',
      entityId: packageId,
      details: {
        'productId': productId,
        'productName': product.name,
        'packageName': input.name.trim(),
        'factorMilli': input.factorMilli,
        'sellPrice': input.sellPrice,
        'wholesalePrice': input.wholesalePrice,
        'barcode': input.barcode,
      },
    );

    final packages = await _repo.getPackagesByProductId(productId, activeOnly: false);
    return packages.firstWhere((p) => p.id == packageId);
  }

  /// Updates an existing package.
  Future<void> updatePackage(
    int productId,
    int packageId,
    ProductPackageInput input, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);

    final product = await _repo.getProductById(productId);
    if (product == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج غير موجود');
    }

    if (input.name.trim().isEmpty) {
      throw const ValidationException(
        field: 'package.name',
        key: 'package_name_empty',
        message: 'اسم العبوة مطلوب',
      );
    }
    if (input.factorMilli <= 0) {
      throw const ValidationException(
        field: 'package.factorMilli',
        key: 'package_factor_invalid',
        message: 'معامل التحويل للعبوة يجب أن يكون أكبر من صفر',
      );
    }
    if (input.sellPrice != null && input.sellPrice! < 0) {
      throw const ValidationException(
        field: 'package.sellPrice',
        key: 'package_sell_price_negative',
        message: 'سعر بيع العبوة لا يمكن أن يكون سالباً',
      );
    }
    if (input.wholesalePrice != null && input.wholesalePrice! < 0) {
      throw const ValidationException(
        field: 'package.wholesalePrice',
        key: 'package_wholesale_price_negative',
        message: 'سعر جملة العبوة لا يمكن أن يكون سالباً',
      );
    }

    if (input.barcode != null && input.barcode!.trim().isNotEmpty) {
      await _validateBarcodesUnique([input.barcode!], excludeProductId: productId);
    }

    await _repo.updatePackage(packageId, input);

    await _audit.log(
      userId: userId,
      action: 'package.update',
      entity: 'product_package',
      entityId: packageId,
      details: {
        'productId': productId,
        'productName': product.name,
        'packageName': input.name.trim(),
        'factorMilli': input.factorMilli,
        'sellPrice': input.sellPrice,
        'wholesalePrice': input.wholesalePrice,
        'barcode': input.barcode,
      },
    );
  }

  /// Deletes or deactivates a package.
  Future<void> deletePackage(
    int productId,
    int packageId, {
    required int userId,
    UserRole userRole = UserRole.manager,
  }) async {
    _ensurePermission(userRole, Permission.manageCatalog);

    final product = await _repo.getProductById(productId);
    if (product == null) {
      throw const NotFoundException(entity: 'product', message: 'المنتج غير موجود');
    }

    await _repo.deletePackage(packageId);

    await _audit.log(
      userId: userId,
      action: 'package.delete',
      entity: 'product_package',
      entityId: packageId,
      details: {
        'productId': productId,
        'productName': product.name,
      },
    );
  }

  Future<void> _validateBarcodesUnique(
    List<String> barcodes, {
    int? excludeProductId,
  }) async {
    final seenInInput = <String>{};
    for (final rawBarcode in barcodes) {
      final cleanBarcode = BarcodeNormalizer.normalize(rawBarcode);
      if (cleanBarcode.isEmpty) continue;

      if (seenInInput.contains(cleanBarcode)) {
        throw ValidationException(
          field: 'barcode',
          key: 'duplicate_in_input',
          message: 'تم تكرار الباركود $cleanBarcode في نفس المنتج',
        );
      }
      seenInInput.add(cleanBarcode);

      final owner = await _repo.findBarcodeOwner(
        cleanBarcode,
        excludeProductId: excludeProductId,
      );

      if (owner != null) {
        throw DuplicateBarcodeException(
          barcode: cleanBarcode,
          owningProductName: owner.name,
        );
      }
    }
  }
}

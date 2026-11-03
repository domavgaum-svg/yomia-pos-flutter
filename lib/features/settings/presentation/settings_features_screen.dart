import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/settings/feature_flags.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';

class SettingsFeaturesScreen extends ConsumerStatefulWidget {
  const SettingsFeaturesScreen({super.key});

  @override
  ConsumerState<SettingsFeaturesScreen> createState() => _SettingsFeaturesScreenState();
}

class _SettingsFeaturesScreenState extends ConsumerState<SettingsFeaturesScreen> {
  bool _isSaving = false;

  User _getCurrentOperator(WidgetRef ref) {
    final user = ref.read(currentUserProvider);
    if (user != null) return user;
    return User(
      id: 1,
      uuid: 'system',
      name: 'المدير',
      role: 'owner',
      pinHash: Uint8List(0),
      pinSalt: Uint8List(0),
      pinIterations: 10,
      failedAttempts: 0,
      isActive: true,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _handleToggleSetting(String key, bool newValue) async {
    setState(() => _isSaving = true);
    final operator = _getCurrentOperator(ref);
    final service = ref.read(modeSwitchServiceProvider);

    try {
      await service.setSetting(
        key,
        newValue ? '1' : '0',
        operator: operator,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحديث الإعداد بنجاح'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } on BusinessRuleException catch (e) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.warning_amber_rounded, color: BrandColors.error, size: 36),
            title: const Text('تعذر إيقاف الخاصية'),
            content: Text(e.message),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء حفظ الإعداد: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleValueChange(String key, String newValue) async {
    setState(() => _isSaving = true);
    final operator = _getCurrentOperator(ref);
    final service = ref.read(modeSwitchServiceProvider);

    try {
      await service.setSetting(
        key,
        newValue,
        operator: operator,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء حفظ الإعداد: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _showModeSwitchDialog(AppMode currentMode) async {
    final targetMode =
        currentMode == AppMode.retail ? AppMode.wholesale : AppMode.retail;

    final targetTitle =
        targetMode == AppMode.wholesale ? 'نمط الجملة والموزعين' : 'نمط التجزئة والمحلات';
    final targetDesc = targetMode == AppMode.wholesale
        ? 'التحويل إلى نمط الجملة سيقوم بتفعيل: البيع الآجل وحسابات العملاء، فواتير A4، أسعار الجملة، استلام بضاعة الموردين، وإعادة ترتيب الشريط السفلي ليناسب التجارة والتوزيع.'
        : 'التحويل إلى نمط التجزئة سيقوم بتفعيل إعدادات السوبر ماركت والمحلات: البيع السريع بالباركود والإيصالات الحرارية، وإعادة ترتيب الشريط السفلي.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          targetMode == AppMode.wholesale
              ? Icons.storefront_outlined
              : Icons.shopping_basket_outlined,
          color: BrandColors.primary,
          size: 40,
        ),
        title: Text('تغيير نمط العمل إلى: $targetTitle'),
        content: Text(
          '$targetDesc\n\nهل تود تأكيد تطبيق إعدادات هذا النمط الآن؟',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('تأكيد التحويل'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    final operator = _getCurrentOperator(ref);
    final service = ref.read(modeSwitchServiceProvider);

    try {
      await service.switchMode(targetMode, operator: operator);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم التحويل بنجاح إلى $targetTitle وتطبيق الإعدادات'),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } on BusinessRuleException catch (e) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.error_outline, color: BrandColors.error, size: 40),
            title: const Text('تعذر تحويل نمط العمل'),
            content: Text(e.message),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء تحويل النمط: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final flags = ref.watch(currentFeatureFlagsProvider);

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: const Text('الميزات وأنماط العمل', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Mode Header Card
              _buildModeCard(flags),
              const SizedBox(height: 16),

              // Pricing, Invoicing & Policy Section
              _buildSectionHeader('الخيارات الأساسية والتسعير', Icons.tune),
              _buildPricingOptionsCard(flags),
              const SizedBox(height: 16),

              // Customers & Credit Section
              _buildSectionHeader('العملاء وحسابات الآجل', Icons.people_outline),
              _buildCard([
                _buildSwitch(
                  title: 'تفعيل نظام العملاء',
                  subtitle: 'إمكانية تسجيل بيانات العملاء وحفظ سجلاتهم',
                  value: flags.customersEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.customersEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'تفعيل البيع الآجل (الشكك)',
                  subtitle: 'السماح بإصدار فواتير بيع آجل وتقسيط الحسابات',
                  value: flags.creditSalesEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.creditSalesEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'إلزام اختيار عميل عند البيع الآجل',
                  subtitle: 'منع إتمام أي فاتورة آجلة بدون ربطها بعميل مسجل',
                  value: flags.requireCustomerOnCredit,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.requireCustomerOnCredit, val),
                ),
              ]),
              const SizedBox(height: 16),

              // Wholesale & Pricing Section
              _buildSectionHeader('الأسعار والخصومات', Icons.price_change_outlined),
              _buildCard([
                _buildSwitch(
                  title: 'تفعيل سعر الجملة للمنتجات',
                  subtitle: 'إضافة حقل سعر جملة إضافي لكل منتج بجانب السعر القطاعي',
                  value: flags.wholesalePriceEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.wholesalePriceEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'السماح للكاشير بتعديل سعر البيع',
                  subtitle: 'إمكانية تعديل سعر الوحدة يدوياً أثناء إنشاء الفاتورة (للمديرين)',
                  value: flags.priceEditAtSale,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.priceEditAtSale, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'تفعيل الخصومات على الفاتورة',
                  subtitle: 'إمكانية تطبيق نسبة أو قيمة خصم على الأصناف أو إجمالي الفاتورة',
                  value: flags.discountsEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.discountsEnabled, val),
                ),
              ]),
              const SizedBox(height: 16),

              // Warehouse & Inventory Section
              _buildSectionHeader('المخزن والتوريد', Icons.warehouse_outlined),
              _buildCard([
                _buildSwitch(
                  title: 'تفعيل العبوات والكرتونة',
                  subtitle: 'بيع وشراء الأصناف بوحدات الكرتونة والعلبة مع تحويل آلي للمخزون',
                  value: flags.packagesEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.packagesEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'تفعيل الموردين',
                  subtitle: 'دليل بيانات الموردين وسجل تعاملاتهم التجارية',
                  value: flags.suppliersEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.suppliersEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'تفعيل إيصالات استلام البضاعة',
                  subtitle: 'تسجيل استلام بضاعة جديدة وتحديث كميات وأسعار تكلفة المخزن',
                  value: flags.stockReceiptsEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.stockReceiptsEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'السماح بالبيع بالسالب (دون رصيد مخزن)',
                  subtitle: 'البيع حتى لو كان المخزون المتاح صفر أو أقل مع إظهار تنبيه تحذيري',
                  value: flags.allowNegativeStock,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.allowNegativeStock, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'تنبيهات نواقص المخزون',
                  subtitle: 'إظهار شارات حمراء وتحذيرات عندما يصل رصيد الصنف للحد الأدنى',
                  value: flags.lowStockAlerts,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.lowStockAlerts, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'الجرد الأعمى (إخفاء رصيد النظام)',
                  subtitle: 'إخفاء الرصيد المتوقع في النظام أثناء عملية الجرد لمنع التلاعب',
                  value: flags.blindStockCount,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.blindStockCount, val),
                ),
              ]),
              const SizedBox(height: 16),

              // Operational & Cashier Options
              _buildSectionHeader('الورديات والتشغيل', Icons.point_of_sale_outlined),
              _buildCard([
                _buildSwitch(
                  title: 'تعليق الفواتير (Park / Resume)',
                  subtitle: 'السماح بتعليق فاتورة مؤقتاً لخدمة زبون آخر واستئنافها لاحقاً',
                  value: flags.heldCartsEnabled,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.heldCartsEnabled, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'إظهار سعر التكلفة للكاشير',
                  subtitle: 'السماح للكاشير برؤية أسعار شراء وتكلفة المنتجات',
                  value: flags.showCostToCashier,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.showCostToCashier, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'إضافة سريعة للمنتجات غير المسجلة',
                  subtitle: 'إمكانية إضافة صنف جديد فوراً عند قراءة باركود غير مسجل في شاشة البيع',
                  value: flags.allowCashierQuickAdd,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.allowCashierQuickAdd, val),
                ),
                const Divider(height: 1),
                _buildSwitch(
                  title: 'النسخ الاحتياطي التلقائي اليومي',
                  subtitle: 'أخذ نسخة احتياطية آمنة في ذاكرة الجهاز تلقائياً مع إغلاق كل وردية',
                  value: flags.autoLocalBackup,
                  onChanged: (val) => _handleToggleSetting(SettingsKeys.autoLocalBackup, val),
                ),
              ]),
              const SizedBox(height: 32),
            ],
          ),
          if (_isSaving)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildModeCard(FeatureFlags flags) {
    final isWholesale = flags.isWholesale;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: BorderSide(
          color: isWholesale ? BrandColors.brandAmber : BrandColors.brandGreen,
          width: 1.5,
        ),
      ),
      color: (isWholesale ? BrandColors.brandAmber : BrandColors.brandGreen)
          .withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: isWholesale ? BrandColors.brandAmber : BrandColors.brandGreen,
                  child: Icon(
                    isWholesale ? Icons.storefront : Icons.store,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'نمط العمل النشط حالياً',
                        style: TextStyle(
                          fontSize: 12,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        isWholesale ? 'نمط الجملة والموزعين' : 'نمط التجزئة والمحلات',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: isWholesale ? BrandColors.brandAmber : BrandColors.brandGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => _showModeSwitchDialog(flags.mode),
                  child: const Text('تغيير النمط'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isWholesale
                  ? 'تم تهيئة النظام لحسابات كبار العملاء والتوزيع: فواتير A4، البيع الآجل، العبوات، استلام الموردين، وتبويبات مخصصة للعملاء والمخزن.'
                  : 'تم تهيئة النظام لنقاط البيع السريعة: إيصالات رول حراري، مسح الباركود، ورديات الكاشير، وتبويبات مخصصة للبيع الفوري والمنتجات.',
              style: const TextStyle(
                fontSize: 13,
                color: BrandColors.ink,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPricingOptionsCard(FeatureFlags flags) {
    return _buildCard([
      // Default Price Tier
      ListTile(
        title: const Text('فئة السعر الافتراضية'),
        subtitle: const Text('السعر المستخدم تلقائياً عند إضافة صنف للفاتورة'),
        trailing: DropdownButton<String>(
          value: flags.defaultPriceTier,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: 'retail', child: Text('قطاعي')),
            DropdownMenuItem(value: 'wholesale', child: Text('جملة')),
          ],
          onChanged: (val) {
            if (val != null) {
              _handleValueChange(SettingsKeys.defaultPriceTier, val);
            }
          },
        ),
      ),
      const Divider(height: 1),
      // Receipt Format
      ListTile(
        title: const Text('شكل الإيصال الافتراضي'),
        subtitle: const Text('تنسيق الطباعة والمشاركة المعتمد'),
        trailing: DropdownButton<String>(
          value: flags.receiptFormat,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: 'thermal80', child: Text('حراري (80 مم)')),
            DropdownMenuItem(value: 'a4', child: Text('صفحة A4')),
          ],
          onChanged: (val) {
            if (val != null) {
              _handleValueChange(SettingsKeys.receiptFormat, val);
            }
          },
        ),
      ),
      const Divider(height: 1),
      // Credit Limit Policy
      ListTile(
        title: const Text('سياسة الحد الائتماني للعميل'),
        subtitle: const Text('الإجراء المتخذ عند تجاوز العميل حده الائتماني في البيع الآجل'),
        trailing: DropdownButton<String>(
          value: flags.creditLimitPolicy,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: 'off', child: Text('إيقاف الفحص')),
            DropdownMenuItem(value: 'warn', child: Text('تحذير مع تأكيد')),
            DropdownMenuItem(value: 'block', child: Text('منع البيع (إذن مدير)')),
          ],
          onChanged: (val) {
            if (val != null) {
              _handleValueChange(SettingsKeys.creditLimitPolicy, val);
            }
          },
        ),
      ),
    ]);
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4, right: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: BrandColors.primary),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: BrandColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      color: BrandColors.card,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSwitch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

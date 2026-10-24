import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/audit/audit_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/pin_hasher.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/brand_mark.dart';
import '../setup_service.dart';

final setupServiceProvider = Provider<SetupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final repo = ref.watch(settingsRepositoryProvider);
  final audit = ref.watch(auditServiceProvider);
  final clock = ref.watch(clockProvider);
  return SetupService(
    db: db,
    settingsRepo: repo,
    auditService: audit,
    clock: clock,
  );
});

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final PageController _pageController = PageController();
  final _formKeyBusiness = GlobalKey<FormState>();
  final _formKeyOwner = GlobalKey<FormState>();

  int _currentPage = 0;
  bool _isLoading = false;

  // Step 1: Mode
  AppMode _selectedMode = AppMode.retail;

  // Step 2: Business Info
  final _businessNameController = TextEditingController();
  final _businessPhoneController = TextEditingController();
  final _businessAddressController = TextEditingController();
  final _receiptFooterController =
      TextEditingController(text: 'شكراً لزيارتكم');

  // Step 3: Owner info & PIN
  final _ownerNameController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  // Step 4: Recovery Code
  late final String _recoveryCode = PinHasher().generateRecoveryCode();
  bool _recoveryCodeConfirmed = false;

  @override
  void dispose() {
    _pageController.dispose();
    _businessNameController.dispose();
    _businessPhoneController.dispose();
    _businessAddressController.dispose();
    _receiptFooterController.dispose();
    _ownerNameController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < 5) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _submitSetup() async {
    setState(() => _isLoading = true);
    try {
      final setupService = ref.read(setupServiceProvider);
      await setupService.completeSetup(
        businessName: _businessNameController.text,
        businessPhone: _businessPhoneController.text,
        businessAddress: _businessAddressController.text,
        receiptFooter: _receiptFooterController.text,
        mode: _selectedMode,
        ownerName: _ownerNameController.text,
        ownerPin: _pinController.text,
        recoveryCode: _recoveryCode,
      );
      ref.invalidate(allUsersProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إعداد النظام بنجاح! مرحباً بك في يومية'),
            backgroundColor: Color(0xFF0F766E),
          ),
        );
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إعداد التطبيق لأول مرة'),
        centerTitle: true,
        leading: _currentPage > 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _isLoading ? null : _prevPage,
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_currentPage + 1) / 6,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              color: theme.colorScheme.primary,
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) => setState(() => _currentPage = page),
                children: [
                  _buildWelcomeStep(theme),
                  _buildModeStep(theme),
                  _buildBusinessStep(theme),
                  _buildOwnerStep(theme),
                  _buildRecoveryCodeStep(theme),
                  _buildConfirmationStep(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeStep(ThemeData theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  const BrandMark(size: 96),
                  const SizedBox(height: 24),
                  Text(
                    'أهلاً بك في يومية',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'تطبيق نقاط البيع وإدارة المحلات والمخازن بدون إنترنت.\nسنقوم بتهيئة نشاطك التجاري في خطوات بسيطة.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.grey.shade700,
                      height: 1.6,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 16),
                  AppButton(
                    text: 'بدء الإعداد',
                    onPressed: _nextPage,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModeStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'اختر نوع النشاط التجاري',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'يمكنك تفعيل أو إيقاف أي خاصية لاحقاً من شاشة الإعدادات.',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          _buildModeCard(
            mode: AppMode.retail,
            title: 'سوبر ماركت / محل تجزئة',
            icon: Icons.storefront_rounded,
            bullets: [
              'بيع سريع بالباركود وكاميرا الموبايل',
              'إدارة الورديات ودرج النقدية والمصروفات',
              'لوحة متابعة المبيعات اليومية والجرد الدوري',
            ],
            theme: theme,
          ),
          const SizedBox(height: 16),
          _buildModeCard(
            mode: AppMode.wholesale,
            title: 'تاجر جملة / موزع / مخزن',
            icon: Icons.inventory_2_rounded,
            bullets: [
              'فواتير بيع بأسعار تجزئة وجملة',
              'حسابات العملاء ومديونيات الآجل والسداد',
              'إدارة الكراتين والطرود ومستندات استلام البضاعة',
            ],
            theme: theme,
          ),
          const SizedBox(height: 32),
          AppButton(
            text: 'التالي: بيانات المحل',
            onPressed: _nextPage,
          ),
        ],
      ),
    );
  }

  Widget _buildModeCard({
    required AppMode mode,
    required String title,
    required IconData icon,
    required List<String> bullets,
    required ThemeData theme,
  }) {
    final isSelected = _selectedMode == mode;
    return InkWell(
      onTap: () => setState(() => _selectedMode = mode),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer.withAlpha(50)
              : theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? theme.colorScheme.primary : Colors.grey.shade300,
            width: isSelected ? 2.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 32,
                  color: isSelected ? theme.colorScheme.primary : Colors.grey.shade700,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? theme.colorScheme.primary : Colors.black87,
                    ),
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : Colors.grey.shade400,
                ),
              ],
            ),
            const Divider(height: 24),
            ...bullets.map(
              (b) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 18, color: Color(0xFF0F766E)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        b,
                        style: TextStyle(color: Colors.grey.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBusinessStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKeyBusiness,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'بيانات المحل أو النشاط',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'ستظهر هذه البيانات في رأس وتذييل إيصالات الفواتير.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _businessNameController,
              decoration: const InputDecoration(
                labelText: 'اسم المحل / النشاط *',
                hintText: 'مثال: سوبرماركت الأمل',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.store),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'اسم المحل مطلوب' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _businessPhoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف (اختياري)',
                hintText: 'مثال: 01012345678',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _businessAddressController,
              decoration: const InputDecoration(
                labelText: 'العنوان (اختياري)',
                hintText: 'مثال: شارع التحرير، الدقي',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_on),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _receiptFooterController,
              decoration: const InputDecoration(
                labelText: 'رسالة أسفل الفاتورة (اختياري)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.notes),
              ),
            ),
            const SizedBox(height: 32),
            AppButton(
              text: 'التالي: بيانات المالك',
              onPressed: () {
                if (_formKeyBusiness.currentState!.validate()) {
                  _nextPage();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnerStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKeyOwner,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'بيانات المالك والرقم السري',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'المالك يملك كامل الصلاحيات لإدارة الورديات والمستخدمين والتقارير.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _ownerNameController,
              decoration: const InputDecoration(
                labelText: 'اسم المالك *',
                hintText: 'مثال: أحمد محمد',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'اسم المالك مطلوب' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'الرقم السري للمالك (4 إلى 6 أرقام) *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              validator: (v) {
                if (v == null || v.length < 4 || v.length > 6) {
                  return 'الرقم السري يجب أن يكون بين 4 و 6 أرقام';
                }
                if (PinHasher.isTrivialPin(v)) {
                  return 'رقم سري ضعيف (تجنب 1234 أو الأرقام المتطابقة)';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmPinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'تأكيد الرقم السري *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) {
                if (v != _pinController.text) {
                  return 'الرقم السري غير متطابق';
                }
                return null;
              },
            ),
            const SizedBox(height: 32),
            AppButton(
              text: 'التالي: كود الاسترداد',
              onPressed: () {
                if (_formKeyOwner.currentState!.validate()) {
                  _nextPage();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecoveryCodeStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'كود استرداد الحساب',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'هذا الكود هو الطريقة الوحيدة لاستعادة حساب المالك إذا نسيت الرقم السري.',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              children: [
                SelectableText(
                  _recoveryCode,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _recoveryCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ كود الاسترداد')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('نسخ الكود'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade400),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.amber.shade900, size: 28),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'تنبيه هام جداً:\nاكتب هذا الكود في ورقة خارجية واحتفظ بها في درج آمن. التطبيق يعمل بدون إنترنت ولا يمكن إرسال الكود في رسالة SMS.',
                    style: TextStyle(
                      color: Color(0xFF78350F),
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          CheckboxListTile(
            value: _recoveryCodeConfirmed,
            onChanged: (val) {
              setState(() => _recoveryCodeConfirmed = val ?? false);
            },
            title: const Text(
              'كتبت الكود واحتفظت به في مكان آمن',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 20),
          AppButton(
            text: 'التالي: المراجعة والإنهاء',
            onPressed: _recoveryCodeConfirmed ? _nextPage : null,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildConfirmationStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 70,
            color: Color(0xFF0F766E),
          ),
          const SizedBox(height: 16),
          Text(
            'جاهز للبدء!',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildSummaryRow(
                    'اسم المحل',
                    _businessNameController.text,
                  ),
                  const Divider(),
                  _buildSummaryRow(
                    'نوع النشاط',
                    _selectedMode == AppMode.retail
                        ? 'سوبر ماركت / محل تجزئة'
                        : 'تاجر جملة / موزع',
                  ),
                  const Divider(),
                  _buildSummaryRow(
                    'المالك',
                    _ownerNameController.text,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          AppButton(
            text: 'تأكيد وبدء استخدام يومية',
            isLoading: _isLoading,
            onPressed: _submitSetup,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_presenter.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/widgets/brand_mark.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  User? _selectedUser;
  String _pin = '';
  bool _isLoading = false;
  String? _errorMessage;
  int _lockoutSeconds = 0;
  Timer? _countdownTimer;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _startLockoutCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() {
      _lockoutSeconds = seconds;
      _pin = '';
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_lockoutSeconds > 1) {
          _lockoutSeconds--;
        } else {
          _lockoutSeconds = 0;
          _errorMessage = null;
          timer.cancel();
        }
      });
    });
  }

  void _onDigitPressed(String digit) {
    if (_lockoutSeconds > 0 || _isLoading) return;
    if (_pin.length >= 6) return;

    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _errorMessage = null;
      _pin += digit;
    });
  }

  void _onBackspacePressed() {
    if (_lockoutSeconds > 0 || _isLoading || _pin.isEmpty) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _errorMessage = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClearPressed() {
    if (_lockoutSeconds > 0 || _isLoading || _pin.isEmpty) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _errorMessage = null;
      _pin = '';
    });
  }

  Future<void> _submitPin() async {
    if (_selectedUser == null || _pin.length < 4 || _lockoutSeconds > 0 || _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.login(
        userId: _selectedUser!.id,
        pin: _pin,
      );

      if (mounted) {
        context.go('/');
      }
    } catch (e) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());

      if (e is LockoutException) {
        _startLockoutCountdown(e.remainingSeconds);
      } else {
        setState(() {
          _pin = '';
          _errorMessage = ErrorPresenter.toUserMessage(context, e);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showRecoveryDialog() {
    final isOwner = _selectedUser != null && _selectedUser!.role == UserRole.owner.value;

    if (!isOwner) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('نسيت الرقم السري؟'),
          content: const Text(
            'يرجى التواصل مع مالك النشاط التجاري لإعادة تعيين الرقم السري الخاص بك من شاشة إدارة المستخدمين.',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
      return;
    }

    final codeController = TextEditingController();
    final newPinController = TextEditingController();
    final confirmPinController = TextEditingController();
    var isResetting = false;
    String? dialogError;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('استعادة حساب المالك'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'أدخل كود الاسترداد الذي حفظته عند إعداد التطبيق، ثم اختر رقماً سرياً جديداً.',
                      style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'كود الاسترداد (مثال: KSHR-1234-5678)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.key),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'الرقم السري الجديد (4-6 أرقام)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock_reset),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد الرقم السري الجديد',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        dialogError!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isResetting ? null : () => Navigator.pop(dialogContext),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: isResetting
                      ? null
                      : () async {
                          final code = codeController.text.trim();
                          final newPin = newPinController.text.trim();
                          final confirmPin = confirmPinController.text.trim();

                          if (code.isEmpty) {
                            setModalState(() => dialogError = 'أدخل كود الاسترداد');
                            return;
                          }
                          if (newPin.length < 4 || newPin.length > 6) {
                            setModalState(() => dialogError = 'الرقم السري يجب أن يكون 4-6 أرقام');
                            return;
                          }
                          if (newPin != confirmPin) {
                            setModalState(() => dialogError = 'الرقمان السريان غير متطابقين');
                            return;
                          }

                          setModalState(() {
                            isResetting = true;
                            dialogError = null;
                          });

                          try {
                            final authService = ref.read(authServiceProvider);
                            await authService.resetOwnerPinWithRecoveryCode(
                              recoveryCode: code,
                              newPin: newPin,
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text('تمت استعادة الرقم السري بنجاح. يمكنك تسجيل الدخول الآن.'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                              setState(() {
                                _lockoutSeconds = 0;
                                _errorMessage = null;
                                _pin = '';
                              });
                            }
                          } catch (e) {
                            setModalState(() {
                              isResetting = false;
                              dialogError = ErrorPresenter.toUserMessage(context, e);
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isResetting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('تأكيد الاستعادة'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(allUsersProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final businessName = settingsRepo.getString(SettingsKeys.businessName, defaultValue: 'يومية');

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: usersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(child: Text('خطأ في تحميل المستخدمين: $err')),
          data: (users) {
            final activeUsers = users.where((u) => u.isActive).toList();
            if (activeUsers.isEmpty) {
              return const Center(child: Text('لا يوجد مستخدمين نشطين في النظام'));
            }

            // Auto-select first user if none selected or selected is deactivated
            if (_selectedUser == null || !activeUsers.any((u) => u.id == _selectedUser!.id)) {
              _selectedUser = activeUsers.first;
              final remaining = ref.read(authServiceProvider).getLockoutRemainingSeconds(_selectedUser!);
              if (remaining > 0) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _startLockoutCountdown(remaining);
                });
              }
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                        maxWidth: 480,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          children: [
                            const SizedBox(height: 24),
                            // Header / Business Name
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const BrandMark(size: 34),
                                const SizedBox(width: 8),
                                Text(
                                  businessName,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                    fontFamily: AppTheme.fontFamily,
                                  ),
                                ),
                              ],
                            ),
                    const SizedBox(height: 16),

                    // User Selector
                    if (activeUsers.length > 1) ...[
                      SizedBox(
                        height: 72,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: activeUsers.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final user = activeUsers[index];
                            final isSelected = user.id == _selectedUser?.id;
                            final role = UserRole.fromValue(user.role);

                            return ChoiceChip(
                              selected: isSelected,
                              onSelected: (val) {
                                if (val) {
                                  setState(() {
                                    _selectedUser = user;
                                    _pin = '';
                                    _errorMessage = null;
                                  });
                                  final remaining = ref.read(authServiceProvider).getLockoutRemainingSeconds(user);
                                  if (remaining > 0) {
                                    _startLockoutCountdown(remaining);
                                  } else {
                                    _lockoutSeconds = 0;
                                  }
                                }
                              },
                              avatar: CircleAvatar(
                                backgroundColor: isSelected ? Colors.white : AppColors.primary.withValues(alpha: 0.1),
                                child: Text(
                                  user.name.isNotEmpty ? user.name[0] : '?',
                                  style: TextStyle(
                                    color: isSelected ? AppColors.primary : AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              label: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isSelected ? Colors.white : AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    role.displayNameAr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isSelected ? Colors.white70 : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              selectedColor: AppColors.primary,
                              backgroundColor: Colors.grey.shade100,
                            );
                          },
                        ),
                      ),
                    ] else ...[
                      // Single User Display
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                        child: Text(
                          _selectedUser!.name.isNotEmpty ? _selectedUser!.name[0] : '?',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _selectedUser!.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        UserRole.fromValue(_selectedUser!.role).displayNameAr,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Lockout Banner or PIN Dots
                    if (_lockoutSeconds > 0) ...[
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.danger),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.timer, color: AppColors.danger, size: 20),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'الحساب مقفول مؤقتاً: انتظر $_lockoutSeconds ثانية',
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // PIN Dots Indicator (4 to 6 dots)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (index) {
                          final isFilled = index < _pin.length;
                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isFilled ? AppColors.primary : Colors.grey.shade300,
                              border: Border.all(
                                color: isFilled ? AppColors.primary : Colors.grey.shade400,
                                width: 1.5,
                              ),
                            ),
                          );
                        }),
                      ),
                    ],

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 14),
                      ),
                    ],

                    const Spacer(),

                    // Keypad
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildKeypadRow(['1', '2', '3']),
                          const SizedBox(height: 16),
                          _buildKeypadRow(['4', '5', '6']),
                          const SizedBox(height: 16),
                          _buildKeypadRow(['7', '8', '9']),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildActionKey(
                                label: 'مسح',
                                onPressed: _onClearPressed,
                              ),
                              _buildDigitKey('0'),
                              _buildActionKey(
                                icon: Icons.backspace_outlined,
                                onPressed: _onBackspacePressed,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    // Submit Button & Forgot PIN Link
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ElevatedButton(
                            onPressed: (_pin.length >= 4 && _lockoutSeconds == 0 && !_isLoading)
                                ? _submitPin
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey.shade300,
                              minimumSize: const Size.fromHeight(50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                  )
                                : const Text(
                                    'تسجيل الدخول',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: AppTheme.fontFamily,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _showRecoveryDialog,
                            child: const Text(
                              'نسيت الرقم السري؟',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 14,
                                fontFamily: AppTheme.fontFamily,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  },
),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map(_buildDigitKey).toList(),
    );
  }

  Widget _buildDigitKey(String digit) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Material(
        color: Colors.grey.shade100,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _onDigitPressed(digit),
          child: Center(
            child: Text(
              digit,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionKey({
    IconData? icon,
    String? label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: label != null && label.isNotEmpty
                ? Text(
                    label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  )
                : Icon(
                    icon,
                    color: AppColors.textSecondary,
                    size: 26,
                  ),
          ),
        ),
      ),
    );
  }
}

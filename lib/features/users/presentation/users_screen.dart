import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permission.dart';
import '../../../core/auth/role.dart';
import '../../../core/db/app_database.dart';
import '../../../core/errors/error_presenter.dart';

class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authService = ref.watch(authServiceProvider);
    final permissionService = ref.watch(permissionServiceProvider);
    final currentRole = authService.currentRole;

    final hasAccess = currentRole != null &&
        permissionService.hasPermission(
          role: currentRole,
          permission: Permission.manageUsersSettingsFlags,
        );

    if (!hasAccess) {
      return Scaffold(
        appBar: AppBar(title: const Text('إدارة المستخدمين')),
        body: const Center(
          child: Text(
            'ليس لديك صلاحية للوصول إلى إدارة المستخدمين (للمالك فقط).',
            style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final usersAsync = ref.watch(allUsersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المستخدمين'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            tooltip: 'إضافة مستخدم',
            onPressed: () => _showAddUserDialog(context, ref),
          ),
        ],
      ),
      body: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('خطأ: $err')),
        data: (users) {
          if (users.isEmpty) {
            return const Center(child: Text('لا يوجد مستخدمين مسجلين'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final user = users[index];
              final role = UserRole.fromValue(user.role);

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: user.isActive ? Colors.grey.shade300 : Colors.red.shade200,
                  ),
                ),
                color: user.isActive ? Colors.white : Colors.grey.shade50,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: _roleColor(role).withValues(alpha: 0.15),
                    child: Text(
                      user.name.isNotEmpty ? user.name[0] : '?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _roleColor(role),
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: user.isActive ? AppColors.textPrimary : AppColors.textSecondary,
                            decoration: user.isActive ? null : TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildRoleBadge(role),
                    ],
                  ),
                  subtitle: Text(
                    user.isActive ? 'حساب نشط' : 'حساب معطل',
                    style: TextStyle(
                      fontSize: 12,
                      color: user.isActive ? AppColors.success : AppColors.danger,
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      switch (action) {
                        case 'edit':
                          _showEditUserDialog(context, ref, user);
                          break;
                        case 'pin':
                          _showChangePinDialog(context, ref, user);
                          break;
                        case 'toggle_active':
                          _toggleUserActive(context, ref, user);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 18, color: AppColors.textPrimary),
                            SizedBox(width: 8),
                            Expanded(child: Text('تعديل البيانات')),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'pin',
                        child: Row(
                          children: [
                            Icon(Icons.lock_reset, size: 18, color: AppColors.textPrimary),
                            SizedBox(width: 8),
                            Expanded(child: Text('تغيير الرقم السري')),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'toggle_active',
                        child: Row(
                          children: [
                            Icon(
                              user.isActive ? Icons.block : Icons.check_circle_outline,
                              size: 18,
                              color: user.isActive ? AppColors.danger : AppColors.success,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(user.isActive ? 'تعطيل الحساب' : 'تفعيل الحساب')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_add_user',
        onPressed: () => _showAddUserDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('مستخدم جديد'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.owner:
        return AppColors.primary;
      case UserRole.manager:
        return Colors.indigo;
      case UserRole.cashier:
        return Colors.teal;
    }
  }

  Widget _buildRoleBadge(UserRole role) {
    final color = _roleColor(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        role.displayNameAr,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  void _showAddUserDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final pinController = TextEditingController();
    final confirmPinController = TextEditingController();
    var selectedRole = UserRole.cashier;
    var isLoading = false;
    String? errorText;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('إضافة مستخدم جديد'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'الاسم',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<UserRole>(
                      initialValue: selectedRole,
                      decoration: const InputDecoration(
                        labelText: 'الرتبة / الدور',
                        prefixIcon: Icon(Icons.badge),
                        border: OutlineInputBorder(),
                      ),
                      items: UserRole.values.map((role) {
                        return DropdownMenuItem(
                          value: role,
                          child: Text(role.displayNameAr),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedRole = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'الرقم السري (4-6 أرقام)',
                        prefixIcon: Icon(Icons.lock),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد الرقم السري',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final pin = pinController.text.trim();
                          final confirmPin = confirmPinController.text.trim();

                          if (name.isEmpty) {
                            setModalState(() => errorText = 'اسم المستخدم مطلوب');
                            return;
                          }
                          if (pin.length < 4 || pin.length > 6) {
                            setModalState(() => errorText = 'الرقم السري يجب أن يكون 4-6 أرقام');
                            return;
                          }
                          if (pin != confirmPin) {
                            setModalState(() => errorText = 'الرقمان السريان غير متطابقين');
                            return;
                          }

                          setModalState(() {
                            isLoading = true;
                            errorText = null;
                          });

                          try {
                            final userRepo = ref.read(userRepositoryProvider);
                            await userRepo.createUser(
                              name: name,
                              role: selectedRole,
                              pin: pin,
                            );
                            ref.invalidate(allUsersProvider);
                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx);
                            }
                          } catch (e) {
                            setModalState(() {
                              isLoading = false;
                              errorText = ErrorPresenter.toUserMessage(context, e);
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('إضافة'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditUserDialog(BuildContext context, WidgetRef ref, User user) {
    final nameController = TextEditingController(text: user.name);
    var selectedRole = UserRole.fromValue(user.role);
    var isLoading = false;
    String? errorText;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('تعديل بيانات المستخدم'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'الاسم',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<UserRole>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(
                      labelText: 'الرتبة / الدور',
                      prefixIcon: Icon(Icons.badge),
                      border: OutlineInputBorder(),
                    ),
                    items: UserRole.values.map((role) {
                      return DropdownMenuItem(
                        value: role,
                        child: Text(role.displayNameAr),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => selectedRole = val);
                      }
                    },
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
                      style: const TextStyle(color: AppColors.danger, fontSize: 13),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          if (name.isEmpty) {
                            setModalState(() => errorText = 'اسم المستخدم مطلوب');
                            return;
                          }

                          setModalState(() {
                            isLoading = true;
                            errorText = null;
                          });

                          try {
                            final userRepo = ref.read(userRepositoryProvider);
                            await userRepo.updateUser(
                              id: user.id,
                              name: name,
                              role: selectedRole,
                            );
                            ref.invalidate(allUsersProvider);
                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx);
                            }
                          } catch (e) {
                            setModalState(() {
                              isLoading = false;
                              errorText = ErrorPresenter.toUserMessage(context, e);
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('حفظ التعديلات'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showChangePinDialog(BuildContext context, WidgetRef ref, User user) {
    final pinController = TextEditingController();
    final confirmPinController = TextEditingController();
    var isLoading = false;
    String? errorText;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text('تغيير الرقم السري: ${user.name}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'الرقم السري الجديد (4-6 أرقام)',
                      prefixIcon: Icon(Icons.lock),
                      border: OutlineInputBorder(),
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
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
                      style: const TextStyle(color: AppColors.danger, fontSize: 13),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          final pin = pinController.text.trim();
                          final confirmPin = confirmPinController.text.trim();

                          if (pin.length < 4 || pin.length > 6) {
                            setModalState(() => errorText = 'الرقم السري يجب أن يكون 4-6 أرقام');
                            return;
                          }
                          if (pin != confirmPin) {
                            setModalState(() => errorText = 'الرقمان السريان غير متطابقين');
                            return;
                          }

                          setModalState(() {
                            isLoading = true;
                            errorText = null;
                          });

                          try {
                            final userRepo = ref.read(userRepositoryProvider);
                            await userRepo.changePin(id: user.id, newPin: pin);
                            ref.invalidate(allUsersProvider);
                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('تم تغيير الرقم السري بنجاح.'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          } catch (e) {
                            setModalState(() {
                              isLoading = false;
                              errorText = ErrorPresenter.toUserMessage(context, e);
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('تغيير'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _toggleUserActive(BuildContext context, WidgetRef ref, User user) async {
    final userRepo = ref.read(userRepositoryProvider);
    try {
      if (user.isActive) {
        await userRepo.deactivateUser(user.id);
        ref.invalidate(allUsersProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم تعطيل حساب ${user.name} بنجاح.'),
              backgroundColor: AppColors.warning,
            ),
          );
        }
      } else {
        await userRepo.activateUser(user.id);
        ref.invalidate(allUsersProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم إعادة تفعيل حساب ${user.name} بنجاح.'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ErrorPresenter.showErrorSnackBar(context, e);
      }
    }
  }
}

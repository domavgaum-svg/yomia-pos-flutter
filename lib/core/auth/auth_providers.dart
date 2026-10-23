import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../audit/audit_providers.dart';
import '../db/app_database.dart';
import '../settings/settings_providers.dart';
import '../utils/providers.dart';
import 'auth_service.dart';
import 'permission_service.dart';
import 'pin_hasher.dart';
import 'user_repository.dart';

final pinHasherProvider = Provider<PinHasher>((ref) {
  return PinHasher();
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return const PermissionService();
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final auditService = ref.watch(auditServiceProvider);
  final clock = ref.watch(clockProvider);
  final pinHasher = ref.watch(pinHasherProvider);
  return UserRepository(
    db: db,
    auditService: auditService,
    clock: clock,
    pinHasher: pinHasher,
  );
});

final allUsersProvider = FutureProvider<List<User>>((ref) {
  final repo = ref.watch(userRepositoryProvider);
  return repo.getAllUsers();
});

class CurrentUserNotifier extends Notifier<User?> {
  @override
  User? build() => null;

  void setUser(User? user) {
    state = user;
  }
}

final currentUserProvider =
    NotifierProvider<CurrentUserNotifier, User?>(CurrentUserNotifier.new);

final authServiceProvider = Provider<AuthService>((ref) {
  final userRepo = ref.watch(userRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final permissionService = ref.watch(permissionServiceProvider);
  final clock = ref.watch(clockProvider);
  final pinHasher = ref.watch(pinHasherProvider);

  return AuthService(
    userRepository: userRepo,
    settingsRepo: settingsRepo,
    auditService: auditService,
    permissionService: permissionService,
    clock: clock,
    pinHasher: pinHasher,
    onUserChanged: (user) {
      ref.read(currentUserProvider.notifier).setUser(user);
    },
  );
});

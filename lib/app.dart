import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/shell/role_shell_screen.dart';

class SmanseraApp extends ConsumerWidget {
  const SmanseraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    Widget home;
    if (!auth.initialized) {
      home = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (!auth.isAuthenticated) {
      home = const LoginScreen();
    } else {
      home = const RoleShellScreen();
    }

    return MaterialApp(
      title: 'Smansera App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: home,
    );
  }
}

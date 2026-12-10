import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../screens/authentication/login_screen.dart';
import '../../screens/dashboard/main_shell.dart';
import '../../widgets/common/brand_header.dart';

/// Root authentication gate for AIMS-Diabetes.
///
/// Reacts to changes in [AuthProvider]:
/// - Shows a branded loading screen while session initialization runs.
/// - Routes to [LoginScreen] if the user is unauthenticated.
/// - Routes to [MainShell] when authenticated.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final colors = context.appColors;

    // ── 1. Checking Session State ───────────────────────────────────────────
    if (auth.isCheckingSession) {
      return Scaffold(
        backgroundColor: colors.bgApp,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandHeader(),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.bgPrimary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ── 2. Unauthenticated State ────────────────────────────────────────────
    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }

    // ── 3. Authenticated State ──────────────────────────────────────────────
    return const MainShell();
  }
}

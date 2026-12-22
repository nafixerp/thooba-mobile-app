import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/prefs.dart';
import 'core/theme.dart';
import 'screens/agent/agent_shell.dart';
import 'screens/auth/change_password_screen.dart';
import 'screens/customer/customer_shell.dart';
import 'screens/landing_screen.dart';
import 'state/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Prefs.init();

  // Restore the saved token before anything can make a request.
  ApiClient.instance.setToken(Prefs.instance.getString(Prefs.kToken));

  runApp(const ThoobaApp());
}

class ThoobaApp extends StatelessWidget {
  const ThoobaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => Session()..boot(),
      child: Consumer<Session>(
        builder: (context, session, _) => MaterialApp(
          title: session.config.appName.isEmpty
              ? 'Thooba Gold & Diamonds'
              : session.config.appName,
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: const _Root(),
        ),
      ),
    );
  }
}

/// Decides what the user sees: splash, landing, forced password change,
/// or the shell for their role.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();

    if (session.booting) return const SplashScreen();

    if (!session.isLoggedIn) return const LandingScreen();

    // Accounts still on the phone-number default cannot go further until
    // they pick a real password.
    if (session.mustChangePassword) {
      return const ChangePasswordScreen(forced: true);
    }

    return session.role == AuthRole.agent
        ? const AgentShell()
        : const CustomerShell();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(.25, -.3),
            radius: 1.15,
            colors: [AppColors.brandRed, AppColors.ink],
          ),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .84, end: 1),
            duration: const Duration(milliseconds: 850),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) => Opacity(
              opacity: ((scale - .84) / .16).clamp(0, 1),
              child: Transform.scale(scale: scale, child: child),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/images/thooba_mark.png',
                    height: 112,
                    width: 112,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'THOOBA',
                  style: TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 5,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'GOLD & DIAMONDS',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.1,
                  ),
                ),
                const SizedBox(height: 34),
                const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.gold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

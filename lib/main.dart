import 'package:flutter/material.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/constants.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/pages/login_page.dart';
import 'features/dashboard/pages/dashboard_page.dart';
import 'features/attendance/pages/attendance_page.dart';
import 'features/reports/pages/reports_page.dart';
import 'features/users/pages/users_page.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/gyro/gyro_page.dart';
import 'features/laboran/laboran_shell.dart';
import 'core/services/exam_sync_service.dart';
import 'core/services/jadwal_sync_service.dart';
import 'core/services/lab_desk_sync_service.dart';
import 'core/services/nilai_sync_service.dart';
import 'core/services/notification_sync_service.dart';
import 'core/services/praktikum_sync_service.dart';
import 'core/services/presensi_sync_service.dart';
import 'core/services/shift_sync_service.dart';
import 'core/services/supabase_service.dart';
import 'features/dosen/dosen_shell.dart';
import 'features/praktikan/praktikan_shell.dart';
import 'features/aslab/aslab_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.instance.initialize();
  LabDeskSyncService.instance.initialize();
  PraktikumSyncService.instance.initialize();
  ExamSyncService.instance.initialize();
  PresensiSyncService.instance.initialize();
  JadwalSyncService.instance.initialize();
  NotificationSyncService.instance.initialize();
  NilaiSyncService.instance.initialize();
  ShiftSyncService.instance.initialize();
  runApp(const ITLGApp());
}

class ITLGApp extends StatefulWidget {
  const ITLGApp({super.key});

  @override
  State<ITLGApp> createState() => _ITLGAppState();
}

class _ITLGAppState extends State<ITLGApp> {
  final AuthController _authController = AuthController.instance;
  bool _showSplash = true;
  bool _showOnboarding = true;

  @override
  void initState() {
    super.initState();
    _authController.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _authController.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      // Kunci skala ukuran teks agar tata letak konsisten
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.0,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _showSplash
          ? SplashScreen(
              // Navigasi dari splash screen ke halaman login
              onStart: () async {
                // "Ingat Saya" + sesi masih berlaku → langsung ke beranda.
                final restored = await _authController.tryRestoreSession();
                if (!restored) {
                  await _authController.logout(
                    endSession: !_authController.rememberMe,
                  );
                }
                if (!mounted) return;
                setState(() {
                  _showSplash = false;
                  _showOnboarding = false;
                });
              },
            )
          : _showOnboarding
          ? OnboardingScreen(
              onFinish: () {
                setState(() {
                  _showOnboarding = false;
                });
              },
            )
          : (_authController.isLoggedIn
              ? _roleHome(_authController.currentRole)
              : LoginPage(
                  onLoginSuccess: () {
                    setState(() {});
                  },
                )),
    );
  }
}

/// Halaman utama aplikasi sesuai peran pengguna.
Widget _roleHome(UserRole role) {
  switch (role) {
    case UserRole.praktikan:
      return const PraktikanShell();
    case UserRole.aslab:
      return const AslabShell();
    case UserRole.laboran:
      return const LaboranShell();
    case UserRole.dosen:
      return const DosenShell();
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;
  final AuthController _authController = AuthController.instance;

  @override
  Widget build(BuildContext context) {
    final activeRole = _authController.currentRole;

    final List<Widget> pages = [
      DashboardPage(onTabChange: (index) {
        setState(() {
          _currentIndex = index;
        });
      }),
      const AttendancePage(),
      const ReportsPage(),
      UsersPage(onLogout: () {
        setState(() {});
      }),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      // Pintu masuk ke asisten AI Gyro
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'tanya-gyro',
        backgroundColor: const Color(0xFF850909),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.smart_toy_rounded),
        label: const Text(
          'Tanya Gyro',
          style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700),
        ),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GyroPage()),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        indicatorColor: activeRole.color.withValues(alpha: 0.15),
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: activeRole.color),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: const Icon(Icons.how_to_reg_outlined),
            selectedIcon: Icon(Icons.how_to_reg, color: activeRole.color),
            label: 'Presensi',
          ),
          NavigationDestination(
            icon: const Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description, color: activeRole.color),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: const Icon(Icons.group_outlined),
            selectedIcon: Icon(Icons.group, color: activeRole.color),
            label: 'Pengguna',
          ),
        ],
      ),
    );
  }
}

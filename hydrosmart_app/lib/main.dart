import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';

import 'providers/hydrosmart_provider.dart';
import 'providers/role_provider.dart';
import 'services/fcm_service.dart';
import 'screens/dashboard_screen.dart';
import 'screens/ar_monitoring_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/role_gate_screen.dart';

void
main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(
      const Duration(
        seconds: 10,
      ),
    );
    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );
  } catch (
    e
  ) {
    debugPrint(
      'Inisialisasi Firebase gagal: $e',
    );
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<
          RoleProvider
        >(
          create:
              (
                _,
              ) => RoleProvider(),
        ),
        // Provider data ikut peran: Penampil = tidak boleh menulis ke Firebase.
        ChangeNotifierProxyProvider<
          RoleProvider,
          HydroSmartProvider
        >(
          create:
              (
                _,
              ) => HydroSmartProvider(),
          update:
              (
                _,
                role,
                provider,
              ) {
                provider!.setCanControl(
                  role.isAdmin,
                );
                return provider;
              },
        ),
      ],
      child: const HydroSmartApp(),
    ),
  );

  // FCM tidak boleh menahan tampilan awal (bisa lambat/gagal tanpa internet
  // atau tanpa Google Play Services), jadi dijalankan di latar belakang.
  FcmService()
      .init()
      .timeout(
        const Duration(
          seconds: 20,
        ),
      )
      .catchError((
        Object e,
      ) {
        debugPrint(
          'Inisialisasi FCM gagal: $e',
        );
      });
}

/// Lama logo HydroSmart ditampilkan sebelum masuk ke layar pilih peran.
/// Ubah angka ini jika ingin jeda lebih singkat/lama.
const Duration
kSplashDuration = Duration(
  seconds: 3,
);

/// Menentukan layar awal: logo (min. [kSplashDuration]) -> pilih peran
/// (Admin/Penampil) -> aplikasi utama.
class _RoleRouter
    extends
        StatefulWidget {
  const _RoleRouter();

  @override
  State<
    _RoleRouter
  >
  createState() => _RoleRouterState();
}

class _RoleRouterState
    extends
        State<
          _RoleRouter
        > {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(
      kSplashDuration,
      () {
        if (mounted)
          setState(
            () => _splashDone = true,
          );
      },
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final role = context
        .watch<
          RoleProvider
        >();
    if (!_splashDone ||
        !role.isLoaded)
      return const _SplashScreen();
    if (!role.isLoggedIn) return const RoleGateScreen();
    return const MainNavigationScreen();
  }
}

/// Tampilan logo, warna latar sama dengan splash bawaan Android
/// agar transisinya mulus.
class _SplashScreen
    extends
        StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor: const Color(
        0xFFF5F9FC,
      ),
      body: Center(
        child: Image.asset(
          'assets/icon/splash_logo.png',
          width: 220,
          errorBuilder:
              (
                _,
                _,
                _,
              ) => const Icon(
                Icons.eco,
                size: 96,
                color: Color(
                  0xFF059669,
                ),
              ),
        ),
      ),
    );
  }
}

class HydroSmartApp
    extends
        StatelessWidget {
  const HydroSmartApp({
    super.key,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return MaterialApp(
      title: 'HydroSmart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(
          0xFFF0FDF4,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(
            0xFF059669,
          ),
          primary: const Color(
            0xFF059669,
          ),
          secondary: const Color(
            0xFF0284C7,
          ),
        ),
      ),
      home: const _RoleRouter(),
    );
  }
}

class MainNavigationScreen
    extends
        StatefulWidget {
  const MainNavigationScreen({
    super.key,
  });

  @override
  State<
    MainNavigationScreen
  >
  createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState
    extends
        State<
          MainNavigationScreen
        > {
  int _currentIndex = 0;

  final List<
    Widget
  >
  _screens = [
    const DashboardScreen(),
    const ARMonitoringScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'HydroSmart',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(
          0xFF059669,
        ),
        elevation: 1,
        actions: [
          Builder(
            builder:
                (
                  context,
                ) {
                  final role = context
                      .watch<
                        RoleProvider
                      >();
                  final isAdmin = role.isAdmin;
                  final color = isAdmin
                      ? const Color(
                          0xFF0284C7,
                        )
                      : const Color(
                          0xFF059669,
                        );
                  return PopupMenuButton<
                    String
                  >(
                    tooltip: 'Peran & keluar',
                    onSelected:
                        (
                          value,
                        ) {
                          if (value ==
                              'logout') {
                            context
                                .read<
                                  RoleProvider
                                >()
                                .logout();
                          }
                        },
                    itemBuilder:
                        (
                          _,
                        ) => const [
                          PopupMenuItem<
                            String
                          >(
                            value: 'logout',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.logout,
                                  size: 18,
                                ),
                                SizedBox(
                                  width: 8,
                                ),
                                Text(
                                  'Keluar / ganti peran',
                                ),
                              ],
                            ),
                          ),
                        ],
                    child: Padding(
                      padding: const EdgeInsets.only(
                        right: 12.0,
                      ),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(
                              20,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isAdmin
                                    ? Icons.admin_panel_settings
                                    : Icons.visibility,
                                size: 14,
                                color: color,
                              ),
                              const SizedBox(
                                width: 4,
                              ),
                              Text(
                                role.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
          ),
        ],
      ),
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap:
            (
              index,
            ) => setState(
              () => _currentIndex = index,
            ),
        selectedItemColor: const Color(
          0xFF059669,
        ),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(
              Icons.dashboard,
            ),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons.view_in_ar,
            ),
            label: 'AR Monitor',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons.settings,
            ),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}

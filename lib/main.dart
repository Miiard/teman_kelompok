import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/auth/login_screen.dart';
import 'screens/shell/main_shell.dart';
import 'screens/splash/splash_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const TemanKelompokApp());
}

class TemanKelompokApp extends StatefulWidget {
  const TemanKelompokApp({super.key});

  @override
  State<TemanKelompokApp> createState() => _TemanKelompokAppState();
}

class _TemanKelompokAppState extends State<TemanKelompokApp> {
  final AppState _state = AppState();
  // Dibuat sekali saja: membangun ThemeData + GoogleFonts tiap sinkronisasi membuat UI patah-patah.
  final ThemeData _light = buildTheme(Brightness.light);
  final ThemeData _darkTheme = buildTheme(Brightness.dark);

  @override
  void initState() {
    super.initState();
    // muat tema, alamat server, dan sesi login tersimpan
    unawaited(_state.init());
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: ListenableBuilder(
        listenable: _state,
        builder: (context, _) {
          final dark = _state.isDark;
          return MaterialApp(
            title: 'Teman Kelompok',
            debugShowCheckedModeBanner: false,
            theme: _light,
            darkTheme: _darkTheme,
            themeMode: _state.themeMode,
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
                systemNavigationBarColor:
                    dark ? AppColors.darkBg : AppColors.lightBg,
                systemNavigationBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
              ),
              child: child!,
            ),
            home: const _Gate(),
          );
        },
      ),
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  bool _minTime = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _minTime = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.user;
    final splash = !app.ready || !_minTime;

    final Widget page = splash
        ? const SplashScreen(key: ValueKey('splash'))
        : (user == null
            ? const LoginScreen(key: ValueKey('login'))
            : MainShell(key: ValueKey(user.email)));

    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            child: page,
          ),
        ),
        if (!splash && user != null && app.offline)
          const Positioned(top: 0, left: 0, right: 0, child: _OfflineBanner()),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Material(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(14),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tidak terhubung ke server. Mencoba lagi...',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../widgets/floating_nav.dart';
import '../dosen/dosen_history_screen.dart';
import '../dosen/dosen_home.dart';
import '../dosen/create_group_screen.dart';
import '../dosen/gacha_form_screen.dart';
import '../mahasiswa/join_group_screen.dart';
import '../mahasiswa/mhs_courses_screen.dart';
import '../mahasiswa/mhs_history_screen.dart';
import '../mahasiswa/mhs_home_screen.dart';
import '../shared/settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final List<GlobalKey<NavigatorState>> _keys =
      List.generate(5, (_) => GlobalKey<NavigatorState>());

  static const _dosenNav = [
    NavItem(Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    NavItem(Icons.search_rounded, Icons.search_rounded, 'Cari'),
    NavItem(Icons.add_circle_outline_rounded, Icons.add_circle_rounded, 'Buat'),
    NavItem(Icons.history_toggle_off_rounded, Icons.history_rounded, 'Riwayat'),
    NavItem(Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
  ];
  static const _mhsNav = [
    NavItem(Icons.home_outlined, Icons.home_rounded, 'Beranda'),
    NavItem(Icons.menu_book_outlined, Icons.menu_book_rounded, 'Matkul'),
    NavItem(Icons.groups_2_outlined, Icons.groups_2_rounded, 'Join'),
    NavItem(Icons.history_toggle_off_rounded, Icons.history_rounded, 'Riwayat'),
    NavItem(Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
  ];

  void _select(int i) {
    if (i == _index) {
      // ketuk tab aktif lagi = kembali ke halaman awal tab
      _keys[i].currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _index = i);
  }

  void _onBack() {
    final nav = _keys[_index].currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_index != 0) {
      setState(() => _index = 0);
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDosen = AppScope.of(context).role == Role.dosen;
    final roots = isDosen
        ? const <Widget>[
            DosenHome(),
            DosenGachaFormScreen(),
            DosenCreateGroupScreen(),
            DosenHistoryScreen(),
            SettingsScreen(),
          ]
        : const <Widget>[
            MhsHomeScreen(),
            MhsCoursesScreen(),
            JoinGroupScreen(),
            MhsHistoryScreen(),
            SettingsScreen(),
          ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: Stack(
          children: [
            for (var i = 0; i < roots.length; i++)
              _TabHost(
                active: i == _index,
                child: Navigator(
                  key: _keys[i],
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => roots[i],
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: FloatingNav(
            items: isDosen ? _dosenNav : _mhsNav,
            index: _index,
            onTap: _select,
          ),
        ),
      ),
    );
  }
}

class _TabHost extends StatelessWidget {
  const _TabHost({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // TickerMode harus berada DI DALAM animasi fade/slide. Kalau di luar, tab yang baru
    // ditinggalkan ikut "dibekukan" saat opacity-nya sedang turun, sehingga layar lama
    // tetap terlihat menutupi tab baru (bottom nav pindah, tapi isi layar tidak berubah).
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeFocus(
        excluding: !active,
        child: AnimatedOpacity(
          opacity: active ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          child: AnimatedSlide(
            offset: active ? Offset.zero : const Offset(0, 0.015),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            child: TickerMode(enabled: active, child: child),
          ),
        ),
      ),
    );
  }
}

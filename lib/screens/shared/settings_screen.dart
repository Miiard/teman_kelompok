import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar.dart';
import '../../widgets/photo_actions.dart';
import '../../widgets/ui.dart';
import '../auth/recovery_code_dialog.dart';

/// Pengaturan untuk dosen & mahasiswa: profil, kode dosen / tambah matkul,
/// dan keluar. (Tema terang/gelap berjalan otomatis mengikuti waktu.)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _add(AppState app) async {
    FocusScope.of(context).unfocus();
    if (_code.text.trim().isEmpty) {
      setState(() => _error = 'Masukkan kode mata kuliah.');
      return;
    }
    final err = await app.addCourseByCode(_code.text);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = err);
      return;
    }
    setState(() => _error = null);
    _code.clear();
    HapticFeedback.mediumImpact();
    showToast(context, 'Ditambahkan: ${app.lastAdded.join(', ')}');
  }

  Future<void> _logout(AppState app) async {
    final ok = await confirmDialog(
      context,
      title: 'Keluar dari akun?',
      message: 'Kamu bisa masuk lagi kapan saja dengan email dan password.',
      confirmLabel: 'Keluar',
      danger: true,
    );
    if (ok) app.logout();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.user;
    // saat logout, layar lama masih tampil sebentar selama transisi
    if (user == null) return const SizedBox.shrink();
    final isDosen = user.role == Role.dosen;
    var i = 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          children: [
            Reveal(
              index: i++,
              child: const Text('Pengaturan',
                  style: TextStyle(
                      fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: i++,
              child: AppCard(
                child: Row(
                  children: [
                    Pressable(
                      onTap: () => editProfilePhoto(context),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF12A594), Color(0xFF22C1C3)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: UserAvatar(
                                name: user.name, path: user.avatar, size: 72),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: context.card, width: 2.5),
                              ),
                              child: const Icon(Icons.photo_camera_rounded,
                                  size: 15, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2)),
                          const SizedBox(height: 3),
                          Text(
                            isDosen ? 'Dosen' : 'NIM ${user.nim}',
                            style: TextStyle(fontSize: 15.5, color: context.muted),
                          ),
                          Text(user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, color: context.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: isDosen
                  ? _DosenCodeCard(courses: app.dosenCourses)
                  : _addCard(app),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Mata Kuliah Saya',
                        style:
                            TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    if ((isDosen ? app.dosenCourses : app.myCourses).isEmpty)
                      Text('Belum ada mata kuliah.',
                          style: TextStyle(fontSize: 15.5, color: context.muted)),
                    for (final c in (isDosen ? app.dosenCourses : app.myCourses))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          isDosen ? c.name : '${c.name} · ${c.lecturer}',
                          style: TextStyle(
                              fontSize: 15.5, height: 1.35, color: context.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(index: i++, child: const _RemindersCard()),
            if (isDosen) ...[
              const SizedBox(height: 14),
              Reveal(
                index: i++,
                child: _RecoveryCard(hasCode: user.hasRecovery),
              ),
            ],
            const SizedBox(height: 14),
            Reveal(
              index: i++,
              child: AppCard(
                onTap: () => showAppSheet<void>(context, const _ChangePasswordSheet()),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                          color: context.softIndigo, shape: BoxShape.circle),
                      child: Icon(Icons.lock_reset_rounded,
                          color: context.accent, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Ganti Password',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                              isDosen
                                  ? 'Sesi di perangkat lain akan keluar.'
                                  : 'Ubah kata sandi akunmu.',
                              style: TextStyle(
                                  fontSize: 14.5, color: context.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(index: i++, child: const _SkyModeCard()),
            const SizedBox(height: 22),
            Reveal(
              index: i++,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Pressable(
                  onTap: () => _logout(app),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.logout_rounded,
                            color: AppColors.danger, size: 22),
                        const SizedBox(width: 8),
                        const Text('Keluar',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.danger)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addCard(AppState app) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tambah Mata Kuliah',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Masukkan kode mata kuliah dari dosenmu.',
              style: TextStyle(fontSize: 15.5, color: context.muted)),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Kode mata kuliah',
            hint: 'Contoh: MK-7QX2',
            controller: _code,
            errorText: _error,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _add(app),
          ),
          const SizedBox(height: 14),
          PrimaryButton(label: 'Tambahkan', onPressed: () => _add(app)),
        ],
      ),
    );
  }
}

class _DosenCodeCard extends StatelessWidget {
  const _DosenCodeCard({required this.courses});
  final List<Course> courses;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Kode Mata Kuliah',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Setiap mata kuliah punya kode sendiri. Bagikan ke mahasiswa kelasnya.',
              style: TextStyle(fontSize: 15.5, height: 1.35, color: context.muted)),
          const SizedBox(height: 10),
          if (courses.isEmpty)
            Text('Belum ada mata kuliah. Tambahkan di Beranda.',
                style: TextStyle(fontSize: 15.5, color: context.muted)),
          for (final c in courses)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(c.code,
                            style: TextStyle(
                                fontSize: 20,
                                letterSpacing: 3,
                                fontWeight: FontWeight.w800,
                                color: context.accent)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_rounded, color: context.muted),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: c.code));
                      showToast(context, 'Kode ${c.name} disalin');
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    if (_old.text.isEmpty) {
      setState(() => _error = 'Isi password lama.');
      return;
    }
    if (_new.text.length < 6) {
      setState(() => _error = 'Password baru minimal 6 karakter.');
      return;
    }
    if (_new.text != _again.text) {
      setState(() => _error = 'Konfirmasi password tidak sama.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await app.changePassword(_old.text, _new.text);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    showToast(context, 'Password diganti', icon: Icons.lock_rounded);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Ganti Password',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Setelah diganti, perangkat lain harus masuk ulang.',
            style: TextStyle(color: context.muted)),
        const SizedBox(height: 18),
        AppTextField(label: 'Password lama', controller: _old, obscure: true),
        const SizedBox(height: 12),
        AppTextField(label: 'Password baru', controller: _new, obscure: true),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Ulangi password baru',
          controller: _again,
          obscure: true,
          errorText: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 18),
        PrimaryButton(
            label: 'Simpan Password', loading: _saving, onPressed: _save),
      ],
    );
  }
}

/// Saklar pengingat deadline (notifikasi lokal H-3, 24 jam, dan saat deadline).
class _RemindersCard extends StatelessWidget {
  const _RemindersCard();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dosen = app.user?.role == Role.dosen;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration:
                BoxDecoration(color: context.softIndigo, shape: BoxShape.circle),
            child: Icon(Icons.notifications_active_rounded,
                color: context.accent, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Pengingat Deadline',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                    dosen
                        ? 'Notifikasi saat deadline tiba jika masih ada kelompok yang belum diterima.'
                        : 'Notifikasi H-3, 24 jam, dan saat deadline untuk tugas yang belum diterima dosen.',
                    style: TextStyle(fontSize: 14.5, height: 1.35, color: context.muted)),
              ],
            ),
          ),
          Switch(
            value: app.remindersOn,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              app.setRemindersOn(v);
            },
          ),
        ],
      ),
    );
  }
}

/// Kode pemulihan dosen: status dan tombol membuat kode baru.
class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.hasCode});
  final bool hasCode;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () async {
        final app = AppScope.of(context);
        final ok = await showAppSheet<bool>(context, const _RecoverySheet());
        if (ok != true || !context.mounted) return;
        final code = app.pendingRecoveryCode;
        if (code == null) return;
        await showRecoveryCodeDialog(context, code);
        app.pendingRecoveryCode = null;
      },
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                color: toneOf(context, hasCode ? Tone.green : Tone.yellow).bg,
                shape: BoxShape.circle),
            child: Icon(Icons.key_rounded,
                color: toneOf(context, hasCode ? Tone.green : Tone.yellow).fg,
                size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kode Pemulihan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                    hasCode
                        ? 'Aktif. Ketuk untuk membuat kode baru (kode lama tidak berlaku).'
                        : 'Belum ada. Buat sekarang supaya bisa masuk lagi kalau lupa password.',
                    style: TextStyle(fontSize: 14.5, height: 1.35, color: context.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.muted),
        ],
      ),
    );
  }
}

class _RecoverySheet extends StatefulWidget {
  const _RecoverySheet();

  @override
  State<_RecoverySheet> createState() => _RecoverySheetState();
}

class _RecoverySheetState extends State<_RecoverySheet> {
  final _pw = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_pw.text.isEmpty) {
      setState(() => _error = 'Isi password akunmu.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await AppScope.of(context).regenerateRecovery(_pw.text);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Buat Kode Pemulihan',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Masukkan password untuk konfirmasi. Kode lama langsung tidak berlaku.',
            style: TextStyle(color: context.muted)),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Password',
          controller: _pw,
          obscure: true,
          errorText: _error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _go(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'Buat Kode', loading: _saving, onPressed: _go),
      ],
    );
  }
}

/// Pilih suasana beranda dan tema: Otomatis (ikut jam) atau dikunci ke pagi/siang/sore/malam.
class _SkyModeCard extends StatelessWidget {
  const _SkyModeCard();

  static const _items = <(SkyMode, String, String, String)>[
    (SkyMode.pagi, '🌅', 'Pagi', 'Burung berkicau'),
    (SkyMode.siang, '☀️', 'Siang', 'Pesawat melintas'),
    (SkyMode.sore, '🌇', 'Sore', 'Layang-layang'),
    (SkyMode.malam, '🌙', 'Malam', 'Bintang jatuh'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = toneOf(context, Tone.indigo);

    Widget tile(SkyMode m, String emoji, String title, String sub,
        {bool wide = false}) {
      final sel = app.skyMode == m;
      return Pressable(
        onTap: () {
          HapticFeedback.selectionClick();
          app.setSkyMode(m);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: sel ? c.bg : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: sel ? c.fg : context.border, width: sel ? 1.6 : 1.2),
          ),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: sel ? c.fg : context.ink)),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: context.muted)),
                  ],
                ),
              ),
              if (sel) Icon(Icons.check_circle_rounded, color: c.fg, size: 20),
            ],
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Suasana & Tema',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              'Mengubah langit di beranda dan tema aplikasi. Pagi, siang, dan sore terang; malam gelap.',
              style: TextStyle(fontSize: 14.5, height: 1.35, color: context.muted)),
          const SizedBox(height: 14),
          tile(SkyMode.otomatis, '🔄', 'Otomatis', 'Mengikuti jam perangkat'),
          const SizedBox(height: 10),
          for (var r = 0; r < 2; r++) ...[
            if (r > 0) const SizedBox(height: 10),
            Row(
              children: [
                for (var k = 0; k < 2; k++) ...[
                  if (k > 0) const SizedBox(width: 10),
                  Expanded(
                    child: tile(_items[r * 2 + k].$1, _items[r * 2 + k].$2,
                        _items[r * 2 + k].$3, _items[r * 2 + k].$4),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

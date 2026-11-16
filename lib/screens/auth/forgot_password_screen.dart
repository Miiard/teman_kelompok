import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';
import 'recovery_code_dialog.dart';

/// Lupa kata sandi (sebelum masuk). Tanpa layanan email: mahasiswa mengirim permintaan ke dosen
/// mata kuliahnya (dosen membuat kata sandi sementara); dosen memakai kode pemulihan dari saat daftar.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _newPw = TextEditingController();
  int _type = 0; // 0 mahasiswa, 1 dosen
  bool _loading = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _newPw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Masukkan email akunmu dengan benar.');
      return;
    }
    if (_type == 1) {
      await _recover(email);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await AppScope.of(context).requestPasswordReset(email);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _loading = false;
      _sent = true;
    });
  }

  /// Dosen: kode pemulihan + password baru, lalu langsung masuk.
  Future<void> _recover(String email) async {
    if (_code.text.trim().length < 12) {
      setState(() => _error = 'Masukkan kode pemulihan lengkap (12 karakter).');
      return;
    }
    if (_newPw.text.length < 6) {
      setState(() => _error = 'Password baru minimal 6 karakter.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = AppScope.of(context);
    final err = await app.recoverDosen(
        email: email, code: _code.text, newPassword: _newPw.text);
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    HapticFeedback.mediumImpact();
    final code = app.pendingRecoveryCode;
    if (code != null) {
      await showRecoveryCodeDialog(context, code);
      app.pendingRecoveryCode = null;
      if (!mounted) return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Reveal(
              child: ScreenHeader(
                title: 'Lupa Kata Sandi',
                subtitle: _type == 0
                    ? 'Dosenmu akan membantu membuat kata sandi sementara.'
                    : 'Masuk lagi dengan kode pemulihan dari saat kamu mendaftar.',
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 18),
            Reveal(
              index: 1,
              child: SegmentedToggle(
                labels: const ['Mahasiswa', 'Dosen'],
                index: _type,
                onChanged: (i) => setState(() {
                  _type = i;
                  _error = null;
                  _sent = false;
                }),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: 2,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cara kerjanya',
                        style:
                            TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    if (_type == 0) ...[
                      const _Step(1, 'Kirim permintaan dengan email akunmu.'),
                      const _Step(2,
                          'Dosen mata kuliahmu mendapat notifikasi dan membuat kata sandi sementara.'),
                      const _Step(3,
                          'Ambil kata sandi itu dari dosen, masuk, lalu ganti di Pengaturan.'),
                    ] else ...[
                      const _Step(1,
                          'Ketik email akun dosen dan kode pemulihan yang kamu simpan saat mendaftar.'),
                      const _Step(2, 'Tentukan password baru.'),
                      const _Step(3,
                          'Kamu langsung masuk, dan diberi kode pemulihan baru. Kode lama tidak berlaku lagi.'),
                      const SizedBox(height: 2),
                      Text(
                          'Kode hilang? Selama masih masuk di perangkat lain, buat kode baru di Pengaturan. Kalau tidak ada yang tersisa, hubungi admin server.',
                          style: TextStyle(
                              fontSize: 14, height: 1.4, color: context.muted)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              child: _sent && _type == 0 ? _success(context) : _form(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    return Column(
      key: ValueKey('form$_type'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Email',
          hint: _type == 0 ? 'nama@student.ac.id' : 'nama@kampus.ac.id',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: Icons.mail_outline_rounded,
          errorText: _type == 0 ? _error : null,
          textInputAction:
              _type == 0 ? TextInputAction.done : TextInputAction.next,
          onSubmitted: (_) => _type == 0 ? _submit() : null,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        if (_type == 1) ...[
          const SizedBox(height: 12),
          AppTextField(
            label: 'Kode pemulihan',
            hint: 'XXXX-XXXX-XXXX',
            controller: _code,
            prefixIcon: Icons.key_rounded,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Password baru',
            controller: _newPw,
            obscure: true,
            prefixIcon: Icons.lock_outline_rounded,
            errorText: _error,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: _type == 0 ? 'Kirim Permintaan ke Dosen' : 'Atur Password & Masuk',
          icon: _type == 0 ? Icons.send_rounded : Icons.login_rounded,
          loading: _loading,
          onPressed: _submit,
        ),
      ],
    );
  }

  Widget _success(BuildContext context) {
    final t = toneOf(context, Tone.green);
    return Column(
      key: const ValueKey('sent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.mark_email_read_rounded, color: t.fg, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Permintaan terkirim. Jika email itu terdaftar sebagai mahasiswa, dosen mata kuliahmu sudah diberi tahu. Temui dosen untuk mengambil kata sandi sementara.',
                  style: TextStyle(
                      fontSize: 15.5,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: t.fg),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Kembali ke Masuk',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.text);
  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration:
                BoxDecoration(color: context.softIndigo, shape: BoxShape.circle),
            child: Text('$n',
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: context.accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(text,
                  style: const TextStyle(fontSize: 15.5, height: 1.4)),
            ),
          ),
        ],
      ),
    );
  }
}

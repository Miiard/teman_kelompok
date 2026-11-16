import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';
import 'recovery_code_dialog.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _nim = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  int _type = 1; // 0 = Dosen, 1 = Mahasiswa
  bool _loading = false;
  String? _error;

  bool get _isDosen => _type == 0;

  @override
  void dispose() {
    _name.dispose();
    _nim.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    String? err;
    if (_name.text.trim().isEmpty) {
      err = 'Nama lengkap wajib diisi.';
    } else if (!_isDosen && _nim.text.trim().isEmpty) {
      err = 'NIM wajib diisi untuk mahasiswa.';
    } else if (!_email.text.contains('@')) {
      err = 'Masukkan email yang valid.';
    } else if (_pass.text.length < 6) {
      err = 'Password minimal 6 karakter.';
    }
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = err);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = AppScope.of(context);
    final res = await app.register(
      name: _name.text,
      email: _email.text,
      password: _pass.text,
      role: _isDosen ? Role.dosen : Role.mahasiswa,
      nim: _nim.text,
    );
    if (res != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _loading = false;
        _error = res;
      });
      return;
    }
    if (!mounted) return;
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Reveal(
                child: Row(
                  children: [
                    RoundIconButton(
                      icon: Icons.chevron_left_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    const Hero(tag: 'app-logo', child: AppLogo(size: 64)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Reveal(
                index: 1,
                child: Text('Buat Akun Baru',
                    style: TextStyle(fontSize: 31, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 8),
              Reveal(
                index: 2,
                child: Text('Pilih jenis akun, lalu lengkapi data dirimu.',
                    style: TextStyle(fontSize: 16.5, color: context.muted)),
              ),
              const SizedBox(height: 20),
              Reveal(
                index: 3,
                child: SegmentedToggle(
                  labels: const ['Dosen', 'Mahasiswa'],
                  index: _type,
                  onChanged: (i) => setState(() => _type = i),
                ),
              ),
              const SizedBox(height: 20),
              Reveal(
                index: 4,
                child: AppTextField(
                  label: 'Nama Lengkap',
                  hint: 'Masukkan nama',
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SizeTransition(sizeFactor: anim, child: child),
                  ),
                  child: _isDosen
                      ? const SizedBox(key: ValueKey('no-nim'), width: double.infinity)
                      : Padding(
                          key: const ValueKey('nim'),
                          padding: const EdgeInsets.only(top: 18),
                          child: AppTextField(
                            label: 'NIM',
                            hint: 'Masukkan NIM',
                            controller: _nim,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 5,
                child: AppTextField(
                  label: 'Email',
                  hint: 'nama@student.ac.id',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 6,
                child: AppTextField(
                  label: 'Password',
                  hint: 'Minimal 6 karakter',
                  controller: _pass,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                size: 18, color: AppColors.danger),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(_error!,
                                  style: const TextStyle(
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 22),
              Reveal(
                index: 7,
                child: PrimaryButton(
                  label: 'Daftar',
                  loading: _loading,
                  onPressed: _submit,
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: Text(
                  _isDosen
                      ? 'Dosen tidak mengisi NIM. Tiap mata kuliah yang kamu tambahkan punya kode sendiri.'
                      : 'Mahasiswa bisa menambah mata kuliah lewat kode dari dosen.',
                  key: ValueKey(_isDosen),
                  style: TextStyle(
                      fontSize: 15, color: context.muted, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

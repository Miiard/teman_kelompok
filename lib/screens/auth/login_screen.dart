import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat(reverse: true);
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _float.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final pass = _pass.text;
    String? err;
    if (!email.contains('@')) {
      err = 'Masukkan email yang valid.';
    } else if (pass.length < 6) {
      err = 'Password minimal 6 karakter.';
    }
    if (err == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
      err = await AppScope.of(context).login(email, pass);
    }
    if (!mounted) return;
    if (err != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _loading = false;
        _error = err;
      });
      _shake.forward(from: 0);
    }
  }

  void _openServer() {
    HapticFeedback.selectionClick();
    showAppSheet<void>(context, const _ServerSheet());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Hero(float: _float, onServer: _openServer),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Reveal(
                    index: 1,
                    child: Text('Selamat Datang Kembali!',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.15)),
                  ),
                  const SizedBox(height: 8),
                  Reveal(
                    index: 2,
                    child: Text('Masuk sebagai dosen atau mahasiswa.',
                        style: TextStyle(fontSize: 16.5, color: context.muted)),
                  ),
                  const SizedBox(height: 22),
                  AnimatedBuilder(
                    animation: _shake,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(
                          sin(_shake.value * pi * 6) * (1 - _shake.value) * 12,
                          0),
                      child: child,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Reveal(
                          index: 3,
                          child: AppTextField(
                            label: 'Email',
                            hint: 'nama@student.ac.id',
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.mail_outline_rounded,
                            textInputAction: TextInputAction.next,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Reveal(
                          index: 4,
                          child: AppTextField(
                            label: 'Password',
                            hint: 'Masukkan password',
                            controller: _pass,
                            obscure: true,
                            prefixIcon: Icons.lock_outline_rounded,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Pressable(
                            onTap: () => Navigator.of(context).push(
                              SoftRoute<void>(ForgotPasswordScreen(
                                  initialEmail: _email.text.trim())),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 0, 4),
                              child: Text('Lupa kata sandi?',
                                  style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: context.accent)),
                            ),
                          ),
                        ),
                      ],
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
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                    index: 5,
                    child: PrimaryButton(
                      label: 'Masuk',
                      loading: _loading,
                      onPressed: _submit,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Reveal(
                    index: 6,
                    child: Center(
                      child: Pressable(
                        onTap: () => Navigator.of(context)
                            .push(SoftRoute<void>(const RegisterScreen())),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 14),
                          child: Text.rich(
                            TextSpan(
                              text: 'Belum punya akun? ',
                              style:
                                  TextStyle(fontSize: 16, color: context.muted),
                              children: [
                                TextSpan(
                                  text: 'Daftar',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: context.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.float, required this.onServer});
  final Animation<double> float;
  final VoidCallback onServer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gradStart, AppColors.primary, AppColors.primaryDeep],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(44)),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              top: -40,
              right: -50,
              child: _Blob(size: 190, color: Colors.white.withOpacity(0.18)),
            ),
            Positioned(
              bottom: -30,
              left: -60,
              child: _Blob(size: 170, color: AppColors.sun.withOpacity(0.35)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Pressable(
                      onTap: onServer,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.dns_rounded,
                            color: Colors.white, size: 23),
                      ),
                    ),
                  ),
                  Reveal(
                    child: AnimatedBuilder(
                      animation: float,
                      builder: (_, child) => Transform.translate(
                        offset: Offset(0, sin(float.value * pi) * -7),
                        child: child,
                      ),
                      child: Container(
                        width: 122,
                        height: 122,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: const ClipOval(child: AppLogo(size: 110)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Reveal(
                    index: 1,
                    child: Text('Teman Kelompok',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 4),
                  Reveal(
                    index: 2,
                    child: Text('Mencari & Membentuk Kelompok Mahasiswa',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.88),
                            fontSize: 14.5)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }
}

/// Atur alamat server tanpa build ulang (emulator, HP asli, dll).
class _ServerSheet extends StatefulWidget {
  const _ServerSheet();

  @override
  State<_ServerSheet> createState() => _ServerSheetState();
}

class _ServerSheetState extends State<_ServerSheet> {
  late final TextEditingController _c;
  String? _status;
  bool _ok = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    _c = TextEditingController(text: app.api.baseUrl);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    final app = AppScope.of(context);
    setState(() {
      _busy = true;
      _status = null;
    });
    app.setApiBase(_c.text);
    try {
      await app.api.get('/health');
      if (!mounted) return;
      setState(() {
        _ok = true;
        _status = 'Terhubung ke server.';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _status = e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Alamat server',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Emulator Android: http://10.0.2.2:8090/api\nHP asli: http://IP-LAPTOP:8090/api',
          style: TextStyle(color: context.muted, height: 1.4),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'URL API',
          hint: 'http://10.0.2.2:8090/api',
          controller: _c,
          keyboardType: TextInputType.url,
          prefixIcon: Icons.dns_rounded,
        ),
        if (_status != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(_ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                  size: 18, color: _ok ? AppColors.green : AppColors.danger),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_status!,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _ok ? AppColors.green : AppColors.danger)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Simpan & Tes Koneksi',
          loading: _busy,
          onPressed: _test,
        ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';

/// Animasi pembuka: logo muncul membal, cincin berdenyut, judul naik pelan,
/// lalu tiga titik memuat. Tampil minimal ~2,6 detik atau sampai data siap.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _in.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _iv(double a, double b, Curve c) =>
      Interval(a, b, curve: c).transform(_in.value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: AnimatedBuilder(
        animation: Listenable.merge([_in, _loop]),
        builder: (context, _) {
          final logo = _iv(0.0, 0.5, Curves.elasticOut);
          final title = _iv(0.30, 0.65, Curves.easeOutCubic);
          final tag = _iv(0.50, 0.85, Curves.easeOutCubic);
          final dots = _iv(0.65, 1.0, Curves.easeOut);
          final t = _loop.value;

          return Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.gradStart,
                  AppColors.primary,
                  AppColors.primaryDeep,
                ],
              ),
            ),
            child: Stack(
              children: [
                _Bubble(x: 0.12, y: 0.14, size: 120, t: t, phase: 0.0),
                _Bubble(x: 0.86, y: 0.22, size: 70, t: t, phase: 0.3),
                _Bubble(x: 0.18, y: 0.78, size: 90, t: t, phase: 0.6),
                _Bubble(x: 0.82, y: 0.84, size: 140, t: t, phase: 0.8),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 280,
                        height: 280,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var k = 0; k < 2; k++)
                              _Ring(progress: (t + k * 0.5) % 1.0, show: logo),
                            Transform.scale(
                              scale: logo,
                              child: Container(
                                width: 156,
                                height: 156,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.22),
                                      blurRadius: 30,
                                      offset: const Offset(0, 14),
                                    ),
                                  ],
                                ),
                                child: const ClipOval(child: AppLogo(size: 140)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Opacity(
                        opacity: title.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, 22 * (1 - title)),
                          child: const Text(
                            'Teman Kelompok',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Opacity(
                        opacity: tag.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - tag)),
                          child: Text(
                            'Mencari & Membentuk Kelompok Mahasiswa',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.88),
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      Opacity(
                        opacity: dots.clamp(0.0, 1.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var k = 0; k < 3; k++)
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(
                                    0.45 +
                                        0.55 *
                                            (0.5 +
                                                0.5 *
                                                    math.sin((t * 2 - k * 0.25) *
                                                        math.pi *
                                                        2)),
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.show});
  final double progress;
  final double show;

  @override
  Widget build(BuildContext context) {
    final size = 156 + 110 * progress;
    final opacity = (1 - progress) * 0.35 * show.clamp(0.0, 1.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(opacity), width: 2.5),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.x,
    required this.y,
    required this.size,
    required this.t,
    required this.phase,
  });
  final double x;
  final double y;
  final double size;
  final double t;
  final double phase;

  @override
  Widget build(BuildContext context) {
    final dy = math.sin((t + phase) * math.pi * 2) * 14;
    return Align(
      alignment: Alignment(x * 2 - 1, y * 2 - 1),
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Colors.white.withOpacity(0.16),
                Colors.white.withOpacity(0.0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

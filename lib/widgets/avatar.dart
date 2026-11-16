import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Foto profil bulat. Kalau belum ada foto (atau gagal dimuat), tampil inisial nama.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.path, this.size = 48});
  final String name;
  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final url = app.avatarUrl(path);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: context.softIndigo, shape: BoxShape.circle),
      child: Text(initialOf(name),
          style: TextStyle(
              fontSize: size * 0.4,
              fontWeight: FontWeight.w800,
              color: context.accent)),
    );
    if (url == null) return fallback;
    return ClipOval(
      child: Image.network(
        url,
        headers: app.imageHeaders,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (_, child, progress) => progress == null ? child : fallback,
      ),
    );
  }
}

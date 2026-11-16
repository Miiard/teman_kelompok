import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// Ubah foto profil: pilih kamera, galeri, atau hapus. Dipakai di Pengaturan dan sapaan awal.
/// Mengembalikan true bila foto berubah.
Future<bool> editProfilePhoto(BuildContext context) async {
  final app = AppScope.of(context);
  final hasPhoto = app.user?.avatar != null;
  final action = await showAppSheet<String>(context, _PhotoSheet(hasPhoto: hasPhoto));
  if (action == null || !context.mounted) return false;

  if (action == 'remove') {
    final err = await app.removeAvatar();
    if (!context.mounted) return false;
    showToast(context, err ?? 'Foto profil dihapus', error: err != null);
    return err == null;
  }

  try {
    final file = await ImagePicker().pickImage(
      source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 640,
      maxHeight: 640,
      imageQuality: 82,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file == null || !context.mounted) return false; // dibatalkan
    final bytes = await file.readAsBytes();
    final err = await app.setAvatar(bytes);
    if (!context.mounted) return false;
    showToast(context, err ?? 'Foto profil diperbarui',
        error: err != null, icon: Icons.photo_camera_rounded);
    return err == null;
  } catch (_) {
    if (context.mounted) {
      showToast(
          context,
          action == 'camera'
              ? 'Kamera tidak bisa dibuka. Periksa izin aplikasi.'
              : 'Galeri tidak bisa dibuka. Periksa izin aplikasi.',
          error: true);
    }
    return false;
  }
}

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({required this.hasPhoto});
  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String label, String value, {bool danger = false}) {
      final color = danger ? AppColors.danger : context.ink;
      return Pressable(
        onTap: () => Navigator.of(context).pop(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: danger ? toneOf(context, Tone.red).bg : context.softIndigo,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon,
                    color: danger ? AppColors.danger : context.accent, size: 24),
              ),
              const SizedBox(width: 14),
              Text(label,
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Foto profil',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Foto dilihat dosen dan teman satu mata kuliah.',
            style: TextStyle(color: context.muted)),
        const SizedBox(height: 8),
        option(Icons.photo_camera_rounded, 'Ambil foto', 'camera'),
        option(Icons.photo_library_rounded, 'Pilih dari galeri', 'gallery'),
        if (hasPhoto)
          option(Icons.delete_outline_rounded, 'Hapus foto', 'remove', danger: true),
      ],
    );
  }
}

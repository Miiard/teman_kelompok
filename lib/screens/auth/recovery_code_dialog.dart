import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../widgets/ui.dart';

/// Menampilkan kode pemulihan dosen. Kode hanya muncul sekali (server hanya menyimpan hash-nya),
/// jadi dialog ini tidak bisa ditutup sebelum dosen menyatakan sudah menyimpannya.
Future<void> showRecoveryCodeDialog(BuildContext context, String code) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(canPop: false, child: _RecoveryDialog(code: code)),
  );
}

class _RecoveryDialog extends StatefulWidget {
  const _RecoveryDialog({required this.code});
  final String code;

  @override
  State<_RecoveryDialog> createState() => _RecoveryDialogState();
}

class _RecoveryDialogState extends State<_RecoveryDialog> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: const Text('Simpan Kode Pemulihan',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kalau suatu hari lupa password, kode ini satu-satunya cara masuk kembali ke akun dosenmu. Kode hanya ditampilkan sekali.',
              style: TextStyle(color: context.muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: context.softIndigo,
                borderRadius: BorderRadius.circular(18),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SelectableText(
                  widget.code,
                  style: TextStyle(
                    fontSize: 28,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w800,
                    color: context.accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Pressable(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: widget.code));
                  showToast(context, 'Kode disalin');
                },
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.copy_rounded, size: 18, color: context.accent),
                      const SizedBox(width: 6),
                      Text('Salin kode',
                          style: TextStyle(
                              color: context.accent,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Simpan di pengelola kata sandi atau catat di tempat aman. Jangan dibagikan ke siapa pun.',
              style: TextStyle(fontSize: 13.5, height: 1.4, color: context.muted),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _saved = !_saved),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Checkbox(
                      value: _saved,
                      onChanged: (v) => setState(() => _saved = v ?? false),
                    ),
                    const Expanded(
                      child: Text('Saya sudah menyimpan kode ini',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saved ? () => Navigator.of(context).pop() : null,
          child: Text('Lanjut',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _saved ? AppColors.primary : context.muted)),
        ),
      ],
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';

/// Menjadwalkan notifikasi lokal (tanpa server push): berjalan walau aplikasi tertutup.
/// Hanya aktif di Android dan iOS; di platform lain semua fungsi diam saja.
class ReminderService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _asked = false;
  String _lastSig = '';

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> _init() async {
    if (!supported) return false;
    if (_ready) return true;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ));
      _ready = true;
    } catch (e) {
      debugPrint('Pengingat tidak bisa dimulai: $e');
    }
    return _ready;
  }

  /// Meminta izin notifikasi (Android 13+ dan iOS). Aman dipanggil berulang; hanya bertanya sekali per sesi aplikasi.
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    if (_asked) return true;
    _asked = true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? true;
      if (ios != null) {
        return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }
    } catch (e) {
      debugPrint('Izin notifikasi gagal: $e');
    }
    return false;
  }

  /// Mengganti semua jadwal dengan [plan]. Tidak melakukan apa-apa kalau daftar sama dengan sebelumnya.
  Future<void> sync(List<PlannedReminder> plan) async {
    if (!await _init()) return;
    final sig = plan.join('\n');
    if (sig == _lastSig) return;
    _lastSig = sig;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'deadline',
        'Pengingat deadline',
        channelDescription: 'Pengingat H-3, 24 jam, dan saat deadline tugas kelompok',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    for (final p in plan) {
      try {
        await _plugin.zonedSchedule(
          p.id,
          p.title,
          p.body,
          tz.TZDateTime.from(p.when, tz.UTC), // waktu mutlak, jadi zona waktu tidak berpengaruh
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (e) {
        debugPrint('Gagal menjadwalkan ${p.id}: $e');
      }
    }
  }

  Future<void> cancelAll() async {
    _lastSig = '';
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}

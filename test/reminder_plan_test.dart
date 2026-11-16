import 'package:flutter_test/flutter_test.dart';
import 'package:teman_kelompok/screens/mahasiswa/reminder_utils.dart';
import 'package:teman_kelompok/services/reminder_plan.dart';
import 'package:teman_kelompok/state/app_state.dart';

TaskItem task(String id, DateTime deadline, {int accepted = 0, int groups = 2}) =>
    TaskItem(
      id: id,
      courseId: '1',
      title: 'Tugas $id',
      deadline: deadline,
      note: '',
      groups: [
        for (var i = 0; i < groups; i++)
          GroupStatus('Kelompok ${i + 1}', 3, accepted: i < accepted),
      ],
    );

void main() {
  final now = DateTime(2026, 11, 14, 12);

  List<PlannedReminder> mhs(List<TaskItem> t, {bool Function(TaskItem)? need}) =>
      planReminders(
        role: Role.mahasiswa,
        tasks: t,
        courseName: (_) => 'PPB',
        mahasiswaNeedsReminder: need ?? (_) => true,
        now: now,
      );

  test('mahasiswa: deadline jauh dapat tiga pengingat berurutan', () {
    final d = now.add(const Duration(days: 10));
    final p = mhs([task('1', d)]);
    expect(p.length, 3);
    expect(p[0].when, d.subtract(kReminderH3));
    expect(p[1].when, d.subtract(kReminder24));
    expect(p[2].when, d);
    expect(p.map((e) => e.id).toSet().length, 3);
  });

  test('mahasiswa: hanya waktu yang belum lewat', () {
    final p = mhs([task('1', now.add(const Duration(hours: 30)))]);
    expect(p.length, 2); // H-3 sudah lewat
    final q = mhs([task('1', now.add(const Duration(hours: 5)))]);
    expect(q.length, 1);
    expect(mhs([task('1', now.subtract(const Duration(hours: 1)))]), isEmpty);
  });

  test('mahasiswa: tugas yang tak perlu diingatkan dilewati', () {
    final d = now.add(const Duration(days: 10));
    expect(mhs([task('1', d)], need: (_) => false), isEmpty);
  });

  test('dosen: satu pengingat hanya jika masih ada kelompok belum diterima', () {
    final d = now.add(const Duration(days: 2));
    List<PlannedReminder> dsn(TaskItem t) => planReminders(
          role: Role.dosen,
          tasks: [t],
          courseName: (_) => 'PPB',
          mahasiswaNeedsReminder: (_) => false,
          now: now,
        );
    expect(dsn(task('1', d)).length, 1);
    expect(dsn(task('1', d)).first.body, contains('2 kelompok'));
    expect(dsn(task('1', d, accepted: 2)), isEmpty);
    expect(dsn(task('1', d, groups: 0)), isEmpty);
  });

  test('dipotong ke batas dan diurut terdekat dulu', () {
    final tasks = [
      for (var i = 1; i <= 30; i++) task('$i', now.add(Duration(days: 10 + i))),
    ];
    final p = planReminders(
      role: Role.mahasiswa,
      tasks: tasks,
      courseName: (_) => 'PPB',
      mahasiswaNeedsReminder: (_) => true,
      now: now,
      limit: 60,
    );
    expect(p.length, 60);
    for (var i = 1; i < p.length; i++) {
      expect(p[i].when.isBefore(p[i - 1].when), isFalse);
    }
  });

  test('id stabil dan unik per jenis', () {
    expect(reminderId('7', ReminderKind.h3), reminderId('7', ReminderKind.h3));
    expect(reminderId('7', ReminderKind.h3) == reminderId('7', ReminderKind.h24), isFalse);
    expect(reminderId('abc', ReminderKind.h3), greaterThanOrEqualTo(0));
  });

  test('ringkasan pengingat', () {
    final d = now.add(const Duration(days: 10));
    expect(reminderSummary(now, d), 'Pengingat H-3 dan 24 jam dijadwalkan');
    expect(reminderSummary(d.add(const Duration(minutes: 1)), d), startsWith('Lewat deadline'));
  });
}

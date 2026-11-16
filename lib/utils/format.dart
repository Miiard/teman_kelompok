import '../theme/app_theme.dart';

const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) => '${_two(d.hour)}.${_two(d.minute)}';
String fmtDateTime(DateTime d) => '${fmtDate(d)}, ${fmtTime(d)}';
String fmtLongDate(DateTime d) => '${_days[d.weekday - 1]}, ${fmtDateTime(d)}';

/// Contoh: "Selasa, 10 November, 21.00"
String fmtDayMonthTime(DateTime d) =>
    '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}, ${fmtTime(d)}';

/// Contoh: "7 November"
String fmtDayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Contoh: "13 Nov"
String fmtShort(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// Contoh: "13 Nov, 21.00"
String fmtShortTime(DateTime d) => '${fmtShort(d)}, ${fmtTime(d)}';

String fmtCountdown(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${_two(s ~/ 60)}:${_two(s % 60)}';
}

/// "H-3", "22 jam", atau "Lewat".
String remainingLabel(Duration d) {
  if (d.isNegative) return 'Lewat';
  final h = d.inHours;
  if (h < 24) return '${h < 1 ? 1 : h} jam';
  return 'H-${(d.inMinutes / 1440).ceil()}';
}

Tone remainingTone(Duration d) {
  if (d.isNegative || d.inHours < 24) return Tone.red;
  if (d.inMinutes <= 72 * 60) return Tone.yellow;
  return Tone.green;
}

String initialOf(String name) {
  final t = name.trim();
  return t.isEmpty ? '?' : t[0].toUpperCase();
}

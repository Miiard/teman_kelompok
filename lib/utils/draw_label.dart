import '../state/app_state.dart';
import 'format.dart';

/// Nama singkat sebuah pembagian kelompok, mis. "Gacha 13 Nov 2026 · 4 kelompok".
String drawLabel(GachaEntry e) =>
    '${e.gacha ? 'Gacha' : 'Sesi join'} ${fmtDate(e.date)} · ${e.groupCount} kelompok';

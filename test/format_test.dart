import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:teman_kelompok/state/app_state.dart';
import 'package:teman_kelompok/utils/format.dart';

void main() {
  test('pembagian ukuran kelompok merata', () {
    expect(AppState.sizesFor(32, 8), [4, 4, 4, 4, 4, 4, 4, 4]);
    expect(AppState.sizesFor(10, 3), [4, 3, 3]);
    expect(AppState.sizesFor(2, 3), [1, 1, 0]);
  });

  test('buildDraw membagi semua mahasiswa tanpa duplikat', () {
    final pool = [for (var i = 0; i < 11; i++) Student('M$i', '$i')];
    final g = AppState.buildDraw(pool, 4, rnd: Random(1));
    expect(g.length, 4);
    expect(g.map((e) => e.members.length).toList(), [3, 3, 3, 2]);
    final nims = g.expand((e) => e.members).map((s) => s.nim).toList();
    expect(nims.toSet().length, 11);
    expect(g.first.name, 'Kelompok 1');
  });

  test('label sisa waktu', () {
    expect(remainingLabel(const Duration(days: 3)), 'H-3');
    expect(remainingLabel(const Duration(hours: 5)), '5 jam');
    expect(remainingLabel(const Duration(minutes: -1)), 'Lewat');
  });
}

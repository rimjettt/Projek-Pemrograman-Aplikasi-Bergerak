import 'package:flutter_test/flutter_test.dart';
import 'package:pustakaku_flutter/data/violation_repository.dart';

void main() {
  test('denda dijumlahkan pada bulan dan tahun verifikasi', () {
    final totals = monthlyFineTotals([
      ViolationVerification(verifiedAt: DateTime(2026, 11, 1), fineAmount: 5000),
      ViolationVerification(verifiedAt: DateTime(2026, 11, 27), fineAmount: 2000),
      ViolationVerification(verifiedAt: DateTime(2026, 12, 1), fineAmount: 4000),
      ViolationVerification(verifiedAt: DateTime(2025, 11, 27), fineAmount: 8000),
      ViolationVerification(verifiedAt: DateTime(2026, 11, 27), fineAmount: null),
      const ViolationVerification(verifiedAt: null, fineAmount: 3000),
    ], 2026);

    expect(totals, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7000, 4000]);
    expect(formatRupiah(totals[10]), 'Rp7.000');
  });
}

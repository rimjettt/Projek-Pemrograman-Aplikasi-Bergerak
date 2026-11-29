import 'package:cloud_firestore/cloud_firestore.dart';

class ViolationVerification {
  const ViolationVerification({
    required this.verifiedAt,
    required this.fineAmount,
    this.paidAt,
  });

  final DateTime? verifiedAt;
  final int? fineAmount;
  final DateTime? paidAt;

  factory ViolationVerification.fromData(Map<String, dynamic> data) =>
      ViolationVerification(
        verifiedAt: (data['verifiedAt'] as Timestamp?)?.toDate(),
        fineAmount: data['fineAmount'] as int?,
        paidAt: (data['paidAt'] as Timestamp?)?.toDate(),
      );
}

class ViolationRepository {
  CollectionReference<Map<String, dynamic>> get _checks =>
      FirebaseFirestore.instance.collection('pelanggaran');

  Stream<Map<String, ViolationVerification>> watch() {
    return _checks.snapshots().map((snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: ViolationVerification.fromData(doc.data()),
        });
  }

  Stream<ViolationVerification?> watchForLoan(String loanId) =>
      _checks.doc(loanId).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : ViolationVerification.fromData(data);
      });

  Future<void> markPaid(String loanId, int expectedAmount) async {
    final doc = _checks.doc(loanId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final data = (await transaction.get(doc)).data();
      if (data == null) throw StateError('Tagihan denda tidak ditemukan.');
      final verification = ViolationVerification.fromData(data);
      if ((verification.fineAmount ?? 0) <= 0) {
        throw StateError('Kasus ini tidak memiliki tagihan denda.');
      }
      if (verification.paidAt != null) return;
      if (verification.fineAmount != expectedAmount) {
        throw StateError('Nominal denda sudah berubah. Periksa tagihan lagi.');
      }
      transaction.update(doc, {'paidAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> verify(String loanId, int fineAmount) async {
    final doc = _checks.doc(loanId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final current = await transaction.get(doc);
      if (current.exists) {
        if (current.data()?['paidAt'] != null) {
          throw StateError(
              'Nominal denda yang sudah lunas tidak dapat diubah.');
        }
        transaction.update(doc, {'fineAmount': fineAmount});
      } else {
        transaction.set(doc, {
          'verifiedAt': FieldValue.serverTimestamp(),
          'fineAmount': fineAmount,
        });
      }
    });
  }
}

String formatRupiah(int amount) =>
    'Rp${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

List<int> monthlyFineTotals(
  Iterable<ViolationVerification> verifications,
  int year,
) {
  final totals = List<int>.filled(12, 0);
  for (final verification in verifications) {
    final date = verification.verifiedAt;
    final amount = verification.fineAmount;
    if (date != null && date.year == year && amount != null) {
      totals[date.month - 1] += amount;
    }
  }
  return totals;
}

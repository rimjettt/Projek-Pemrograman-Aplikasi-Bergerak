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
        fineAmount: (data['fineAmount'] as num?)?.toInt(),
        paidAt: (data['paidAt'] as Timestamp?)?.toDate(),
      );
}

/// Satu catatan suspend untuk satu pengajuan peminjaman.
/// Data disimpan dalam pelanggaran/{loanId} di Firestore.
class SuspendHistoryRecord {
  const SuspendHistoryRecord({
    required this.loanId,
    required this.uid,
    required this.bookTitle,
    required this.reason,
    required this.startedAt,
    required this.durationDays,
    required this.endsAt,
    required this.endedAt,
    required this.fineAmount,
    required this.paidAt,
  });

  final String loanId;
  final String uid;
  final String bookTitle;
  final String reason;
  final DateTime? startedAt;
  final int durationDays;
  final DateTime? endsAt;
  final DateTime? endedAt;
  final int fineAmount;
  final DateTime? paidAt;

  bool get hasUnpaidFine => fineAmount > 0 && paidAt == null;

  /// Status untuk ditampilkan pada Riwayat, bukan pengganti pemeriksaan
  /// hak peminjaman pada LoanRepository.
  bool isActiveAt(DateTime now) {
    if (endedAt != null) return false;
    if (endsAt == null) return true; // Suspend tanpa durasi (mis. terlambat).
    return now.isBefore(endsAt!) || hasUnpaidFine;
  }

  factory SuspendHistoryRecord.fromData(
      String loanId,
      Map<String, dynamic> data,
      ) =>
      SuspendHistoryRecord(
        loanId: loanId,
        uid: data['uid'] as String? ?? '',
        bookTitle: data['bookTitle'] as String? ?? 'Buku tidak diketahui',
        reason: data['reason'] as String? ?? 'Pelanggaran perpustakaan',
        startedAt: (data['suspendStartedAt'] as Timestamp?)?.toDate(),
        durationDays: (data['suspendDays'] as num?)?.toInt() ?? 0,
        endsAt: (data['suspendUntil'] as Timestamp?)?.toDate(),
        endedAt: (data['suspendEndedAt'] as Timestamp?)?.toDate(),
        fineAmount: (data['fineAmount'] as num?)?.toInt() ?? 0,
        paidAt: (data['paidAt'] as Timestamp?)?.toDate(),
      );
}

/// Aturan durasi: ringan 3 hari, berat 14 hari, hilang 21 hari.
/// Keterlambatan tidak diberi durasi tetap di sini (0 = sampai admin mencabut).
int suspendDaysForReason(String reason) {
  final text = reason.toLowerCase();
  if (text.contains('hilang')) return 21;
  if (text.contains('rusak berat')) return 14;
  if (text.contains('rusak ringan')) return 3;
  return 0;
}

class ViolationRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _checks =>
      _db.collection('pelanggaran');

  /// API lama: digunakan dashboard/admin untuk semua denda.
  Stream<Map<String, ViolationVerification>> watch() {
    return _checks.snapshots().map((snapshot) => {
      for (final doc in snapshot.docs)
        doc.id: ViolationVerification.fromData(doc.data()),
    });
  }

  /// API lama: digunakan riwayat mahasiswa untuk nominal/status denda.
  Stream<ViolationVerification?> watchForLoan(String loanId) =>
      _checks.doc(loanId).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : ViolationVerification.fromData(data);
      });

  /// API baru: mendukung tab Riwayat > Suspend berdasarkan akun mahasiswa.
  Stream<List<SuspendHistoryRecord>> watchSuspendHistory(String uid) =>
      _checks.where('uid', isEqualTo: uid).snapshots().map((snapshot) {
        final records = snapshot.docs
            .where((doc) => doc.data()['suspendStartedAt'] != null)
            .map((doc) => SuspendHistoryRecord.fromData(doc.id, doc.data()))
            .toList();
        records.sort((a, b) => (b.startedAt ?? DateTime(1970))
            .compareTo(a.startedAt ?? DateTime(1970)));
        return records;
      });

  /// API baru: dipanggil oleh tombol Suspend / Cabut Suspend di admin.
  /// Menulis status akun dan catatan riwayat dalam satu transaksi.
  Future<void> setSuspended({
    required String loanId,
    required String uid,
    required String bookTitle,
    required String reason,
    required bool suspended,
    int extraDays = 0,
  }) async {
    if (extraDays < 0) {
      throw StateError('Tambahan hari suspend tidak boleh negatif.');
    }
    final doc = _checks.doc(loanId);
    final profile = _db.collection('pengguna').doc(uid);
    final now = DateTime.now();

    await _db.runTransaction((tx) async {
      final check = await tx.get(doc);
      final user = await tx.get(profile);
      if (!check.exists) {
        throw StateError('Pelanggaran harus diverifikasi admin terlebih dahulu.');
      }
      if (!user.exists) {
        throw StateError('Profil mahasiswa tidak ditemukan.');
      }

      if (suspended) {
        final days = suspendDaysForReason(reason) + extraDays;
        final data = <String, dynamic>{
          'uid': uid,
          'bookTitle': bookTitle,
          'reason': reason,
          'suspendStartedAt': Timestamp.fromDate(now),
          'suspendDays': days,
          'suspendEndedAt': FieldValue.delete(),
          'suspendUntil': days == 0
              ? FieldValue.delete()
              : Timestamp.fromDate(now.add(Duration(days: days))),
        };
        tx.update(doc, data);
      } else if (check.data()?['suspendStartedAt'] != null) {
        tx.update(doc, {'suspendEndedAt': FieldValue.serverTimestamp()});
      }
      tx.update(profile, {'suspended': suspended});
    });
  }

  /// API lama: konfirmasi pembayaran tunai oleh admin.
  Future<void> markPaid(String loanId, int expectedAmount) async {
    final doc = _checks.doc(loanId);
    await _db.runTransaction((transaction) async {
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

  /// API lama: verifikasi pelanggaran dan nominal denda.
  Future<void> verify(String loanId, int fineAmount) async {
    final doc = _checks.doc(loanId);
    await _db.runTransaction((transaction) async {
      final current = await transaction.get(doc);
      if (current.exists) {
        if (current.data()?['paidAt'] != null) {
          throw StateError('Nominal denda yang sudah lunas tidak dapat diubah.');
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
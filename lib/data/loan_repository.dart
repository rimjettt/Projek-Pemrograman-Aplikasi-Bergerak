import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book.dart';

const initialBookConditions = ['Baik', 'Rusak ringan', 'Rusak berat'];
const maxLoanPhotoBytes = 500 * 1024;

enum LoanStatus {
  pending('Menunggu persetujuan'),
  approved('Disetujui'),
  rejected('Ditolak'),
  cancelled('Dibatalkan'),
  returning('Menunggu verifikasi pengembalian'),
  returned('Dikembalikan');

  const LoanStatus(this.label);
  final String label;
}

class LoanRecord {
  LoanRecord(this.id, this.data);

  final String id;
  final Map<String, dynamic> data;

  String get uid => data['uid'] as String;
  String get bookId => data['bookId'] as String;
  String get title => data['title'] as String;
  String get borrower => data['borrower'] as String;
  String get initialCondition => data['initialCondition'] as String;
  LoanStatus get status => LoanStatus.values.byName(data['status'] as String);
  DateTime get requestedDate => (data['requestedDate'] as Timestamp).toDate();
  DateTime? get dueDate => (data['dueDate'] as Timestamp?)?.toDate();
  DateTime get updatedAt =>
      (data['updatedAt'] as Timestamp?)?.toDate() ?? requestedDate;
  DateTime? get returnedAt =>
      (data['returnRequestedAt'] as Timestamp?)?.toDate();
  String? get returnCondition => data['returnCondition'] as String?;
  String get returnNotes => data['returnNotes'] as String? ?? '';
  Blob? get initialPhoto => data['initialPhoto'] as Blob?;
  Blob? get returnPhoto => data['returnPhoto'] as Blob?;
  String? violationAt(DateTime now) {
    final due = dueDate;
    if (due == null) return null;
    final end = DateTime(due.year, due.month, due.day + 1);
    final returned = returnedAt;
    final labels = <String>[];
    if ((returned ?? now).compareTo(end) >= 0) {
      labels.add(returned == null
          ? 'Buku belum dikembalikan'
          : 'Terlambat mengembalikan');
    }
    if (status == LoanStatus.returned &&
        returnCondition != null &&
        _conditionSeverity(returnCondition!) >
            _conditionSeverity(initialCondition)) {
      labels.add(returnCondition ?? 'Kondisi perlu diperiksa');
    }
    return labels.isEmpty ? null : labels.join(', ');
  }

  int _conditionSeverity(String condition) =>
      switch (condition.trim().toLowerCase()) {
        'rusak ringan' => 1,
        'rusak berat' || 'perlu perbaikan' => 2,
        'hilang' => 3,
        _ => 0,
      };

  bool get active => const {
        LoanStatus.pending,
        LoanStatus.approved,
        LoanStatus.returning,
      }.contains(status);
}

class LoanRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _loans =>
      _db.collection('peminjaman');

  // Dengarkan perubahan Firestore dan batasi hasil ke akun terkait jika UID diisi.
  Stream<List<LoanRecord>> watch({String? uid}) {
    final query = uid == null ? _loans : _loans.where('uid', isEqualTo: uid);
    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => LoanRecord(doc.id, doc.data())).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    });
  }

  DocumentReference<Map<String, dynamic>> _lock(String uid, String bookId) =>
      _db.collection('pinjamanAktif').doc('${uid}_$bookId');

  // Simpan pengajuan dan penanda pinjaman aktif dalam satu transaksi.
  Future<void> request(Book book, String borrower, DateTime date) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final loan = _loans.doc();
    final lock = _lock(uid, book.id);
    await _db.runTransaction((tx) async {
      final profile = await tx.get(_db.collection('pengguna').doc(uid));
      if (profile.data()?['suspended'] == true) {
        throw StateError(
            'Peminjaman baru ditangguhkan. Hubungi petugas perpustakaan.');
      }
      final existing = await tx.get(lock);
      if (existing.exists) throw StateError('Buku ini sudah diajukan.');
      final catalog = await tx.get(_db.collection('buku').doc(book.id));
      final data = catalog.data();
      if (data == null || (data['stock'] as int) < 1) {
        throw StateError('Stok buku sedang habis atau buku sudah dihapus.');
      }
      tx.set(loan, {
        'uid': uid,
        'bookId': book.id,
        'title': data['title'],
        'borrower': borrower,
        'initialCondition': data['condition'] ?? 'Baik',
        'status': LoanStatus.pending.name,
        'requestedDate': Timestamp.fromDate(date),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(lock, {'uid': uid, 'bookId': book.id, 'loanId': loan.id});
    });
  }

  // Validasi perubahan status sebelum memperbarui pinjaman dalam transaksi.
  Future<void> change(
    String id,
    LoanStatus next, {
    String? condition,
    String notes = '',
    Blob? photo,
  }) async {
    final ref = _loans.doc(id);
    await _db.runTransaction((tx) async {
      final current = await tx.get(ref);
      if (!current.exists) throw StateError('Pengajuan sudah tidak tersedia.');
      final loan = LoanRecord(id, current.data()!);
      final expected = switch (next) {
        LoanStatus.approved ||
        LoanStatus.rejected ||
        LoanStatus.cancelled =>
          LoanStatus.pending,
        LoanStatus.returning => LoanStatus.approved,
        LoanStatus.returned => LoanStatus.returning,
        LoanStatus.pending => throw StateError('Status pengajuan tidak valid.'),
      };
      if (loan.status != expected) {
        throw StateError(
            'Status pengajuan sudah berubah. Periksa daftar lagi.');
      }
      final changes = <String, dynamic>{
        'status': next.name,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (next == LoanStatus.approved || next == LoanStatus.returned) {
        final book = _db.collection('buku').doc(loan.bookId);
        final data = (await tx.get(book)).data();
        if (data == null) throw StateError('Buku tidak tersedia di katalog.');
        final stock = data['stock'] as int;
        final activeLoans = data['activeLoans'] as int? ?? 0;
        if (next == LoanStatus.approved) {
          if (!initialBookConditions.contains(condition) ||
              photo == null ||
              photo.bytes.isEmpty ||
              photo.bytes.length > maxLoanPhotoBytes) {
            throw StateError(
                'Isi kondisi awal dan pilih foto maksimal 500 KB.');
          }
          changes['initialCondition'] = condition;
          changes['initialPhoto'] = photo;
          if (stock < 1) throw StateError('Stok buku sedang habis.');
          tx.update(book, {'stock': stock - 1, 'activeLoans': activeLoans + 1});
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final start =
              loan.requestedDate.isAfter(today) ? loan.requestedDate : today;
          changes['dueDate'] = Timestamp.fromDate(
            DateTime(start.year, start.month, start.day + 7),
          );
        } else {
          tx.update(book, {
            'stock': stock + (loan.returnCondition == 'Baik' ? 1 : 0),
            'activeLoans': activeLoans - 1,
          });
        }
      }
      if (next == LoanStatus.returning) {
        changes.addAll({
          'returnCondition': condition,
          'returnNotes': notes,
          'returnPhoto': photo,
          'returnRequestedAt': FieldValue.serverTimestamp(),
        });
      }
      // Simpan status yang akan diterima oleh listener Firestore.
      tx.update(ref, changes);
      if (const {LoanStatus.cancelled, LoanStatus.rejected, LoanStatus.returned}
          .contains(next)) {
        tx.delete(_lock(loan.uid, loan.bookId));
      }
    });
  }
}

String loanDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String loanError(Object error) => error is StateError
    ? error.message.toString()
    : 'Gagal menyimpan perubahan. Periksa koneksi dan izin Firestore.';

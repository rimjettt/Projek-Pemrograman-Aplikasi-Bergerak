import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_colors.dart';
import '../../models/book.dart';
import '../../models/loan_history.dart';
import '../../data/violation_repository.dart';
import '../../widgets/book_cover.dart';

class HistoryPage extends StatelessWidget {
  final List<LoanHistory> histories;
  final List<Book> catalog;

  const HistoryPage({
    super.key,
    required this.histories,
    this.catalog = const [],
  });

  bool _isReturn(LoanHistory item) =>
      item.activity.toLowerCase().contains('pengembalian');

  @override
  Widget build(BuildContext context) {
    final borrow = histories.where((entry) => !_isReturn(entry)).toList();
    final returning = histories.where(_isReturn).toList();
    return DefaultTabController(
      length: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Text('Riwayat',
                style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: navy)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: pale,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                isScrollable: false,
                labelPadding: EdgeInsets.zero,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: navy,
                unselectedLabelColor: Colors.black54,
                labelStyle: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.bold),
                unselectedLabelStyle: const TextStyle(fontSize: 10.5),
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                ),
                tabs: const [
                  Tab(text: 'Semua'),
                  Tab(text: 'Peminjaman'),
                  Tab(text: 'Pengembalian'),
                  Tab(text: 'Suspend'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              children: [
                _HistoryList(
                    histories: histories,
                    catalog: catalog,
                    emptyMessage: 'Belum ada riwayat aktivitas.'),
                _HistoryList(
                    histories: borrow,
                    catalog: catalog,
                    emptyMessage: 'Belum ada riwayat peminjaman.'),
                _HistoryList(
                    histories: returning,
                    catalog: catalog,
                    emptyMessage: 'Belum ada riwayat pengembalian.'),
                const _SuspendHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<LoanHistory> histories;
  final List<Book> catalog;
  final String emptyMessage;

  const _HistoryList({
    required this.histories,
    required this.catalog,
    required this.emptyMessage,
  });

  Book _book(LoanHistory entry) {
    for (final book in catalog) {
      if (book.id == entry.book.id) return book;
    }
    return entry.book;
  }

  String _displayStatus(String status) {
    switch (status.toLowerCase()) {
      case 'menunggu persetujuan':
        return 'Diajukan';
      case 'menunggu verifikasi pengembalian':
        return 'Dalam Pemeriksaan';
      case 'dikembalikan':
        return 'Selesai';
      default:
        return status;
    }
  }

  String _activityLabel(LoanHistory entry) {
    final activity = entry.activity.toLowerCase();
    final status = entry.status.toLowerCase();
    if (activity.contains('pembatalan')) return 'Pembatalan peminjaman';
    if (activity.contains('pengembalian')) return 'Pengembalian buku';
    if (status.contains('ditolak')) return 'Pengajuan peminjaman ditolak';
    if (status.contains('menunggu')) return 'Pengajuan peminjaman';
    if (status.contains('disetujui')) return 'Peminjaman disetujui';
    return entry.activity;
  }

  bool _isRedundantMessage(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final generatedStart = normalized.startsWith('pengajuan peminjaman buku ') ||
        normalized.startsWith('pengajuan pengembalian buku ') ||
        normalized.startsWith('pembatalan peminjaman buku ') ||
        normalized.startsWith('pengembalian buku ');
    final generatedEnd = normalized.contains('telah dikirim') ||
        normalized.contains('telah dibatalkan') ||
        normalized.contains('telah diajukan');
    return generatedStart && generatedEnd;
  }

  Color _statusColor(String label) {
    switch (label) {
      case 'Ditolak':
      case 'Dibatalkan':
      case 'Aktif':
        return const Color(0xFFAD3B39);
      case 'Disetujui':
      case 'Selesai':
        return navy;
      case 'Dalam Pemeriksaan':
        return const Color(0xFF466B96);
      default:
        return const Color(0xFF9F763E);
    }
  }

  Widget _badge(String label) {
    final color = _statusColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11, color: Colors.black54)),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );

  void _openDetail(BuildContext context, LoanHistory entry) {
    final book = _book(entry);
    final status = _displayStatus(entry.status);
    final isReturn =
    entry.activity.toLowerCase().contains('pengembalian');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Detail Riwayat'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCover(book: book, width: 60, height: 82),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(book.title,
                              style: const TextStyle(
                                color: navy,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              )),
                          const SizedBox(height: 4),
                          Text(book.author.isEmpty
                              ? 'Penulis tidak tersedia'
                              : book.author,
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailRow('Aktivitas', _activityLabel(entry)),
                _detailRow('Status', status),
                _detailRow('Tanggal', entry.date),
                if (isReturn && entry.condition != null &&
                    entry.condition!.trim().isNotEmpty)
                  _detailRow('Kondisi saat dikembalikan', entry.condition!),
                if (entry.notes != null &&
                    !_isRedundantMessage(entry.notes!) &&
                    entry.notes!.trim().toLowerCase() !=
                        entry.activity.trim().toLowerCase() &&
                    entry.notes!.trim().toLowerCase() !=
                        status.trim().toLowerCase())
                  _detailRow(
                      status == 'Ditolak'
                          ? 'Alasan penolakan'
                          : isReturn
                          ? 'Catatan kondisi buku'
                          : 'Catatan petugas',
                      entry.notes!.trim()),
                if (entry.photoPath != null &&
                    entry.photoPath!.trim().isNotEmpty)
                  _detailRow('Bukti foto', entry.photoPath!),
                if (entry.fineLoanId != null)
                  _FineStatus(
                    loanId: entry.fineLoanId!,
                    reason: entry.fineReason,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (histories.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(emptyMessage, textAlign: TextAlign.center),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: histories.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = histories[index];
        final isReturn =
        entry.activity.toLowerCase().contains('pengembalian');
        final isCancelled =
        entry.activity.toLowerCase().contains('pembatalan');
        final status = _displayStatus(entry.status);
        final book = _book(entry);

        return Card(
          margin: EdgeInsets.zero,
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _openDetail(context, entry),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: pale,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isReturn
                          ? Icons.assignment_return_outlined
                          : isCancelled
                          ? Icons.cancel_outlined
                          : Icons.menu_book_outlined,
                      color: navy,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_activityLabel(entry),
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: navy)),
                        const SizedBox(height: 4),
                        Text(book.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 7),
                        _badge(status),
                        const SizedBox(height: 6),
                        Text(entry.date,
                            style: const TextStyle(
                                fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      size: 20, color: Colors.black45),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FineStatus extends StatefulWidget {
  const _FineStatus({super.key, required this.loanId, required this.reason});

  final String loanId;
  final String? reason;

  @override
  State<_FineStatus> createState() => _FineStatusState();
}

class _FineStatusState extends State<_FineStatus> {
  late final _verification = ViolationRepository().watchForLoan(widget.loanId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ViolationVerification?>(
      stream: _verification,
      builder: (context, snapshot) {
        final fine = snapshot.data;
        final amount = fine?.fineAmount ?? 0;
        if (amount <= 0) return const SizedBox.shrink();
        final paid = fine!.paidAt != null;
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'Denda ${formatRupiah(amount)} · ${paid ? 'Lunas' : 'Belum dibayar'}',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: paid ? navy : Colors.red.shade700)),
              Text(widget.reason ?? 'Pelanggaran peminjaman'),
              if (!paid) const Text('Bayar tunai ke petugas perpustakaan.'),
            ],
          ),
        );
      },
    );
  }
}

class _SuspendHistoryTab extends StatelessWidget {
  const _SuspendHistoryTab();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Center(child: Text('Silakan masuk kembali untuk melihat riwayat suspend.'));
    }
    return StreamBuilder<List<SuspendHistoryRecord>>(
      stream: ViolationRepository().watchSuspendHistory(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Gagal memuat riwayat suspend. Periksa koneksi atau izin Firestore.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final records = snapshot.data!;
        if (records.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.verified_user_outlined, color: accent, size: 36),
                      SizedBox(height: 10),
                      Text('Belum ada riwayat suspend.', textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: records.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final record = records[index];
            final status = _suspendStatus(record);
            return Card(
              color: Colors.white,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.block_outlined, color: Colors.redAccent),
                title: Text(record.bookTitle, style: const TextStyle(fontWeight: FontWeight.w700, color: navy)),
                subtitle: Text('${record.reason}\nStatus: $status', maxLines: 3, overflow: TextOverflow.ellipsis),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Detail Riwayat Suspend'),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _suspendInfo('Buku', record.bookTitle),
                          _suspendInfo('Alasan', record.reason),
                          _suspendInfo('Status', status),
                          _suspendInfo('Mulai suspend', _suspendDate(record.startedAt)),
                          _suspendInfo('Durasi', record.durationDays == 0 ? 'Tidak ditentukan' : '${record.durationDays} hari'),
                          _suspendInfo('Akhir masa suspend', _suspendDate(record.endsAt)),
                          _suspendInfo('Tanggal dicabut admin', _suspendDate(record.endedAt)),
                          _suspendInfo('Denda', formatRupiah(record.fineAmount)),
                          _suspendInfo('Pembayaran', record.fineAmount <= 0 ? 'Tidak ada tagihan' : (record.paidAt == null ? 'Belum lunas' : 'Lunas')),
                          if (record.fineAmount > 0 && record.paidAt == null)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text('Pembayaran dilakukan tunai kepada petugas perpustakaan.'),
                            ),
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

Widget _suspendInfo(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      const SizedBox(height: 2),
      Text(value),
    ],
  ),
);

String _suspendDate(DateTime? date) => date == null
    ? '—'
    : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _suspendStatus(SuspendHistoryRecord record) {
  if (record.endedAt != null) return 'Dicabut admin';
  if (record.endsAt != null && !DateTime.now().isBefore(record.endsAt!)) {
    return 'Masa selesai, menunggu pencabutan admin';
  }
  return 'Aktif';
}

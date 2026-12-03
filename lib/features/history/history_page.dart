import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_colors.dart';
import '../../models/loan_history.dart';
import '../../data/violation_repository.dart';

/// Menu Riwayat tetap satu di bottom navigation.
/// Di dalamnya terdapat filter: Semua, Peminjaman, Pengembalian, dan Suspend.
class HistoryPage extends StatelessWidget {
  final List<LoanHistory> histories;

  const HistoryPage({
    super.key,
    required this.histories,
  });

  bool _isReturnActivity(LoanHistory history) {
    return history.activity.toLowerCase().contains('pengembalian');
  }

  @override
  Widget build(BuildContext context) {
    // Data dari LibraryHome sudah diurutkan terbaru lebih dulu.
    final borrowing =
    histories.where((history) => !_isReturnActivity(history)).toList();
    final returning = histories.where(_isReturnActivity).toList();

    return DefaultTabController(
      length: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Text(
              'Riwayat',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: pale,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                isScrollable: false,
                labelColor: navy,
                unselectedLabelColor: Colors.black54,
                labelStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(fontSize: 10),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                labelPadding: EdgeInsets.zero,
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
                  emptyMessage: 'Belum ada riwayat aktivitas.',
                ),
                _HistoryList(
                  histories: borrowing,
                  emptyMessage: 'Belum ada riwayat peminjaman.',
                ),
                _HistoryList(
                  histories: returning,
                  emptyMessage: 'Belum ada riwayat pengembalian.',
                ),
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
  final String emptyMessage;

  const _HistoryList({
    required this.histories,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    if (histories.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.history, color: accent, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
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
        final history = histories[index];
        final isReturn =
        history.activity.toLowerCase().contains('pengembalian');
        final isCanceled =
        history.activity.toLowerCase().contains('pembatalan');
        final icon = isReturn
            ? Icons.assignment_return_outlined
            : isCanceled
            ? Icons.cancel_outlined
            : Icons.menu_book_outlined;

        final status = history.status.toLowerCase();
        final Color statusColor;
        if (status.contains('ditolak') || status.contains('dibatalkan')) {
          statusColor = Colors.red.shade700;
        } else if (status.contains('selesai') ||
            status.contains('disetujui') ||
            status.contains('dikembalikan')) {
          statusColor = navy;
        } else {
          statusColor = accent;
        }

        return Card(
          margin: EdgeInsets.zero,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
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
                  child: Icon(icon, color: navy, size: 23),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        history.book.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        history.activity,
                        style: const TextStyle(
                          fontSize: 12,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Status: ${history.status}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        history.date,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      if (history.fineLoanId case final loanId?)
                        _FineStatus(
                            key: ValueKey(loanId),
                            loanId: loanId,
                            reason: history.fineReason),
                      if (history.condition != null) ...[
                        const SizedBox(height: 6),
                        Text(
                            'Kondisi buku saat dikembalikan: ${history.condition}',
                            style: const TextStyle(fontSize: 12, color: navy)),
                      ],
                      if (history.notes != null &&
                          history.notes!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text('Keterangan: ${history.notes}',
                            style: const TextStyle(fontSize: 12)),
                      ],
                      if (history.photoPath != null &&
                          history.photoPath!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                            'Foto terlampir: ${history.photoPath!.split('/').last}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                      ],
                    ],
                  ),
                ),
              ],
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


/// Riwayat suspend diambil langsung dari koleksi pelanggaran Firestore.
/// Tidak memakai LocalLibraryStore maupun model dari ZIP lain.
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

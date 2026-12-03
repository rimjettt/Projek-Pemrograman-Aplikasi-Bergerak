import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/book.dart';
import '../../models/loan.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/loan_evidence_photo.dart';

class LoansPage extends StatelessWidget {
  final List<Loan> loans;
  final List<Book> catalog;
  final ValueChanged<Loan> onCancelLoan;
  final ValueChanged<Loan> onReturnRequest;

  const LoansPage({
    super.key,
    required this.loans,
    this.catalog = const [],
    required this.onCancelLoan,
    required this.onReturnRequest,
  });

  Book _book(Loan loan) {
    for (final book in catalog) {
      if (book.id == loan.book.id) return book;
    }
    return loan.book;
  }

  String _status(Loan loan) {
    if (loan.returnStatus != null) {
      return loan.returnStatus == 'Menunggu verifikasi pengembalian'
          ? 'Dalam Pemeriksaan'
          : loan.returnStatus!;
    }
    switch (loan.status) {
      case 'Menunggu persetujuan':
        return 'Diajukan';
      case 'Disetujui':
        return 'Disetujui';
      case 'Dikembalikan':
        return 'Selesai';
      default:
        return loan.status;
    }
  }

  Color _statusColor(String status) {
    if (status == 'Ditolak' || status == 'Dibatalkan') {
      return const Color(0xFFAA3333);
    }
    if (status == 'Disetujui' || status == 'Selesai') return navy;
    if (status == 'Dalam Pemeriksaan') return const Color(0xFF466B96);
    return const Color(0xFF9F763E);
  }

  Widget _statusBadge(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _infoLine(String caption, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption,
            style: const TextStyle(fontSize: 11, color: Colors.black54)),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );

  void _showDetail(BuildContext context, Loan loan) {
    final book = _book(loan);
    final due = loan.dueDate.trim();
    final hasDue = due.isNotEmpty &&
        !due.toLowerCase().startsWith('ditetapkan') &&
        !due.toLowerCase().startsWith('belum');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Detail Peminjaman'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCover(book: book, width: 60, height: 84),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(book.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: navy,
                                  fontSize: 14)),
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
                const SizedBox(height: 16),
                _infoLine('Status', _status(loan)),
                if (loan.applicationDate.trim().isNotEmpty)
                  _infoLine('Tanggal pengajuan', loan.applicationDate),
                if (loan.borrowDate.trim().isNotEmpty)
                  _infoLine('Rencana pengambilan', loan.borrowDate),
                if (hasDue) ...[
                  _infoLine('Batas pengembalian', due),
                  _infoLine('Masa peminjaman', '7 hari'),
                ],
                if (loan.returnStatus != null)
                  _infoLine('Status pengembalian', loan.returnStatus!),
                if (loan.initialCondition.trim().isNotEmpty &&
                    (loan.status == 'Disetujui' ||
                        loan.returnStatus != null)) ...[
                  _infoLine('Kondisi awal buku', loan.initialCondition),
                  if (loan.initialPhoto != null) ...[
                    const Text('Foto kondisi awal',
                        style: TextStyle(fontSize: 12,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    LoanEvidencePhoto(bytes: loan.initialPhoto),
                  ],
                ],
                if (loan.returnCondition != null &&
                    loan.returnCondition!.trim().isNotEmpty)
                  _infoLine('Kondisi saat pengembalian', loan.returnCondition!),
                if (loan.returnNotes.trim().isNotEmpty)
                  _infoLine('Catatan pengembalian', loan.returnNotes),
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

  Widget _cardDate(String label, String date) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label,
          style: const TextStyle(fontSize: 11, color: Colors.black54)),
      const SizedBox(height: 2),
      Text(date,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: navy)),
    ],
  );

  Widget _loanCard(BuildContext context, Loan loan) {
    final book = _book(loan);
    final status = _status(loan);
    final canCancel =
        loan.status == 'Menunggu persetujuan' && loan.returnStatus == null;
    final canReturn =
        loan.status == 'Disetujui' && loan.returnStatus == null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(book: book, width: 60, height: 84),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14,
                              fontWeight: FontWeight.w700, color: navy)),
                      const SizedBox(height: 4),
                      Text(book.author.isEmpty ? 'Penulis tidak tersedia' : book.author,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                      const SizedBox(height: 8),
                      _statusBadge(status),
                    ],
                  ),
                ),
              ],
            ),

            if (loan.applicationDate.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              _cardDate('Tanggal pengajuan', loan.applicationDate),
            ],
            if (loan.borrowDate.trim().isNotEmpty) ...[
              const SizedBox(height: 7),
              _cardDate('Rencana pengambilan', loan.borrowDate),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => _showDetail(context, loan),
                  icon: const Icon(Icons.info_outline, size: 17),
                  label: const Text('Lihat Detail'),
                ),
                if (canCancel)
                  OutlinedButton(
                    onPressed: () => onCancelLoan(loan),
                    child: const Text('Batalkan Pengajuan'),
                  ),
                if (canReturn)
                  FilledButton.icon(
                    onPressed: () => onReturnRequest(loan),
                    icon: const Icon(Icons.assignment_return_outlined, size: 17),
                    label: const Text('Ajukan Pengembalian'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Pinjaman',
            style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 14),
        if (loans.isEmpty)
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada pengajuan atau buku yang sedang dipinjam.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        for (final loan in loans) _loanCard(context, loan),
      ],
    );
  }
}

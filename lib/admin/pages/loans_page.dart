import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/loan_repository.dart';
import '../../widgets/loan_evidence_photo.dart';
import '../core/constants/app_colors.dart';
import '../widgets/admin_data_table.dart';
import '../widgets/admin_page_frame.dart';
import '../widgets/admin_section_card.dart';

class LoansPage extends StatefulWidget {
  const LoansPage({super.key});

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  final _repository = LoanRepository();
  late final _records = _repository.watch();
  final _busy = <String>{};

  Future<void> _change(LoanRecord loan, LoanStatus next) async {
    if (_busy.contains(loan.id)) return;
    setState(() => _busy.add(loan.id));
    try {
      await _repository.change(loan.id, next);
      if (mounted) _showMessage(next.label);
    } catch (error) {
      if (mounted) _showMessage(loanError(error));
    } finally {
      if (mounted) setState(() => _busy.remove(loan.id));
    }
  }

  Future<void> _approve(LoanRecord loan) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ApproveLoanDialog(
        loan: loan,
        onApprove: (condition, photo) => _repository.change(
          loan.id,
          LoanStatus.approved,
          condition: condition,
          photo: Blob(photo),
        ),
      ),
    );
    if (saved == true && mounted) _showMessage(LoanStatus.approved.label);
  }

  void _viewReturn(LoanRecord loan) {
    final photo = loan.returnPhoto;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loan.title),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Kondisi buku: ${loan.returnCondition ?? '-'}'),
                if (loan.returnNotes.isNotEmpty) Text(loan.returnNotes),
                LoanEvidencePhoto(bytes: photo?.bytes),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup')),
          if (loan.status == LoanStatus.returning)
            FilledButton(
              onPressed: _busy.contains(loan.id)
                  ? null
                  : () {
                      Navigator.pop(context);
                      _change(loan, LoanStatus.returned);
                    },
              child: const Text('Verifikasi Pengembalian'),
            ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LoanRecord>>(
      stream: _records,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Text(
                  'Data peminjaman gagal dimuat. Periksa izin Firestore.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _buildTabs(context, snapshot.data!);
      },
    );
  }

  Widget _buildTabs(BuildContext context, List<LoanRecord> records) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageFrame(
            verticalPadding: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Peminjaman',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Kelola pengajuan peminjaman dan pengembalian buku.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: AppColors.navy,
                    unselectedLabelColor: AppColors.textSecondary,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                    indicatorColor: AppColors.accent,
                    indicatorWeight: 3,
                    dividerColor: Colors.transparent,
                    tabs: const [
                      Tab(text: 'Peminjaman Buku'),
                      Tab(text: 'Pengembalian Buku'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AdminPageFrame(
              verticalPadding: 0,
              child: TabBarView(
                children: [
                  _RequestList(
                    title: 'Pengajuan Peminjaman',
                    description:
                        'Tinjau dan proses permintaan peminjaman buku mahasiswa.',
                    minWidth: 1200,
                    columnSpacing: 12,
                    columns: const [
                      DataColumn(
                        label: AdminTableHeading(
                          'NAMA MAHASISWA',
                          width: 150,
                        ),
                      ),
                      DataColumn(
                        label: AdminTableHeading('JUDUL BUKU', width: 140),
                      ),
                      DataColumn(
                        label: AdminTableHeading(
                          'TANGGAL PENGAJUAN',
                          width: 160,
                        ),
                      ),
                      DataColumn(
                        label: AdminTableHeading(
                          'TANGGAL JATUH TEMPO',
                          width: 160,
                        ),
                      ),
                      DataColumn(
                          label: AdminTableHeading('STATUS', width: 120)),
                      DataColumn(label: AdminTableHeading('AKSI', width: 150)),
                    ],
                    rows: [
                      for (final loan in records)
                        _RequestRow(
                          cells: [
                            loan.borrower,
                            loan.title,
                            loanDate(loan.requestedDate),
                            loan.dueDate == null
                                ? '-'
                                : loanDate(loan.dueDate!),
                          ],
                          status: loan.status,
                          actions: loan.status == LoanStatus.pending &&
                                  !_busy.contains(loan.id)
                              ? Wrap(
                                  spacing: 8,
                                  children: [
                                    _ActionButton(
                                      label: 'Setujui',
                                      icon: Icons.check_rounded,
                                      isPrimary: true,
                                      onPressed: () => _approve(loan),
                                    ),
                                    _ActionButton(
                                      label: 'Tolak',
                                      icon: Icons.close_rounded,
                                      isPrimary: false,
                                      onPressed: () =>
                                          _change(loan, LoanStatus.rejected),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                    ],
                  ),
                  _RequestList(
                    title: 'Pengajuan Pengembalian',
                    description:
                        'Periksa kondisi buku dan verifikasi pengajuan pengembalian.',
                    minWidth: 1240,
                    columnSpacing: 12,
                    columns: const [
                      DataColumn(
                        label: AdminTableHeading(
                          'NAMA MAHASISWA',
                          width: 150,
                        ),
                      ),
                      DataColumn(
                        label: AdminTableHeading('JUDUL BUKU', width: 140),
                      ),
                      DataColumn(
                        label: AdminTableHeading(
                          'TANGGAL PENGAJUAN',
                          width: 160,
                        ),
                      ),
                      DataColumn(
                        label: AdminTableHeading('KONDISI BUKU', width: 150),
                      ),
                      DataColumn(
                          label: AdminTableHeading('STATUS', width: 120)),
                      DataColumn(label: AdminTableHeading('AKSI', width: 180)),
                    ],
                    rows: [
                      for (final loan
                          in records.where((loan) => loan.returnedAt != null))
                        _RequestRow(
                          cells: [
                            loan.borrower,
                            loan.title,
                            loanDate(loan.returnedAt!),
                            loan.returnCondition ?? '-',
                          ],
                          status: loan.status,
                          actions: _ActionButton(
                            label: 'Periksa bukti',
                            icon: Icons.photo_outlined,
                            isPrimary: loan.status == LoanStatus.returning,
                            onPressed: () => _viewReturn(loan),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.title,
    required this.description,
    required this.minWidth,
    required this.columnSpacing,
    required this.columns,
    required this.rows,
  });

  final String title;
  final String description;
  final double minWidth;
  final double columnSpacing;
  final List<DataColumn> columns;
  final List<_RequestRow> rows;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AdminSectionCard(
        title: title,
        subtitle: description,
        child: AdminDataTable(
          minWidth: minWidth,
          rowHeight: 76,
          columnSpacing: columnSpacing,
          columns: columns,
          rows: [
            for (final row in rows)
              DataRow(
                cells: [
                  for (final cell in row.cells)
                    DataCell(
                      Text(
                        cell,
                        style: const TextStyle(color: AppColors.textPrimary),
                      ),
                    ),
                  DataCell(_StatusBadge(status: row.status)),
                  DataCell(
                    row.actions ??
                        const Text(
                          '—',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.pale,
          foregroundColor: AppColors.navy,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
        ),
      );
    }

    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF9A4438),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final LoanStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = switch (status) {
      LoanStatus.pending => (
          'Menunggu Persetujuan',
          AppColors.pale,
          const Color(0xFF8A642D),
        ),
      LoanStatus.approved => (
          'Disetujui',
          const Color(0xFFE7F1E9),
          AppColors.navy,
        ),
      LoanStatus.rejected || LoanStatus.cancelled => (
          status.label,
          const Color(0xFFF8E7E4),
          const Color(0xFF9A4438),
        ),
      LoanStatus.returning => (
          'Menunggu Verifikasi',
          AppColors.pale,
          const Color(0xFF8A642D),
        ),
      LoanStatus.returned => (
          'Terverifikasi',
          const Color(0xFFE7F1E9),
          AppColors.navy,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _RequestRow {
  const _RequestRow({
    required this.cells,
    required this.status,
    this.actions,
  });

  final List<String> cells;
  final LoanStatus status;
  final Widget? actions;
}

class _ApproveLoanDialog extends StatefulWidget {
  const _ApproveLoanDialog({required this.loan, required this.onApprove});

  final LoanRecord loan;
  final Future<void> Function(String, Uint8List) onApprove;

  @override
  State<_ApproveLoanDialog> createState() => _ApproveLoanDialogState();
}

class _ApproveLoanDialogState extends State<_ApproveLoanDialog> {
  String? _condition;
  Uint8List? _photo;
  String? _error;
  bool _picking = false;
  bool _saving = false;

  Future<void> _pickPhoto() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 75,
      );
      if (image == null || !mounted) return;
      final photo = await image.readAsBytes();
      if (!mounted) return;
      if (photo.isEmpty || photo.length > maxLoanPhotoBytes) {
        setState(() => _error = 'Pilih foto dengan ukuran maksimal 500 KB.');
        return;
      }
      setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _error = 'Foto gagal dibuka. Coba lagi.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    final condition = _condition;
    final photo = _photo;
    if (_saving || _picking || condition == null || photo == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onApprove(condition, photo);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = loanError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Catat Kondisi Awal Buku'),
        content: SizedBox(
          width: 430,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${widget.loan.title} · ${widget.loan.borrower}'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                      labelText: 'Kondisi saat diserahkan'),
                  items: [
                    for (final condition in initialBookConditions)
                      DropdownMenuItem(
                          value: condition, child: Text(condition)),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _condition = value),
                ),
                const SizedBox(height: 12),
                if (_photo != null) LoanEvidencePhoto(bytes: _photo),
                OutlinedButton.icon(
                  onPressed: _saving || _picking ? null : _pickPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                      _photo == null ? 'Pilih Foto Awal' : 'Ganti Foto Awal'),
                ),
                if (_error case final error?)
                  Text(error,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed:
                _saving || _picking || _condition == null || _photo == null
                    ? null
                    : _save,
            child: Text(_saving ? 'Menyimpan…' : 'Simpan dan Setujui'),
          ),
        ],
      ),
    );
  }
}

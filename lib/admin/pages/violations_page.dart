import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/loan_repository.dart';
import '../../data/violation_repository.dart';
import '../core/constants/app_colors.dart';
import '../widgets/admin_data_table.dart';
import '../widgets/admin_page_frame.dart';
import '../widgets/admin_page_header.dart';
import '../widgets/admin_section_card.dart';
import '../widgets/status_badge.dart';

class ViolationsPage extends StatefulWidget {
  const ViolationsPage({super.key});

  @override
  State<ViolationsPage> createState() => _ViolationsPageState();
}

class _ViolationsPageState extends State<ViolationsPage> {
  final _db = FirebaseFirestore.instance;
  late final _loans = LoanRepository().watch();
  final _violations = ViolationRepository();
  late final _checks = _violations.watch();
  late final _profiles =
  _db.collection('pengguna').where('peran', isEqualTo: 'user').snapshots();

  Future<void> _verify(_ViolationRecord violation) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _VerifyViolationDialog(
        violation: violation,
        onSave: (amount) => _violations.verify(violation.loan.id, amount),
      ),
    );
    if (saved != true || !mounted) return;
    _showMessage(violation.verified
        ? 'Nominal denda diperbarui.'
        : 'Pelanggaran diverifikasi dan nominal denda disimpan.');
  }

  Future<void> _markPaid(_ViolationRecord violation) async {
    final amount = violation.verification!.fineAmount!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tandai Denda Lunas'),
        content: Text(
            'Konfirmasi pembayaran tunai ${formatRupiah(amount)} dari ${violation.loan.borrower}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tandai Lunas')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _violations.markPaid(violation.loan.id, amount);
      if (mounted) _showMessage('Pembayaran tunai tercatat. Denda lunas.');
    } catch (error) {
      if (mounted) _showMessage(loanError(error));
    }
  }

  Future<void> _toggleSuspend(_ViolationRecord violation) async {
    final suspended = !violation.suspended;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title:
        Text(suspended ? 'Tangguhkan peminjaman?' : 'Cabut penangguhan?'),
        content: Text(violation.loan.borrower),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Konfirmasi')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _violations.setSuspended(
        loanId: violation.loan.id,
        uid: violation.loan.uid,
        bookTitle: violation.loan.title,
        reason: violation.type,
        suspended: suspended,
      );
      if (mounted)
        _showMessage(suspended
            ? 'Peminjaman baru ditangguhkan.'
            : 'Penangguhan dicabut.');
    } catch (error) {
      if (mounted) _showMessage(loanError(error));
    }
  }

  List<_ViolationRecord> _findViolations(
      List<LoanRecord> loans,
      Map<String, ViolationVerification> verifications,
      Map<String, bool> suspended,
      ) {
    final now = DateTime.now();
    return [
      for (final loan in loans)
        if (loan.violationAt(now) != null)
          _ViolationRecord(
            loan: loan,
            type: loan.violationAt(now)!,
            verification: verifications[loan.id],
            suspended: suspended[loan.uid] ?? false,
          ),
    ];
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LoanRecord>>(
      stream: _loans,
      builder: (context, loans) => StreamBuilder(
        stream: _checks,
        builder: (context, checks) => StreamBuilder(
          stream: _profiles,
          builder: (context, profiles) {
            if (loans.hasError || checks.hasError || profiles.hasError) {
              return const Center(
                  child: Text('Data pelanggaran gagal dimuat.'));
            }
            if (!loans.hasData || !checks.hasData || !profiles.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _buildContent(_findViolations(
              loans.data!,
              checks.data!,
              {
                for (final doc in profiles.data!.docs)
                  doc.id: doc.data()['suspended'] == true
              },
            ));
          },
        ),
      ),
    );
  }

  Widget _buildContent(List<_ViolationRecord> violations) {
    return SingleChildScrollView(
      child: AdminPageFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AdminPageHeader(
              title: 'Pelanggaran',
              subtitle:
              'Tinjau pelanggaran perpustakaan dan kelola status suspend mahasiswa.',
            ),
            const SizedBox(height: 20),
            AdminSectionCard(
              title: 'Daftar Pelanggaran',
              subtitle: '${violations.length} catatan pelanggaran',
              child: violations.isEmpty
                  ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada pelanggaran.'))
                  : _buildViolationTable(violations),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViolationTable(List<_ViolationRecord> violations) {
    return AdminDataTable(
      minWidth: 1280,
      rowHeight: 108,
      columnSpacing: 12,
      columns: const [
        DataColumn(
          label: AdminTableHeading('NAMA MAHASISWA', width: 155),
        ),
        DataColumn(label: AdminTableHeading('BUKU', width: 120)),
        DataColumn(
          label: AdminTableHeading('JENIS PELANGGARAN', width: 165),
        ),
        DataColumn(label: AdminTableHeading('TANGGAL', width: 110)),
        DataColumn(
          label: AdminTableHeading('STATUS SUSPEND', width: 150),
        ),
        DataColumn(label: AdminTableHeading('AKSI', width: 190)),
      ],
      rows: [
        for (final violation in violations)
          DataRow(
            cells: [
              DataCell(
                Text(
                  violation.loan.borrower,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              DataCell(Text(violation.loan.title)),
              DataCell(Text(violation.type)),
              DataCell(Text(loanDate(
                  violation.loan.returnedAt ?? violation.loan.dueDate!))),
              DataCell(
                StatusBadge(
                  label: violation.suspended ? 'Ditangguhkan' : 'Aktif',
                ),
              ),
              DataCell(
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    if (violation.verified)
                      IconButton(
                        tooltip: violation.verification?.fineAmount == null
                            ? 'Isi nominal denda'
                            : 'Edit denda ${formatRupiah(violation.verification!.fineAmount!)}',
                        onPressed: violation.verification?.paidAt == null
                            ? () => _verify(violation)
                            : null,
                        icon: const Icon(Icons.verified, color: AppColors.navy),
                        visualDensity: VisualDensity.compact,
                      )
                    else
                      TextButton.icon(
                        onPressed: () => _verify(violation),
                        icon: const Icon(Icons.verified_outlined, size: 18),
                        label: const Text('Verifikasi'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    if ((violation.verification?.fineAmount ?? 0) > 0)
                      if (violation.verification?.paidAt != null)
                        const StatusBadge(label: 'Lunas')
                      else
                        TextButton(
                          onPressed: () => _markPaid(violation),
                          style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact),
                          child: const Text('Tandai Lunas'),
                        ),
                    OutlinedButton(
                      onPressed: violation.verified || violation.suspended
                          ? () => _toggleSuspend(violation)
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: violation.suspended
                            ? AppColors.navy
                            : const Color(0xFF9A4438),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        violation.suspended ? 'Cabut Suspend' : 'Suspend',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ViolationRecord {
  const _ViolationRecord({
    required this.loan,
    required this.type,
    required this.verification,
    required this.suspended,
  });

  final LoanRecord loan;
  final String type;
  final ViolationVerification? verification;
  bool get verified => verification != null;
  final bool suspended;
}

class _VerifyViolationDialog extends StatefulWidget {
  const _VerifyViolationDialog({
    required this.violation,
    required this.onSave,
  });

  final _ViolationRecord violation;
  final Future<void> Function(int) onSave;

  @override
  State<_VerifyViolationDialog> createState() => _VerifyViolationDialogState();
}

class _VerifyViolationDialogState extends State<_VerifyViolationDialog> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;
  late int _amount;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_amount);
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
    final violation = widget.violation;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(violation.verified
            ? 'Edit Nominal Denda'
            : 'Verifikasi Pelanggaran'),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${violation.loan.borrower} · ${violation.loan.title}'),
              Text(violation.type),
              const SizedBox(height: 14),
              TextFormField(
                initialValue: violation.verification?.fineAmount?.toString(),
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Nominal denda',
                  prefixText: 'Rp ',
                  helperText: 'Isi 0 jika tidak dikenakan denda.',
                ),
                validator: (value) {
                  final amount = int.tryParse(value?.trim() ?? '');
                  if (amount == null ||
                      amount < 0 ||
                      amount > 9007199254740991) {
                    return 'Masukkan nominal rupiah yang valid.';
                  }
                  return null;
                },
                onSaved: (value) => _amount = int.parse(value!.trim()),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 8),
                Text(error,
                    style:
                    TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
          ),
        ],
      ),
    );
  }
}

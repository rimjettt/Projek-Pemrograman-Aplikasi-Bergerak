import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../data/book_repository.dart';
import '../../data/loan_repository.dart';
import '../../data/violation_repository.dart';
import '../../models/book.dart';
import '../core/constants/app_colors.dart';
import '../widgets/admin_data_table.dart';
import '../widgets/admin_page_frame.dart';
import '../widgets/stat_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final _books = BookRepository().watchBooks();
  late final _loans = LoanRepository().watch();
  late final _verifications = ViolationRepository().watch();
  late final _students = FirebaseFirestore.instance
      .collection('pengguna')
      .where('peran', isEqualTo: 'user')
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LoanRecord>>(
      stream: _loans,
      builder: (context, loans) => StreamBuilder<List<Book>>(
        stream: _books,
        builder: (context, books) => StreamBuilder(
          stream: _students,
          builder: (context, students) {
            if (loans.hasError || books.hasError || students.hasError) {
              return const Center(child: Text('Ringkasan gagal dimuat.'));
            }
            if (!loans.hasData || !books.hasData || !students.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _buildDashboard(context, books.data!.length,
                students.data!.docs.length, loans.data!);
          },
        ),
      ),
    );
  }

  Widget _buildDashboard(BuildContext context, int bookCount, int studentCount,
      List<LoanRecord> records) {
    return SingleChildScrollView(
      child: AdminPageFrame(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildWelcome(context),
              const SizedBox(height: 24),
              _buildStatistics(
                  constraints.maxWidth, bookCount, studentCount, records),
              const SizedBox(height: 24),
              StreamBuilder<Map<String, ViolationVerification>>(
                stream: _verifications,
                builder: (context, snapshot) {
                  final verifications = snapshot.data ?? const {};
                  final loading = !snapshot.hasData && !snapshot.hasError;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _FineActivityChartCard(
                        totals: monthlyFineTotals(
                          verifications.values,
                          DateTime.now().year,
                        ),
                        loading: loading,
                        failed: snapshot.hasError,
                      ),
                      const SizedBox(height: 24),
                      _FineRankingCard(
                        records: records,
                        verifications: verifications,
                        loading: loading,
                        failed: snapshot.hasError,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _ActivityChartCard(records: records),
              const SizedBox(height: 24),
              _RecentLoansCard(records: records),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcome(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Selamat Datang, Admin',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          'Berikut ringkasan aktivitas perpustakaan PustakaKu.',
          style: Theme.of(context)
              .textTheme
              .bodyLarge
              ?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildStatistics(
      double width, int bookCount, int studentCount, List<LoanRecord> records) {
    final active = records
        .where((loan) =>
            loan.status == LoanStatus.approved ||
            loan.status == LoanStatus.returning)
        .length;
    final pending =
        records.where((loan) => loan.status == LoanStatus.pending).length;
    final columns = width >= 1050
        ? 4
        : width >= 600
            ? 2
            : 1;
    final cardWidth = (width - 16 * (columns - 1)) / columns;
    return GridView.count(
      crossAxisCount: columns,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: cardWidth / 172,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        StatCard(
          title: 'Total Buku',
          value: bookCount.toString(),
          icon: Icons.menu_book_outlined,
          iconColor: AppColors.navy,
        ),
        StatCard(
          title: 'Total Mahasiswa',
          value: studentCount.toString(),
          icon: Icons.groups_outlined,
          iconColor: AppColors.accent,
        ),
        StatCard(
          title: 'Peminjaman Aktif',
          value: active.toString(),
          icon: Icons.bookmark_added_outlined,
          iconColor: Color(0xFF568C6B),
        ),
        StatCard(
          title: 'Menunggu Persetujuan',
          value: pending.toString(),
          icon: Icons.pending_actions_outlined,
          iconColor: Color(0xFFB77C32),
        ),
      ],
    );
  }
}

class _FineRankingCard extends StatelessWidget {
  const _FineRankingCard({
    required this.records,
    required this.verifications,
    required this.loading,
    required this.failed,
  });

  final List<LoanRecord> records;
  final Map<String, ViolationVerification> verifications;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final totals = <String, ({String name, int amount})>{};
    for (final loan in records) {
      final verification = verifications[loan.id];
      final amount = verification?.fineAmount ?? 0;
      if (verification?.verifiedAt == null || amount <= 0) continue;

      final uid = loan.uid;
      final previous = totals[uid];
      final name = loan.borrower.trim();
      totals[uid] = (
        name: previous?.name ?? (name.isEmpty ? 'Mahasiswa' : name),
        amount: (previous?.amount ?? 0) + amount,
      );
    }

    final ranking = totals.values.toList()
      ..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount == 0 ? a.name.compareTo(b.name) : byAmount;
      });
    final topStudents = ranking.take(5).toList();
    final message = failed
        ? 'Peringkat denda gagal dimuat.'
        : loading
            ? 'Memuat peringkat denda…'
            : 'Belum ada denda mahasiswa yang terverifikasi.';
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Peringkat Denda Mahasiswa',
              style: theme.textTheme.titleLarge?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '5 mahasiswa dengan total denda terverifikasi tertinggi sepanjang waktu',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            if (failed || loading || topStudents.isEmpty)
              Text(message)
            else
              for (final (index, student) in topStudents.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text('${index + 1}. ${student.name}'),
                          Text(
                            formatRupiah(student.amount),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: student.amount / topStudents.first.amount,
                          minHeight: 10,
                          borderRadius: BorderRadius.circular(5),
                          color: AppColors.navy,
                          backgroundColor: AppColors.pale,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _FineActivityChartCard extends StatelessWidget {
  const _FineActivityChartCard({
    required this.totals,
    required this.loading,
    required this.failed,
  });

  final List<int> totals;
  final bool loading;
  final bool failed;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  @override
  Widget build(BuildContext context) {
    final total = totals.fold(0, (runningTotal, amount) => runningTotal + amount);
    final highest = totals.reduce((a, b) => a > b ? a : b);
    final summary = failed
        ? 'Data denda gagal dimuat.'
        : loading
            ? 'Memuat data denda…'
            : highest == 0
                ? 'Belum ada denda tercatat tahun ini.'
                : 'Tertinggi: ${_months[totals.indexOf(highest)]} • ${formatRupiah(highest)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aktivitas Denda',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Total nominal denda berdasarkan bulan • ',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pale.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.payments_outlined,
                    color: AppColors.navy,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Denda',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          failed || loading ? '—' : formatRupiah(total),
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              summary,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 220,
              width: double.infinity,
              child: CustomPaint(
                painter: _FineChartPainter(
                    totals.map((value) => value.toDouble()).toList(), _months),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FineChartPainter extends CustomPainter {
  final List<double> values;
  final List<String> months;

  const _FineChartPainter(this.values, this.months);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 12.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 28.0;

    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    final maxValue = values.fold<double>(1, (a, b) => a > b ? a : b);
    final barWidth = chartWidth / values.length * 0.52;
    final slotWidth = chartWidth / values.length;

    final gridPaint = Paint()
      ..color = AppColors.pale
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final y = top + chartHeight * i / 4;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
    }

    for (var i = 0; i < values.length; i++) {
      final barHeight = chartHeight * values[i] / maxValue;
      final x = left + slotWidth * i + (slotWidth - barWidth) / 2;
      final y = top + chartHeight - barHeight;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(5),
      );

      canvas.drawRRect(
        rect,
        Paint()..color = AppColors.navy,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: months[i],
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(
          x + barWidth / 2 - textPainter.width / 2,
          size.height - 18,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FineChartPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.months != months;
  }
}

class _ActivityChartCard extends StatelessWidget {
  const _ActivityChartCard({required this.records});
  final List<LoanRecord> records;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months =
        List.generate(6, (index) => DateTime(now.year, now.month - 5 + index));
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final counts = [
      for (final month in months)
        records
            .where((loan) =>
                loan.dueDate != null &&
                loan.requestedDate.year == month.year &&
                loan.requestedDate.month == month.month)
            .length
            .toDouble(),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Aktivitas Peminjaman',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Jumlah peminjaman buku selama enam bulan terakhir',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 230,
              width: double.infinity,
              child: CustomPaint(
                  painter: _ActivityChartPainter(counts,
                      [for (final month in months) names[month.month - 1]])),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityChartPainter extends CustomPainter {
  const _ActivityChartPainter(this._values, this._months);
  final List<double> _values;
  final List<String> _months;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 42.0;
    const right = 12.0;
    const top = 10.0;
    const bottom = 28.0;
    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    final gridPaint = Paint()
      ..color = AppColors.pale
      ..strokeWidth = 1;
    final labelStyle = TextStyle(
      color: AppColors.textSecondary,
      fontSize: 11,
      fontFamily: ThemeData().textTheme.bodySmall?.fontFamily,
    );

    final maxValue = _values.fold<double>(4, (a, b) => a > b ? a : b);
    final axisMax = (maxValue / 4).ceil() * 4;
    for (var index = 0; index <= 4; index++) {
      final y = top + chartHeight * index / 4;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
      _drawLabel(
        canvas,
        '${axisMax - index * (axisMax ~/ 4)}',
        Offset(0, y - 7),
        labelStyle,
        width: left - 8,
        align: TextAlign.right,
      );
    }

    final points = List<Offset>.generate(_values.length, (index) {
      final x = left + chartWidth * index / (_values.length - 1);
      final y = top + chartHeight * (1 - _values[index] / axisMax);
      return Offset(x, y);
    });

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      linePath.lineTo(point.dx, point.dy);
    }
    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, top + chartHeight)
      ..lineTo(points.first.dx, top + chartHeight)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = AppColors.navy.withValues(alpha: 0.08)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = AppColors.navy
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    for (var index = 0; index < points.length; index++) {
      canvas.drawCircle(points[index], 4, Paint()..color = AppColors.white);
      canvas.drawCircle(
        points[index],
        4,
        Paint()
          ..color = AppColors.navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      _drawLabel(
        canvas,
        _months[index],
        Offset(points[index].dx - 20, size.height - 20),
        labelStyle,
        width: 40,
        align: TextAlign.center,
      );
    }
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    required double width,
    required TextAlign align,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: width);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _ActivityChartPainter oldDelegate) =>
      oldDelegate._values != _values || oldDelegate._months != _months;
}

class _RecentLoansCard extends StatelessWidget {
  const _RecentLoansCard({required this.records});
  final List<LoanRecord> records;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Peminjaman Terbaru',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Daftar transaksi peminjaman buku terbaru',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            AdminDataTable(
              minWidth: 980,
              rowHeight: 58,
              columnSpacing: 18,
              columns: const [
                DataColumn(
                  label: AdminTableHeading('MAHASISWA', width: 130),
                ),
                DataColumn(label: AdminTableHeading('JUDUL BUKU', width: 140)),
                DataColumn(
                  label: AdminTableHeading('TANGGAL PINJAM', width: 145),
                ),
                DataColumn(label: AdminTableHeading('JATUH TEMPO', width: 130)),
                DataColumn(label: AdminTableHeading('STATUS', width: 100)),
              ],
              rows: records.take(5).map((loan) {
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        loan.borrower,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    DataCell(Text(loan.title)),
                    DataCell(Text(loanDate(loan.requestedDate))),
                    DataCell(Text(
                        loan.dueDate == null ? '-' : loanDate(loan.dueDate!))),
                    DataCell(_StatusBadge(status: loan.status.label)),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (backgroundColor, foregroundColor) = switch (status) {
      'Aktif' => (const Color(0xFFE7F1E9), AppColors.navy),
      'Menunggu' => (const Color(0xFFF7EFD9), const Color(0xFF8A642D)),
      _ => (const Color(0xFFF8E7E4), const Color(0xFF9A4438)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w700),
      ),
    );
  }
}

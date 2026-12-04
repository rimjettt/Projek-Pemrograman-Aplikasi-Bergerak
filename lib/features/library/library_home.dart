import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/app_colors.dart';
import '../../data/loan_repository.dart';
import '../../data/book_repository.dart';
import '../../models/book.dart';
import '../../models/loan.dart';
import '../../widgets/loan_evidence_photo.dart';
import '../../models/loan_history.dart';
import '../../models/student_profile.dart';
import '../catalog/book_detail_page.dart';
import '../catalog/catalog_page.dart';
import '../home/home_page.dart';
import '../history/history_page.dart';
import '../loans/loans_page.dart';
import '../profile/profile_page.dart';

class LibraryHome extends StatefulWidget {
  final StudentProfile profile;
  final Future<void> Function(StudentProfile) onSaveProfile;
  final VoidCallback onLogout;

  const LibraryHome({
    super.key,
    required this.profile,
    required this.onSaveProfile,
    required this.onLogout,
  });

  @override
  State<LibraryHome> createState() => _LibraryHomeState();
}

class _LibraryHomeState extends State<LibraryHome> {
  late StudentProfile _profile = widget.profile;
  int selectedTab = 0;
  String catalogQuery = '';
  String homeQuery = '';
  List<Book> books = [];
  final _loanRepository = LoanRepository();
  late final StreamSubscription<List<LoanRecord>> _loanSubscription;
  bool _loanFailed = false;
  bool _loanLoading = true;
  late final StreamSubscription<List<Book>> _catalogSubscription;
  bool _catalogLoading = true;
  bool _catalogFailed = false;
  // Status suspend mengikuti dokumen pengguna yang diperbarui admin.
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>
  _suspendSubscription;
  bool _isSuspended = false;
  bool _suspendStatusFailed = false;
  final List<Loan> loans = [];
  final List<LoanHistory> histories = [];
  Book? selectedBook;

  final Set<String> _readNoticeIds = <String>{};
  final _noticeFeed = ValueNotifier<List<_AdminStatusNotice>>(const []);
  List<_AdminStatusNotice>? _loanNotices;
  List<_AdminStatusNotice>? _bookNotices;
  bool _readStateLoaded = false;
  bool _notificationSheetOpen = false;
  OverlayEntry? _statusBanner;
  Timer? _statusBannerTimer;
  late final Future<void> _readStateFuture;
  late final String _notificationUid;

  bool get _hasUnreadNotice => _readStateLoaded &&
      _noticeFeed.value.any((notice) => !_readNoticeIds.contains(notice.id));

  late final TextEditingController homeSearchController;
  late final TextEditingController catalogSearchController;

  @override
  void initState() {
    super.initState();
    homeSearchController = TextEditingController();
    catalogSearchController = TextEditingController();

    final uid = FirebaseAuth.instance.currentUser!.uid;
    _notificationUid = uid;
    _readStateFuture = _loadReadState(uid);
    _suspendSubscription = FirebaseFirestore.instance
        .collection('pengguna')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      setState(() {
        _isSuspended = snapshot.data()?['suspended'] == true;
        _suspendStatusFailed = !snapshot.exists;
      });
    }, onError: (Object error) {
      if (!mounted) return;
      setState(() => _suspendStatusFailed = true);
    });

    _loanSubscription = _loanRepository
        .watch(uid: FirebaseAuth.instance.currentUser!.uid)
        .listen(_updateLoans, onError: (Object error) {
      if (!mounted) return;
      setState(() {
        _loanLoading = false;
        _loanFailed = true;
      });
      _publishNotices();
    });
    _catalogSubscription = BookRepository().watchBooks().listen(
          (catalog) {
        if (!mounted) return;
        setState(() {
          books = catalog;
          final selectedId = selectedBook?.id;
          selectedBook = null;
          for (final book in books) {
            if (book.id == selectedId) selectedBook = book;
          }
          _catalogLoading = false;
          _catalogFailed = false;
        });
        _updateBookNotices(catalog);
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _catalogLoading = false;
          _catalogFailed = true;
        });
        _publishNotices();
      },
    );
  }

  @override
  void dispose() {
    unawaited(_catalogSubscription.cancel());
    unawaited(_loanSubscription.cancel());
    unawaited(_suspendSubscription.cancel());
    _statusBannerTimer?.cancel();
    _statusBanner?.remove();
    _statusBanner?.dispose();
    _statusBanner = null;
    _noticeFeed.dispose();
    homeSearchController.dispose();
    catalogSearchController.dispose();
    super.dispose();
  }

  void _showNotice(String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PustakaKu'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  String get _readNoticeStorageKey =>
      'pustakaku_admin_notice_read_v1_$_notificationUid';

  Future<void> _loadReadState(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final ids = preferences.getStringList('pustakaku_admin_notice_read_v1_$uid')
          ?? const <String>[];
      if (!mounted || uid != _notificationUid) return;
      setState(() {
        _readNoticeIds.addAll(ids);
        _readStateLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() => _readStateLoaded = true);
    }
  }

  // Simpan ID pesan yang sudah dibaca per akun pada perangkat ini.
  Future<void> _markNoticesRead(Iterable<_AdminStatusNotice> notices) async {
    await _readStateFuture;
    if (!mounted) return;
    final ids = notices.map((n) => n.id).toSet();
    if (ids.isEmpty || ids.every(_readNoticeIds.contains)) return;
    setState(() => _readNoticeIds.addAll(ids));
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        _readNoticeStorageKey,
        _readNoticeIds.toList()..sort(),
      );
    } catch (_) {

    }
  }

  void _dismissStatusBanner() {
    _statusBannerTimer?.cancel();
    _statusBannerTimer = null;
    final entry = _statusBanner;
    _statusBanner = null;
    entry?.remove();
    entry?.dispose();
  }


  void _showStatusBanner(_AdminStatusNotice notice) {
    if (!mounted || _notificationSheetOpen) return;
    _dismissStatusBanner();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final entry = OverlayEntry(
      builder: (overlayContext) => Positioned(
        top: topInset + 8,
        left: 12,
        right: 12,
        child: Material(
          elevation: 9,
          color: Colors.white,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () {
              _dismissStatusBanner();
              _showAdminNotifications();
            },
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(notice.icon, color: notice.color, size: 27),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(notice.title, style: const TextStyle(
                            fontWeight: FontWeight.w700, color: navy,
                            fontSize: 14)),
                        const SizedBox(height: 3),
                        Text(notice.message, maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, height: 1.3)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right, color: Colors.black54, size: 19),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _statusBanner = entry;
    overlay.insert(entry);
    _statusBannerTimer = Timer(const Duration(seconds: 5), _dismissStatusBanner);
  }

  void _updateBookNotices(List<Book> catalog) {
    final previous = _bookNotices;
    final updated = <_AdminStatusNotice>[
      for (final book in catalog)
        if (book.createdAt case final createdAt?)
          _AdminStatusNotice(
            id: 'book:new:${book.id}',
            title: 'PustakaKu menambahkan buku baru, check this out!',
            message: book.title,
            sortAt: createdAt,
            icon: Icons.menu_book_outlined,
            color: navy,
          ),
    ];
    _bookNotices = updated;
    _publishNotices(previous: previous, updated: updated);
  }

  // Gabungkan kabar katalog dan pinjaman ke satu panel dan indikator lonceng.
  void _publishNotices({
    List<_AdminStatusNotice>? previous,
    List<_AdminStatusNotice> updated = const [],
  }) {
    final notices = [...?_loanNotices, ...?_bookNotices]
      ..sort((a, b) => b.sortAt.compareTo(a.sortAt));
    _noticeFeed.value = notices;
    setState(() {});

    if (_notificationSheetOpen) {
      unawaited(_markNoticesRead(notices));
      return;
    }
    if (previous == null) return;
    final previousIds = previous.map((notice) => notice.id).toSet();
    final freshIds = updated
        .where((notice) => !previousIds.contains(notice.id))
        .map((notice) => notice.id)
        .toSet();
    if (freshIds.isNotEmpty) {
      final latest = notices.firstWhere((notice) => freshIds.contains(notice.id));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showStatusBanner(latest);
      });
    }
  }

  void _updateLoans(List<LoanRecord> records) {
    if (!mounted) return;
    final previousNotices = _loanNotices;
    final updatedNotices = _noticesFromLoans(records);
    _loanNotices = updatedNotices;
    setState(() {
      _loanLoading = false;
      _loanFailed = false;
      loans.clear();
      histories.clear();
      for (final record in records) {
        final book = Book(
          id: record.bookId,
          title: record.title,
          author: '',
          category: '',
          stock: 0,
          coverUrl: '',
          isbn: '',
          year: '',
          publisher: '',
          description: '',
        );
        final due = record.dueDate;
        final fineReason = record.violationAt(DateTime.now());
        if (record.active) {
          loans.add(Loan(
            book,
            id: record.id,
            status: record.status.label,

            borrowDate: loanDate(record.requestedDate),

            applicationDate: record.status == LoanStatus.pending
                ? loanDate(record.updatedAt)
                : '',
            dueDate:
            due == null ? 'Ditetapkan setelah disetujui' : loanDate(due),
            borrowerName: record.borrower,
            initialCondition: record.initialCondition,
            initialPhoto: record.initialPhoto?.bytes,
            returnStatus:
            record.returnedAt == null ? null : record.status.label,
          ));
        }
        histories.add(LoanHistory(
          fineLoanId: record.returnedAt == null ? record.id : null,
          fineReason: fineReason,
          book: book,
          activity: record.status == LoanStatus.cancelled
              ? 'Pembatalan Peminjaman'
              : 'Peminjaman Buku',
          status: record.returnedAt == null
              ? record.status.label
              : LoanStatus.approved.label,
          date: loanDate(record.requestedDate),
        ));
        if (record.returnedAt != null) {
          histories.insert(
              histories.length - 1,
              LoanHistory(
                fineLoanId: record.id,
                fineReason: fineReason,
                book: book,
                activity: 'Pengembalian Buku',
                status: record.status.label,
                date: loanDate(record.returnedAt!),
                condition: record.returnCondition,
                notes: record.returnNotes,
                photoPath:
                record.returnPhoto == null ? null : 'Bukti pengembalian',
              ));
        }
      }
    });
    _publishNotices(previous: previousNotices, updated: updatedNotices);
  }

  // Simpan pengajuan lewat repository, lalu buka tab Pinjaman jika berhasil.
  Future<void> _submitBorrow(Book book, DateTime borrowDate) async {
    try {
      await _loanRepository.request(book, _profile.name, borrowDate);
      if (!mounted) return;
      _changeTab(2);
      _showNotice('Pengajuan disimpan. Menunggu persetujuan petugas.');
    } catch (error) {
      if (mounted) _showNotice(loanError(error));
    }
  }

  Future<void> _cancelLoan(Loan loan) async {
    try {
      await _loanRepository.change(loan.id, LoanStatus.cancelled);
      if (mounted) _showNotice('Pengajuan peminjaman dibatalkan.');
    } catch (error) {
      if (mounted) _showNotice(loanError(error));
    }
  }

  Future<void> _requestReturn(Loan loan) async {
    if (loan.returnStatus != null) return;

    final notesController = TextEditingController();
    String? condition;
    bool returnFormVisible = false;
    XFile? photo;

    final picker = ImagePicker();
    final submission =
    await showDialog<({String condition, String notes, XFile photo})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Form Pengajuan Peminjaman & Pengembalian',
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _formReadOnly(
                      'Nama peminjam',
                      loan.borrowerName.isEmpty
                          ? _profile.name
                          : loan.borrowerName),
                  _formReadOnly('Nama buku', loan.book.title),
                  _formReadOnly('Tanggal peminjaman',
                      '${loan.borrowDate} - ${loan.dueDate}'),
                  _formReadOnly(
                      'Kondisi buku saat dipinjam', loan.initialCondition),
                  const Text('Foto kondisi awal buku',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  LoanEvidencePhoto(bytes: loan.initialPhoto),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Form pengembalian',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      const Spacer(),
                      IconButton(
                        iconSize: 30,
                        constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                        tooltip: returnFormVisible
                            ? 'Sembunyikan form pengembalian'
                            : 'Tampilkan form pengembalian',
                        onPressed: () {
                          setDialogState(() {
                            returnFormVisible = !returnFormVisible;
                          });
                        },
                        icon: Icon(
                            returnFormVisible
                                ? Icons.remove_circle
                                : Icons.add_circle,
                            color: navy,
                            size: 30),
                      ),
                    ],
                  ),
                  if (returnFormVisible) ...[
                    const SizedBox(height: 4),
                    const Text('Kondisi buku saat dikembalikan',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    ...['Baik', 'Rusak ringan', 'Rusak berat', 'Hilang']
                        .map((item) => RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(item),
                      value: item,
                      groupValue: condition,
                      onChanged: (value) =>
                          setDialogState(() => condition = value),
                    )),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesController,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                          labelText: 'Keterangan tambahan',
                          hintText:
                          'Jelaskan kondisi buku atau hal yang ingin disampaikan...'),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                        'Upload foto buku (kondisi saat akan dikembalikan)',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final image = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 75,
                            maxWidth: 900);
                        if (image != null && context.mounted)
                          setDialogState(() => photo = image);
                      },
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(photo == null ? 'Tambah Foto' : 'Ganti Foto'),
                    ),
                    if (photo != null)
                      Text('Foto dipilih: ${photo!.name}',
                          style: const TextStyle(fontSize: 12)),
                  ] else
                    const Text('Tekan tanda + untuk membuka form pengembalian.',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal')),
            if (returnFormVisible)
              FilledButton(
                onPressed: condition != null && photo != null
                    ? () => Navigator.pop(dialogContext, (
                condition: condition!,
                notes: notesController.text.trim(),
                photo: photo!
                ))
                    : null,
                child: const Text('Kirim Pengajuan Pengembalian'),
              ),
          ],
        ),
      ),
    );
    notesController.dispose();
    if (submission == null) return;

    try {
      final bytes = await submission.photo.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxLoanPhotoBytes) {
        throw StateError('Pilih foto dengan ukuran maksimal 500 KB.');
      }
      await _loanRepository.change(
        loan.id,
        LoanStatus.returning,
        condition: submission.condition,
        notes: submission.notes,
        photo: Blob(bytes),
      );
      if (mounted) _showNotice('Pengembalian menunggu pemeriksaan petugas.');
    } catch (error) {
      if (mounted) _showNotice(loanError(error));
    }
  }

  // Ubah status pinjaman dari Firestore menjadi pesan untuk mahasiswa.
  List<_AdminStatusNotice> _noticesFromLoans(List<LoanRecord> records) {
    final notices = <_AdminStatusNotice>[];
    for (final loan in records) {
      if (loan.status == LoanStatus.rejected) {
        notices.add(_AdminStatusNotice(
          id: '${loan.id}:borrow:rejected',
          title: 'Peminjaman ditolak',
          message: 'Pengajuan peminjaman buku "${loan.title}" Anda ditolak admin.',
          sortAt: loan.updatedAt,
          icon: Icons.cancel_outlined,
          color: const Color(0xFFB94343),
        ));
      }

      if (loan.status == LoanStatus.approved ||
          loan.status == LoanStatus.returning ||
          loan.status == LoanStatus.returned) {
        notices.add(_AdminStatusNotice(
          id: '${loan.id}:borrow:approved',
          title: 'Peminjaman disetujui',
          message: 'Pengajuan peminjaman buku "${loan.title}" Anda disetujui admin.',

          sortAt: loan.status == LoanStatus.approved
              ? loan.updatedAt
              : loan.requestedDate,
          icon: Icons.check_circle_outline,
          color: navy,
        ));
      }

      if (loan.status == LoanStatus.returned) {
        notices.add(_AdminStatusNotice(
          id: '${loan.id}:return:approved',
          title: 'Pengembalian disetujui',
          message: 'Pengajuan pengembalian buku "${loan.title}" Anda disetujui admin. Pengembalian telah selesai.',
          sortAt: loan.updatedAt,
          icon: Icons.assignment_turned_in_outlined,
          color: navy,
        ));
      }
    }
    notices.sort((a, b) => b.sortAt.compareTo(a.sortAt));
    return notices;
  }

  // Buka panel notifikasi dan tandai pesan yang tersedia sebagai sudah dibaca.
  void _showAdminNotifications() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _showNotice('Silakan masuk kembali untuk melihat notifikasi.');
      return;
    }
    _dismissStatusBanner();
    _notificationSheetOpen = true;
    unawaited(_markNoticesRead(_noticeFeed.value));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: page,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.68,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Notifikasi', style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold, color: navy)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ValueListenableBuilder<List<_AdminStatusNotice>>(
                  valueListenable: _noticeFeed,
                  builder: (context, notices, _) {
                    if (notices.isEmpty && (_loanFailed || _catalogFailed)) {
                      return const Center(child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Notifikasi gagal dimuat. Periksa koneksi dan izin Firestore.',
                            textAlign: TextAlign.center),
                      ));
                    }
                    if (notices.isEmpty && (_loanLoading || _catalogLoading)) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (notices.isEmpty) {
                      return const Center(child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.notifications_none, size: 42, color: accent),
                            SizedBox(height: 12),
                            Text('Belum ada notifikasi dari admin.',
                                textAlign: TextAlign.center),
                          ],
                        ),
                      ));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      itemCount: notices.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final notice = notices[index];
                        return Card(
                          color: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: notice.color.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(notice.icon, color: notice.color),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(notice.title, style: const TextStyle(
                                          fontWeight: FontWeight.bold, color: navy,
                                          fontSize: 14)),
                                      const SizedBox(height: 5),
                                      Text(notice.message, style: const TextStyle(
                                          fontSize: 12, height: 1.4)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      _notificationSheetOpen = false;
    });
  }

  Widget _formReadOnly(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF555555),
              fontWeight: FontWeight.w800)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
    ]),
  );

  void _selectBook(Book book) {
    setState(() => selectedBook = book);
  }

  // Ganti indeks tab aktif untuk memilih halaman yang ditampilkan.
  void _changeTab(int index) {
    setState(() {
      selectedTab = index;
      selectedBook = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        profile: _profile,
        books: books,
        loanCount: loans.length,
        searchQuery: homeQuery,
        searchController: homeSearchController,
        onSearchChanged: (value) => setState(() => homeQuery = value),
        onOpenCatalog: () => _changeTab(1),
        onSelectBook: _selectBook,
        suspended: _isSuspended,
        suspendStatusUnavailable: _suspendStatusFailed,
        onOpenSuspendHistory: () => _changeTab(3),
      ),
      CatalogPage(
        books: books,
        query: catalogQuery,
        searchController: catalogSearchController,
        onSearchChanged: (value) => setState(() => catalogQuery = value),
        onSelectBook: _selectBook,
      ),
      LoansPage(
        loans: loans,
        catalog: books,
        onCancelLoan: _cancelLoan,
        onReturnRequest: _requestReturn,
      ),
      HistoryPage(histories: histories, catalog: books),
      ProfilePage(
        profile: _profile,
        onSave: (profile) async {
          await widget.onSaveProfile(profile);
          if (mounted) setState(() => _profile = profile);
        },
        onLogout: widget.onLogout,
      ),
    ];

    final detailBook = selectedBook;
    final body = detailBook == null
        ? pages[selectedTab]
        : BookDetailPage(
      book: detailBook,
      profile: _profile,
      alreadyApplied: loans.any(
            (loan) => loan.book.id == detailBook.id,
      ),
      onBack: () => setState(() => selectedBook = null),
      onBorrow: (date) => _submitBorrow(detailBook, date),
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_pustakaku.png',
              width: 65,
              height: 42,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PustakaKu',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: navy,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Perpustakaan Digital',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _showAdminNotifications,
            tooltip: 'Notifikasi',
            icon: SizedBox(
              width: 29,
              height: 29,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Align(
                    alignment: Alignment.center,
                    child: Icon(Icons.notifications_none, color: navy),
                  ),
                  // Tampilkan titik merah selama ada pesan yang belum dibaca.
                  if (_hasUnreadNotice)
                    Positioned(
                      left: 4,
                      top: 1,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE53935),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: selectedTab <= 1 && _catalogLoading
          ? const Center(child: CircularProgressIndicator())
          : selectedTab <= 1 && _catalogFailed
          ? const Center(
          child: Text(
              'Katalog gagal dimuat. Periksa koneksi dan izin Firestore.'))
          : selectedTab >= 2 &&
          selectedTab <= 3 &&
          (_loanLoading || _loanFailed)
          ? Center(
          child: _loanFailed
              ? const Text(
              'Data pinjaman gagal dimuat. Periksa izin Firestore.')
              : const CircularProgressIndicator())
          : body,
      // Hubungkan menu bawah dengan indeks halaman aktif.
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: _changeTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Katalog',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark_added),
            label: 'Pinjaman',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _AdminStatusNotice {
  const _AdminStatusNotice({
    required this.id,
    required this.title,
    required this.message,
    required this.sortAt,
    required this.icon,
    required this.color,
  });

  final String id;
  final String title;
  final String message;
  final DateTime sortAt;
  final IconData icon;
  final Color color;
}

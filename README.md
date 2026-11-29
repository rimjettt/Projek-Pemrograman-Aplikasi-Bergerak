# PustakaKu Flutter - Struktur Per Fitur

Aplikasi perpustakaan digital sederhana menggunakan Flutter dan Dart.

## Cara menjalankan

Di folder proyek, jalankan `flutter pub get`. Jalankan `flutter run -d chrome` untuk web admin, atau pilih emulator atau perangkat Android untuk aplikasi mahasiswa. Web dan Android terhubung ke Firebase `pustakakudatabase`.

Admin masuk dengan akun yang disiapkan pengelola. Untuk mahasiswa, daftar melalui halaman masuk PustakaKu. Kedua peran memakai Firebase Authentication dan profil Firestore di `pengguna/{uid}`.
## Struktur file Dart

```text
lib/
├── main.dart
├── core/
│   ├── app_colors.dart
│   └── date_formatter.dart
├── data/
│   └── book_data.dart
├── models/
│   ├── book.dart
│   ├── loan.dart
│   ├── loan_history.dart
│   └── student_profile.dart
├── features/
│   ├── auth/
│   │   ├── auth_gate.dart
│   │   └── auth_screen.dart
│   ├── home/
│   │   └── home_page.dart
│   ├── catalog/
│   │   ├── catalog_page.dart
│   │   └── book_detail_page.dart
│   ├── loans/
│   │   └── loans_page.dart
│   ├── history/
│   │   └── history_page.dart
│   ├── profile/
│   │   └── profile_page.dart
│   └── library/
│       └── library_home.dart
└── widgets/
    ├── book_card.dart
    └── book_cover.dart
```

## Tugas masing-masing file

- `main.dart`: menjalankan aplikasi dan mengatur tema.
- `features/auth/`: login, registrasi, dan pengecekan sesi.
- `features/home/`: halaman beranda dan pencarian buku.
- `features/catalog/`: katalog dan detail buku.
- `features/loans/`: daftar peminjaman, pembatalan pengajuan, dan pengajuan pengembalian.
- `features/history/`: menampilkan riwayat aktivitas peminjaman, pembatalan, dan pengajuan pengembalian.
- `features/profile/`: melihat serta mengubah profil mahasiswa.
- `features/library/library_home.dart`: mengatur navigasi halaman dan data antarfitur.
- `models/`: bentuk data buku, peminjaman, riwayat, dan profil mahasiswa.
- `data/`: data awal buku.
- `widgets/`: komponen tampilan yang digunakan lebih dari satu fitur.
- `core/`: warna dan fungsi pendukung aplikasi, termasuk format tanggal.

## Alur demo

1. Dari web admin, tambah buku lengkap dengan stok dan deskripsi. Buka Katalog di Android dan pilih buku tersebut untuk melihat deskripsi.
2. Dari Android, ajukan pinjaman. Di web, buka Peminjaman lalu klik Setujui. Catat kondisi eksemplar, pilih foto awal, dan simpan. Stok berkurang. Status, jatuh tempo, dan bukti kondisi awal muncul di Android.
3. Dari Android, ajukan pengembalian dengan kondisi dan foto. Dari web, periksa foto awal dan foto pengembalian, lalu verifikasi. Eksemplar berkondisi baik kembali ke stok.
4. Buka Riwayat untuk melihat hasil transaksi. Keterlambatan dan kondisi pengembalian selain Baik muncul di Pelanggaran untuk ditinjau admin.

Data utama tersimpan di `buku`, `pengguna`, `peminjaman`, `pinjamanAktif`, dan `pelanggaran`. Favorit tersimpan di subkoleksi `pengguna/{uid}/favorit`. Aturan akses ada di `firestore.rules`. Saat verifikasi pelanggaran, admin mengisi nominal dalam rupiah (0 jika tanpa denda). Dashboard menjumlahkan denda per bulan berdasarkan tanggal verifikasi.

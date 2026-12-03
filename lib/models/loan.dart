import 'dart:typed_data';

import 'book.dart';

class Loan {
  final Book book;
  final String id;
  final String status;
  final String dueDate;
  final String borrowDate;

  final String applicationDate;
  final String? returnStatus;
  final String borrowerName;
  final String initialCondition;
  final Uint8List? initialPhoto;
  final String? returnCondition;
  final String returnNotes;
  final String returnPhotoPath;

  Loan(
      this.book, {
        this.id = '',
        this.status = 'Menunggu persetujuan',
        this.dueDate = 'Ditetapkan setelah buku diserahkan',
        this.borrowDate = '',
        this.applicationDate = '',
        this.returnStatus,
        this.borrowerName = '',
        this.initialCondition = 'Baik',
        this.initialPhoto,
        this.returnCondition,
        this.returnNotes = '',
        this.returnPhotoPath = '',
      });

  Loan copyWith({
    String? returnStatus,
    String? returnCondition,
    String? returnNotes,
    String? returnPhotoPath,
  }) {
    return Loan(
      book,
      id: id,
      status: status,
      dueDate: dueDate,
      borrowDate: borrowDate,
      applicationDate: applicationDate,
      returnStatus: returnStatus ?? this.returnStatus,
      borrowerName: borrowerName,
      initialCondition: initialCondition,
      initialPhoto: initialPhoto,
      returnCondition: returnCondition ?? this.returnCondition,
      returnNotes: returnNotes ?? this.returnNotes,
      returnPhotoPath: returnPhotoPath ?? this.returnPhotoPath,
    );
  }
}

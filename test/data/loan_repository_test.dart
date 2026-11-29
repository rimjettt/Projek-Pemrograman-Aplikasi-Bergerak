import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pustakaku_flutter/data/loan_repository.dart';

void main() {
  test('kerusakan yang sama dengan kondisi awal tidak dihitung sebagai pelanggaran', () {
    final due = DateTime(2026, 11, 30);
    final record = LoanRecord('test', {
      'status': 'returned',
      'initialCondition': 'Rusak ringan',
      'returnCondition': 'Rusak ringan',
      'dueDate': Timestamp.fromDate(due),
      'returnRequestedAt': Timestamp.fromDate(due),
    });

    expect(record.violationAt(due), isNull);
    record.data['returnCondition'] = 'Rusak berat';
    expect(record.violationAt(due), 'Rusak berat');
  });
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/book.dart';

class BookRepository {
  CollectionReference<Map<String, dynamic>> get _collection =>
      FirebaseFirestore.instance.collection('buku');

  Stream<List<Book>> watchBooks() {
    return _collection.orderBy('title').snapshots().map((snapshot) {
      return snapshot.docs.map((document) {
        final data = document.data();
        return Book(
          id: document.id,
          title: data['title'] as String,
          author: data['author'] as String,
          category: data['category'] as String,
          stock: data['stock'] as int,
          likeCount: data['likeCount'] as int? ?? 0,
          createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
          condition: data['condition'] as String? ?? 'Baik',
          year: data['year'] as String? ?? '',
          publisher: data['publisher'] as String? ?? '',
          isbn: data['isbn'] as String? ?? '',
          description: data['description'] as String? ?? '',
          coverUrl: data['coverUrl'] as String? ?? '',
          coverBytes: (data['cover'] as Blob?)?.bytes,
        );
      }).toList();
    });
  }

  Future<void> save(Book book) {
    final data = <String, Object?>{
      'title': book.title,
      'author': book.author,
      'category': book.category,
      'stock': book.stock,
      'condition': book.condition,
      'year': book.year,
      'publisher': book.publisher,
      'isbn': book.isbn,
      'description': book.description,
      'coverUrl': book.coverUrl,
      'cover': book.coverBytes == null ? null : Blob(book.coverBytes!),
    };
    if (book.id.isEmpty) {
      return _collection.doc().set({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return _collection.doc(book.id).update(data);
  }

  Future<void> delete(String id) async {
    final ref = _collection.doc(id);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if ((data?['activeLoans'] as int? ?? 0) > 0) {
        throw StateError('Buku masih dipinjam dan belum bisa dihapus.');
      }
      tx.delete(ref);
    });
  }
}

import 'dart:typed_data';

class Book {
  final String id;
  final String title;
  final String author;
  final String category;
  final String coverUrl;
  final String isbn;
  final String year;
  final String publisher;
  final String description;
  final String condition;
  final Uint8List? coverBytes;
  int stock;
  final int likeCount;
  final DateTime? createdAt;

  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.stock,
    required this.coverUrl,
    required this.isbn,
    required this.year,
    required this.publisher,
    required this.description,
    this.condition = 'Baik',
    this.likeCount = 0,
    this.createdAt,
    this.coverBytes,
  });
}

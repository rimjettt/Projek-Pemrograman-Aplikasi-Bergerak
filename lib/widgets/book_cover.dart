import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/book.dart';

class BookCover extends StatelessWidget {
  final Book book;
  final double width;
  final double height;

  const BookCover({
    super.key,
    required this.book,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = book.coverBytes;
    const placeholder = Center(
      child: Icon(Icons.menu_book, color: navy, size: 35),
    );
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: pale,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes != null
          ? Image.memory(bytes,
              fit: BoxFit.contain, errorBuilder: (_, __, ___) => placeholder)
          : book.coverUrl.isEmpty
              ? placeholder
              : Image.network(
                  book.coverUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(Icons.menu_book, color: navy, size: 35),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                ),
    );
  }
}

import 'dart:typed_data';

import 'package:flutter/material.dart';

class LoanEvidencePhoto extends StatelessWidget {
  const LoanEvidencePhoto({super.key, required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final photo = bytes;
    if (photo == null) return const Text('Belum ada foto kondisi buku.');
    return Image.memory(
      photo,
      height: 220,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Text('Foto tidak bisa ditampilkan.'),
    );
  }
}

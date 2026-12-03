const bookCategories = [
  'Algoritma',
  'Basis Data',
  'Jaringan',
  'Rantai Pasok',
  'Pemrograman',
  'UI/UX',
];

String canonicalBookCategory(String category) {
  final value = category.trim();
  return switch (value.toLowerCase()) {
    'algoritma' => 'Algoritma',
    'basis data' || 'database' => 'Basis Data',
    'jaringan' || 'network' => 'Jaringan',
    'rantai pasok' || 'supply chain' => 'Rantai Pasok',
    'pemrograman' ||
    'teknologi & pemrograman' ||
    'pemrograman & teknologi' ||
    'pemrograman& teknologi' => 'Pemrograman',
    'ui/ux' || 'ui/ux design' || 'ui ux' => 'UI/UX',
    _ => value,
  };
}

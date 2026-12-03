class StudentProfile {
  final String name;
  final String nim;
  final String email;
  final String? photoBase64;

  const StudentProfile({
    this.name = '',
    this.nim = '',
    this.email = '',
    this.photoBase64,
  });

  StudentProfile copyWith({
    String? name,
    String? nim,
    String? email,
    String? photoBase64,
    bool clearPhoto = false,
  }) {
    return StudentProfile(
      name: name ?? this.name,
      nim: nim ?? this.nim,
      email: email ?? this.email,
      photoBase64: clearPhoto ? null : (photoBase64 ?? this.photoBase64),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

import '../../core/app_colors.dart';
import '../../models/student_profile.dart';

class ProfilePage extends StatefulWidget {
  final StudentProfile profile;
  final Future<void> Function(StudentProfile) onSave;
  final VoidCallback onLogout;

  const ProfilePage({
    super.key,
    required this.profile,
    required this.onSave,
    required this.onLogout,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool saving = false;
  bool editing = false;
  late final TextEditingController nameController;
  late final TextEditingController nimController;
  late String displayedName;
  late String displayedNim;
  String? displayedPhotoBase64;
  String? editedPhotoBase64;
  bool pickingPhoto = false;
  final ImagePicker _imagePicker = ImagePicker();
  final formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    displayedName = widget.profile.name;
    displayedNim = widget.profile.nim;
    displayedPhotoBase64 = widget.profile.photoBase64;
    nameController = TextEditingController(text: displayedName);
    nimController = TextEditingController(text: displayedNim);
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!editing) {
      displayedName = widget.profile.name;
      displayedNim = widget.profile.nim;
      displayedPhotoBase64 = widget.profile.photoBase64;
      nameController.text = displayedName;
      nimController.text = displayedNim;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    nimController.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'))
      ..removeWhere((part) => part.isEmpty);
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      final word = parts.first;
      return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _startEditing() {
    nameController.text = displayedName;
    nimController.text = displayedNim;
    editedPhotoBase64 = displayedPhotoBase64;
    setState(() => editing = true);
  }

  void _cancelEditing() {
    nameController.text = displayedName;
    nimController.text = displayedNim;
    editedPhotoBase64 = displayedPhotoBase64;
    setState(() => editing = false);
  }

  Future<void> _editPhotoFromAvatar() async {
    if (saving || pickingPhoto) return;

    try {
      setState(() => pickingPhoto = true);

      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 60,
        maxWidth: 400,
        maxHeight: 400,
      );

      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      if (bytes.length > 650 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran foto masih terlalu besar. Pilih foto lain.'),
          ),
        );
        return;
      }

      final newPhotoBase64 = base64Encode(bytes);
      final updatedProfile = StudentProfile(
        name: displayedName,
        nim: displayedNim,
        email: widget.profile.email,
        photoBase64: newPhotoBase64,
      );

      setState(() => saving = true);
      await widget.onSave(updatedProfile);

      if (!mounted) return;
      setState(() {
        displayedPhotoBase64 = newPhotoBase64;
        editedPhotoBase64 = newPhotoBase64;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil berhasil diperbarui.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil gagal diperbarui.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          pickingPhoto = false;
          saving = false;
        });
      }
    }
  }

  Uint8List? _decodePhoto(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveProfile() async {
    if (!(formKey.currentState?.validate() ?? false)) return;

    final updatedProfile = StudentProfile(
      name: nameController.text.trim(),
      nim: nimController.text.trim(),
      email: widget.profile.email,
      photoBase64: displayedPhotoBase64,
    );

    setState(() => saving = true);
    try {
      await widget.onSave(updatedProfile);
      if (!mounted) return;
      setState(() {
        displayedName = updatedProfile.name;
        displayedNim = updatedProfile.nim;
        displayedPhotoBase64 = updatedProfile.photoBase64;
        editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil gagal diperbarui.')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Logout'),
        content: const Text('Apakah kamu yakin ingin keluar dari PustakaKu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed == true) widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width >= 700;
        final compact = width < 360;
        final horizontalPadding = compact ? 14.0 : (wide ? 32.0 : 24.0);

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            wide ? 32 : 24,
            horizontalPadding,
            28,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Profil Mahasiswa',
                    style: TextStyle(
                      fontSize: wide ? 30 : (compact ? 23 : 26),
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  SizedBox(height: wide ? 26 : 22),
                  Card(
                    color: Colors.white,
                    elevation: 2,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: wide ? 28 : 22,
                        vertical: wide ? 34 : 26,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: wide ? 58 : 52,
                                    backgroundColor: pale,
                                    backgroundImage: _decodePhoto(
                                      editing ? editedPhotoBase64 : displayedPhotoBase64,
                                    ) == null
                                        ? null
                                        : MemoryImage(
                                      _decodePhoto(
                                        editing ? editedPhotoBase64 : displayedPhotoBase64,
                                      )!,
                                    ),
                                    child: _decodePhoto(
                                      editing ? editedPhotoBase64 : displayedPhotoBase64,
                                    ) == null
                                        ? Text(
                                      _initials(displayedName),
                                      style: TextStyle(
                                        color: navy,
                                        fontSize: wide ? 30 : 27,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    )
                                        : null,
                                  ),
                                  Positioned(

                                    right: -5,
                                    bottom: -2,
                                    child: Material(
                                      color: navy,
                                      shape: const CircleBorder(
                                        side: BorderSide(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      elevation: 3,
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: _editPhotoFromAvatar,
                                        child: Padding(
                                          padding: const EdgeInsets.all(9),
                                          child: pickingPhoto
                                              ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                              : const Icon(
                                            Icons.edit,
                                            size: 18,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                displayedName.isEmpty
                                    ? 'Nama Mahasiswa'
                                    : displayedName,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: wide ? 24 : 22,
                                  fontWeight: FontWeight.bold,
                                  color: navy,
                                ),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'Akun mahasiswa',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                          if (!editing) ...[
                            const SizedBox(height: 26),
                            const Divider(height: 1, color: Color(0xFFE9E6DC)),
                            const SizedBox(height: 18),
                            _profileInfo('Nama lengkap', displayedName),
                            const SizedBox(height: 16),
                            const Divider(height: 1, color: Color(0xFFE9E6DC)),
                            const SizedBox(height: 16),
                            _profileInfo('NIM', displayedNim),
                            const SizedBox(height: 16),
                            const Divider(height: 1, color: Color(0xFFE9E6DC)),
                            const SizedBox(height: 16),
                            _profileInfo('Email', widget.profile.email),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (editing) ...[
                    const SizedBox(height: 20),
                    Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _editableProfileField(
                            'Nama lengkap',
                            nameController,
                            validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Nama lengkap wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _editableProfileField(
                            'NIM',
                            nimController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'NIM wajib diisi.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _readOnlyEmailField(widget.profile.email),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (editing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: saving ? null : _cancelEditing,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: navy,
                              side: const BorderSide(color: navy),
                              minimumSize: const Size.fromHeight(52),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: saving ? null : _saveProfile,
                            icon: saving
                                ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                                : const Icon(Icons.save_outlined),
                            label: Text(saving ? 'Menyimpan...' : 'Simpan'),
                            style: FilledButton.styleFrom(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(52),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _startEditing,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Profil'),
                        style: FilledButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  const Text(
                    'Pastikan data profil yang tersimpan sudah sesuai dengan identitas Anda.',
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _confirmLogout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Logout'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: navy,
                        side: const BorderSide(color: navy),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _editableProfileField(
      String label,
      TextEditingController controller, {
        TextInputType? keyboardType,
        List<TextInputFormatter>? inputFormatters,
        String? Function(String?)? validator,
      }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      textCapitalization: label == 'Nama lengkap'
          ? TextCapitalization.words
          : TextCapitalization.none,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFFFFCF6),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF77776F)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFB8B5AA)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: navy, width: 1.6),
        ),
      ),
    );
  }

  Widget _readOnlyEmailField(String email) {
    return TextFormField(
      initialValue: email,
      readOnly: true,
      decoration: InputDecoration(
        labelText: 'Email',
        filled: true,
        fillColor: const Color(0xFFFFFCF6),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 20,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF77776F)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF77776F)),
        ),
      ),
    );
  }

  Widget _profileInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF77776F),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          value.isEmpty ? '-' : value,
          style: const TextStyle(
            color: Color(0xFF292A26),
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}


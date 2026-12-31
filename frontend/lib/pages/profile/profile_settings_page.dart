import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:frontend/components/app_notification.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/pages/profile/widgets/profile_text_field.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:image_picker/image_picker.dart';

class ProfileSettingsPage extends StatefulWidget {
  final String initialName;
  final String initialEmail;
  final String initialPhone;
  final String? initialPhotoUrl;

  const ProfileSettingsPage({
    super.key,
    this.initialName = 'Nadira Safitri',
    this.initialEmail = 'nadira.safitri@gmail.com',
    this.initialPhone = '812-7890-8821',
    this.initialPhotoUrl,
  });

  @override
  State<ProfileSettingsPage> createState() => _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends State<ProfileSettingsPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  Uint8List? _localPhotoBytes;
  String? _currentPhotoUrl;

  @override
  void initState() {
    super.initState();
    _currentPhotoUrl = widget.initialPhotoUrl;
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);

    String phone = widget.initialPhone;
    phone = phone.replaceFirst(RegExp(r'^\+?62\s*'), '');
    if (phone.startsWith('0')) {
      phone = phone.substring(1);
    }
    _phoneController = TextEditingController(text: phone);

    _loadUserPhoto();
  }

  Future<void> _loadUserPhoto() async {
    final user = await AuthService.getSavedUser();
    if (user != null && mounted) {
      final photo = user['foto_profil_url'] ?? user['foto_profil'];
      if (photo != null && photo.toString().isNotEmpty) {
        setState(() {
          _currentPhotoUrl = photo.toString();
        });
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      setState(() {
        _localPhotoBytes = bytes;
        _isUploadingPhoto = true;
      });

      final res = await AuthService.uploadProfilePhoto(
        bytes: bytes,
        fileName: picked.name,
      );

      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);

      if (res['success'] == true) {
        final newUrl =
            res['foto_profil_url']?.toString() ??
            res['user']?['foto_profil_url']?.toString();
        setState(() {
          _currentPhotoUrl = newUrl;
        });
        AppNotification.showSuccess(
          context,
          title: 'Foto Profil Diperbarui',
          message: res['message'] ?? 'Foto profil berhasil disimpan.',
        );
      } else {
        setState(() => _localPhotoBytes = null);
        AppNotification.showError(
          context,
          title: 'Gagal Mengunggah',
          message:
              res['message'] ??
              'Terjadi kesalahan saat mengunggah foto profil.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _localPhotoBytes = null;
      });
      AppNotification.showError(
        context,
        title: 'Kesalahan',
        message: 'Gagal memilih atau mengunggah gambar: $e',
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _getProfileResult() {
    return {
      'nama_pengguna': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'no_hp': _phoneController.text.trim(),
      if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) ...{
        'foto_profil_url': _currentPhotoUrl,
        'foto_profil': _currentPhotoUrl,
      },
    };
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    String phone = _phoneController.text.trim();

    if (name.isEmpty) {
      AppNotification.showError(
        context,
        title: 'Form Belum Lengkap',
        message: 'Nama lengkap wajib diisi.',
      );
      return;
    }

    if (email.isEmpty || !email.contains('@')) {
      AppNotification.showError(
        context,
        title: 'Email Tidak Valid',
        message: 'Masukkan alamat email yang valid.',
      );
      return;
    }

    if (phone.isEmpty) {
      AppNotification.showError(
        context,
        title: 'Form Belum Lengkap',
        message: 'Nomor telepon wajib diisi.',
      );
      return;
    }

    // Normalisasi format nomor telepon
    String cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanDigits.startsWith('62')) {
      cleanDigits = cleanDigits.substring(2);
    } else if (cleanDigits.startsWith('0')) {
      cleanDigits = cleanDigits.substring(1);
    }
    final formattedPhone = '0$cleanDigits';

    setState(() => _isSaving = true);

    // Kirim data pembaruan profil ke database backend
    final result = await AuthService.updateProfile(
      name: name,
      email: email,
      phone: formattedPhone,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (result['success'] == true) {
      AppNotification.showSuccess(
        context,
        title: 'Berhasil Disimpan',
        message:
            result['message']?.toString() ??
            'Perubahan profil Anda berhasil disimpan ke database.',
      );

      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;

      final userResult = _getProfileResult();
      if (result['user'] is Map) {
        userResult.addAll(Map<String, dynamic>.from(result['user']));
      }
      if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
        userResult['foto_profil_url'] = _currentPhotoUrl;
        userResult['foto_profil'] = _currentPhotoUrl;
      }

      Navigator.pop(context, userResult);
    } else {
      AppNotification.showError(
        context,
        title: 'Gagal Menyimpan',
        message:
            result['message']?.toString() ??
            'Terjadi kesalahan saat menyimpan ke database.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, _getProfileResult());
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context, _getProfileResult()),
          ),
          title: const ManropeFont(
            'Profile Settings',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        body: Stack(
          children: [
            // Soft gradient banner di background atas
            Container(
              height: 140,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFD4ECE8), Color(0xFFF8FAFC)],
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isWide = constraints.maxWidth >= 600;

                  return SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 24 : 20,
                            vertical: isWide ? 24 : 16,
                          ),
                          child: Column(
                            children: [
                              // Card Foto Profil & Nama
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 24,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                    width: 0.9,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    // Avatar dengan Tombol Ganti Foto
                                    Builder(
                                      builder: (context) {
                                        ImageProvider avatarImage;
                                        if (_localPhotoBytes != null) {
                                          avatarImage = MemoryImage(
                                            _localPhotoBytes!,
                                          );
                                        } else if (_currentPhotoUrl != null &&
                                            _currentPhotoUrl!.isNotEmpty) {
                                          avatarImage = NetworkImage(
                                            AuthService.getAvatarUrl(
                                              _currentPhotoUrl,
                                            ),
                                          );
                                        } else {
                                          avatarImage = const AssetImage(
                                            'assets/images/profile.jpg',
                                          );
                                        }

                                        return Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Container(
                                              width: 96,
                                              height: 96,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: const Color(0xFFE2E8F0),
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 3.5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.08,
                                                        ),
                                                    blurRadius: 10,
                                                    offset: const Offset(0, 3),
                                                  ),
                                                ],
                                                image: DecorationImage(
                                                  image: avatarImage,
                                                  fit: BoxFit.cover,
                                                  alignment:
                                                      Alignment.topCenter,
                                                  onError: (_, __) {},
                                                ),
                                              ),
                                              child: _isUploadingPhoto
                                                  ? Container(
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: const Center(
                                                        child: SizedBox(
                                                          width: 28,
                                                          height: 28,
                                                          child:
                                                              CircularProgressIndicator(
                                                                color: Colors
                                                                    .white,
                                                                strokeWidth:
                                                                    2.5,
                                                              ),
                                                        ),
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                            Positioned(
                                              bottom: 0,
                                              right: 0,
                                              child: GestureDetector(
                                                onTap: _isUploadingPhoto
                                                    ? null
                                                    : _pickImageFromGallery,
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    7,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Colors.white,
                                                      width: 2.5,
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.15,
                                                            ),
                                                        blurRadius: 6,
                                                        offset: const Offset(
                                                          0,
                                                          2,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Icon(
                                                    Icons.camera_alt_outlined,
                                                    size: 16,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    ManropeFont(
                                      _nameController.text.isNotEmpty
                                          ? _nameController.text
                                          : widget.initialName,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    ManropeFont(
                                      _emailController.text.isNotEmpty
                                          ? _emailController.text
                                          : widget.initialEmail,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    const Divider(
                                      color: Color(0xFFF1F5F9),
                                      thickness: 1,
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Card Informasi Pribadi
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                    width: 0.9,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const ManropeFont(
                                      'Informasi Pribadi',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 18),

                                    // Nama Lengkap *
                                    ProfileTextField(
                                      label: 'Nama Lengkap',
                                      isRequired: true,
                                      controller: _nameController,
                                      hintText: 'Nama lengkap Anda',
                                      onChanged: (_) => setState(() {}),
                                    ),

                                    const SizedBox(height: 16),

                                    // Alamat Email *
                                    ProfileTextField(
                                      label: 'Alamat Email',
                                      isRequired: true,
                                      controller: _emailController,
                                      hintText: 'contoh@gmail.com',
                                      keyboardType: TextInputType.emailAddress,
                                      onChanged: (_) => setState(() {}),
                                    ),

                                    const SizedBox(height: 16),

                                    // Nomor Telepon *
                                    ProfileTextField(
                                      label: 'Nomor Telepon',
                                      isRequired: true,
                                      controller: _phoneController,
                                      hintText: '812-7890-8821',
                                      keyboardType: TextInputType.phone,
                                      prefix: Container(
                                        margin: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFCBD5E1),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '🇮🇩',
                                              style: TextStyle(fontSize: 13),
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              '+62',
                                              style: TextStyle(
                                                fontFamily: 'Manrope',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Security Badge Notice
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 15,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 6),
                                  ManropeFont(
                                    'Data Anda terenkripsi dan disimpan dengan aman.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              // Tombol Simpan Perubahan
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: _isSaving ? null : _handleSave,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: _isSaving
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.2,
                                          ),
                                        )
                                      : const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.save_outlined,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 8),
                                            ManropeFont(
                                              'Simpan Perubahan',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),

                              const SizedBox(height: 12),

                              // Tombol Batalkan Perubahan
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(context, _getProfileResult()),
                                child: const ManropeFont(
                                  'Batalkan Perubahan',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

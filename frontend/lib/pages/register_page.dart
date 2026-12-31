import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frontend/components/app_notification.dart';
import 'package:frontend/components/font/bebas_neue_font.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/components/google_button/google_web_button_stub.dart'
    if (dart.library.js_interop) 'package:frontend/components/google_button/google_web_button_web.dart';
import 'package:frontend/components/text_field_v1.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/pages/home_page.dart';
import 'package:frontend/pages/login_page.dart';
import 'package:frontend/services/auth/register_services.dart';
import 'package:frontend/services/auth_service.dart' as google_auth;
import 'package:google_sign_in/google_sign_in.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  bool _isHovered = false;
  bool isBellHovered = false;
  bool _isLoading = false;

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  String? nameError;
  String? emailError;
  String? phoneError;
  String? passwordError;
  String? confirmPasswordError;

  final AuthService authService = AuthService();

  Future<void> register() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final phone = phoneController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    final emailRegex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,4}$');

    setState(() {
      nameError = name.isEmpty ? 'Nama lengkap wajib diisi' : null;

      if (email.isEmpty) {
        emailError = 'Alamat email wajib diisi';
      } else if (!emailRegex.hasMatch(email)) {
        emailError = 'Format email tidak valid';
      } else {
        emailError = null;
      }

      phoneError = phone.isEmpty ? 'Nomor telepon wajib diisi' : null;

      if (password.isEmpty) {
        passwordError = 'Kata sandi wajib diisi';
      } else if (password.length < 8) {
        passwordError = 'Kata sandi minimal 8 karakter';
      } else {
        passwordError = null;
      }

      if (confirmPassword.isEmpty) {
        confirmPasswordError = 'Konfirmasi kata sandi wajib diisi';
      } else if (confirmPassword != password) {
        confirmPasswordError = 'Konfirmasi kata sandi tidak cocok';
      } else {
        confirmPasswordError = null;
      }
    });

    if (nameError != null ||
        emailError != null ||
        phoneError != null ||
        passwordError != null ||
        confirmPasswordError != null) {
      AppNotification.showError(
        context,
        title: 'Form Belum Lengkap',
        message: 'Silakan lengkapi kolom yang ditandai merah.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await authService.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        passwordConfirmation: confirmPassword,
      );

      final statusCode = result['statusCode'];
      final data = result['data'];

      if (statusCode == 422) {
        final errors = data['errors'] as Map<String, dynamic>?;

        String? parseError(dynamic fieldError) {
          if (fieldError == null) return null;
          final msg = (fieldError is List && fieldError.isNotEmpty)
              ? fieldError[0].toString()
              : fieldError.toString();
          if (msg.contains('already been taken')) {
            return 'Sudah terdaftar. Silakan gunakan yang lain.';
          }
          if (msg.contains('must be at least')) {
            return 'Minimal 8 karakter.';
          }
          if (msg.contains('confirmation does not match')) {
            return 'Konfirmasi kata sandi tidak cocok.';
          }
          return msg;
        }

        setState(() {
          nameError = parseError(errors?['name']);
          emailError = parseError(errors?['email']);
          phoneError = parseError(errors?['phone']);
          passwordError = parseError(errors?['password']);
          confirmPasswordError = parseError(errors?['password_confirmation']);
          _isLoading = false;
        });

        if (!mounted) return;
        AppNotification.showError(
          context,
          title: 'Registrasi Ditolak',
          message: 'Email atau nomor telepon sudah terdaftar.',
        );

        return;
      }

      if (statusCode == 201) {
        if (!mounted) return;

        setState(() => _isLoading = false);

        AppNotification.showSuccess(
          context,
          title: 'Akun Berhasil Dibuat!',
          message: 'Pendaftaran sukses. Mengalihkan ke halaman masuk...',
        );

        await Future.delayed(const Duration(milliseconds: 900));

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );

        return;
      }

      setState(() => _isLoading = false);

      String msg =
          data['message']?.toString() ?? 'Terjadi kesalahan saat pendaftaran.';
      if (msg.contains('SQLSTATE') || msg.contains('2002')) {
        msg =
            'Gagal terhubung ke database. Pastikan database MySQL (Laragon/XAMPP) sudah dijalankan.';
      }
      if (mounted) {
        AppNotification.showError(
          context,
          title: 'Pendaftaran Gagal',
          message: msg,
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      AppNotification.showError(
        context,
        title: 'Koneksi Terputus',
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleAuthSubscription;

  @override
  void initState() {
    super.initState();
    _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      await google_auth.AuthService.initializeGoogleSignIn();

      if (!mounted || !kIsWeb) return;

      _googleAuthSubscription = GoogleSignIn.instance.authenticationEvents
          .listen(
            (event) {
              if (event is GoogleSignInAuthenticationEventSignIn) {
                final idToken = event.user.authentication.idToken;

                if (idToken == null || idToken.isEmpty) {
                  _showGoogleError('ID Token Google tidak ditemukan.');
                  return;
                }

                _handleGoogleIdToken(idToken);
              }
            },
            onError: (Object error) {
              debugPrint('Google Register Error: $error');
              _showGoogleError('Autentikasi Google gagal.');
            },
          );
    } catch (e) {
      debugPrint('Google Initialization Error: $e');

      if (mounted) {
        _showGoogleError('Gagal menginisialisasi Google Sign-In.');
      }
    }
  }

  @override
  void dispose() {
    _googleAuthSubscription?.cancel();

    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    super.dispose();
  }

  // Google Sign-In Android
  Future<void> _handleGoogleRegister() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    final result = await google_auth.AuthService.loginWithGoogle();

    await _completeGoogleRegister(result);
  }

  // Google Sign-In Web
  Future<void> _handleGoogleIdToken(String idToken) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    final result = await google_auth.AuthService.loginWithGoogleIdToken(
      idToken,
    );

    await _completeGoogleRegister(result);
  }

  // Proses hasil autentikasi
  Future<void> _completeGoogleRegister(google_auth.AuthResult result) async {
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result.success) {
      AppNotification.showSuccess(
        context,
        title: 'Registrasi Berhasil',
        message: 'Akun Google berhasil terhubung dengan SmartTrip!',
      );

      await Future.delayed(const Duration(milliseconds: 700));

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomePage(isGuest: false)),
      );
    } else {
      AppNotification.showError(
        context,
        title: 'Registrasi Google Gagal',
        message: result.errorMessage ?? 'Silakan coba kembali.',
      );
    }
  }

  void _showGoogleError(String message) {
    if (!mounted) return;

    setState(() => _isLoading = false);

    AppNotification.showError(
      context,
      title: 'Registrasi Google Gagal',
      message: message,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 600;

        return Scaffold(
          backgroundColor: isWide ? const Color(0xFFF8FAFC) : Colors.white,
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: isWide ? 1 : 4,
            shadowColor: Colors.black26,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: 60,
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 25,
                          height: 25,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(100),
                            image: const DecorationImage(
                              image: AssetImage('assets/icon_apps.png'),
                              fit: BoxFit.contain,
                              alignment: Alignment.topCenter,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        BebasNeueFont(
                          'Smart',
                          style: const TextStyle(
                            fontSize: 35,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        BebasNeueFont(
                          'Trip',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 35,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                MouseRegion(
                  onEnter: (_) => setState(() => isBellHovered = true),
                  onExit: (_) => setState(() => isBellHovered = false),
                  child: IconButton(
                    onPressed: () {},
                    icon: Icon(
                      isBellHovered
                          ? CupertinoIcons.question_circle_fill
                          : CupertinoIcons.question_circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 20,
                  vertical: isWide ? 28 : 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: double.infinity,
                            height: isWide ? 260 : 320,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              image: const DecorationImage(
                                image: AssetImage('assets/images/banner1.jpeg'),
                                fit: BoxFit.cover,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              height: isWide ? 150 : 180,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: 0),
                                    Colors.white.withValues(alpha: 0.5),
                                    Colors.white,
                                  ],
                                  stops: const [0, 0.1, 0.2],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  ManropeFont(
                                    "SELAMAT DATANG KEMBALI DI SMARTTRIP",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: isWide ? 20 : 24,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const ManropeFont(
                                    "Masuk untuk melanjutkan perencanaan liburan dan mengakses itinerary Batam Anda.",
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: EdgeInsets.all(isWide ? 24 : 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: isWide
                              ? Border.all(color: const Color(0xFFE5E7EB))
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            AppTextField(
                              label: 'Full Name',
                              hintText: 'Your Full Name',
                              prefixIcon: Icons.person_2_outlined,
                              controller: nameController,
                              errorText: nameError,
                              onChanged: (_) {
                                if (nameError != null) {
                                  setState(() => nameError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            AppTextField(
                              label: 'Alamat Email',
                              hintText: 'nama@email.com',
                              prefixIcon: Icons.email_outlined,
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              errorText: emailError,
                              onChanged: (_) {
                                if (emailError != null) {
                                  setState(() => emailError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            AppTextField(
                              label: 'Phone Number',
                              hintText: '+62 8xx xxxx xxxx',
                              prefixIcon: Icons.phone_android_outlined,
                              controller: phoneController,
                              keyboardType: TextInputType.phone,
                              errorText: phoneError,
                              onChanged: (_) {
                                if (phoneError != null) {
                                  setState(() => phoneError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            AppTextField(
                              label: 'Kata Sandi',
                              hintText: 'Minimal 8 karakter',
                              prefixIcon: Icons.lock_outline,
                              controller: passwordController,
                              obscureText: true,
                              errorText: passwordError,
                              onChanged: (_) {
                                if (passwordError != null) {
                                  setState(() => passwordError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            AppTextField(
                              label: 'Konfirmasi Kata Sandi',
                              hintText: 'Ulangi kata sandi Anda',
                              prefixIcon: Icons.shield_outlined,
                              controller: confirmPasswordController,
                              obscureText: true,
                              errorText: confirmPasswordError,
                              onChanged: (_) {
                                if (confirmPasswordError != null) {
                                  setState(() => confirmPasswordError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : register,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.tertiary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          ManropeFont(
                                            'Buat Akun Wisatawan',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Icon(Icons.chevron_right),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ManropeFont(
                            'Sudah punya akun SmartTrip? ',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) => setState(() => _isHovered = true),
                            onExit: (_) => setState(() => _isHovered = false),
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const LoginPage(),
                                  ),
                                );
                              },
                              child: ManropeFont(
                                'Masuk Sekarang',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                  decoration: _isHovered
                                      ? TextDecoration.underline
                                      : TextDecoration.none,
                                  decorationColor: AppColors.primary,
                                  decorationThickness: 2.0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(
                            child: Divider(color: AppColors.surface),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: ManropeFont(
                              'ATAU DAFTAR LEBIH CEPAT DENGAN',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const Expanded(
                            child: Divider(color: AppColors.surface),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildGoogleButton(),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGoogleButton() {
    // Flutter Web (menggunakan conditional import)
    if (kIsWeb) {
      return buildGoogleWebButton(isLoading: _isLoading, isRegister: true);
    }

    // Android
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _isLoading ? null : _handleGoogleRegister,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.surface, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset('assets/google.svg', width: 16, height: 16),
            const SizedBox(width: 10),
            ManropeFont(
              'Register With Google',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
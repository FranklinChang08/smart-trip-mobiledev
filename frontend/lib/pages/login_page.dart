import 'dart:async';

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
import 'package:google_sign_in/google_sign_in.dart';

import '../services/auth_service.dart';
import 'home_page.dart';
import 'profile/change_password_page.dart';
import 'register_page.dart';

/// Halaman Login
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isHovered = false;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _isLoading = false;
  String? _emailError;
  String? _passwordError;

  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleAuthSubscription;

  @override
  void initState() {
    super.initState();
    _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      await AuthService.initializeGoogleSignIn();

      // Listener hanya dibutuhkan di Web.
      if (!mounted || !kIsWeb) return;

      _googleAuthSubscription = GoogleSignIn.instance.authenticationEvents
          .listen(
            (event) {
              debugPrint('Google event diterima: ${event.runtimeType}');

              if (event is GoogleSignInAuthenticationEventSignIn) {
                final idToken = event.user.authentication.idToken;

                debugPrint(
                  'ID Token tersedia: ${idToken != null && idToken.isNotEmpty}',
                );

                if (idToken == null || idToken.isEmpty) {
                  _showGoogleError('ID Token Google tidak ditemukan.');
                  return;
                }

                _handleGoogleIdToken(idToken);
              }
            },
            onError: (Object error) {
              debugPrint('Google authentication event error: $error');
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

    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final emailRegex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,4}$');

    setState(() {
      if (email.isEmpty) {
        _emailError = 'Alamat email wajib diisi';
      } else if (!emailRegex.hasMatch(email)) {
        _emailError = 'Format email tidak valid (contoh: nama@email.com)';
      } else {
        _emailError = null;
      }

      if (password.isEmpty) {
        _passwordError = 'Kata sandi wajib diisi';
      } else {
        _passwordError = null;
      }
    });

    if (_emailError != null || _passwordError != null) {
      AppNotification.showError(
        context,
        title: 'Form Belum Lengkap',
        message: 'Mohon isi email dan kata sandi Anda dengan benar.',
      );
      return;
    }

    setState(() => _isLoading = true);

    final result = await AuthService.login(email: email, password: password);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      AppNotification.showSuccess(
        context,
        title: 'Login Berhasil',
        message: 'Selamat datang kembali di SmartTrip!',
      );

      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomePage(isGuest: false)),
      );
    } else {
      final errorMsg = result.errorMessage ?? 'Login gagal.';
      final isSystemError =
          errorMsg.toLowerCase().contains('server') ||
          errorMsg.toLowerCase().contains('database') ||
          errorMsg.toLowerCase().contains('sql') ||
          errorMsg.toLowerCase().contains('koneksi') ||
          errorMsg.toLowerCase().contains('terhubung');

      setState(() {
        if (!isSystemError && errorMsg.toLowerCase().contains('email')) {
          _emailError = errorMsg;
          _passwordError = null;
        } else if (!isSystemError &&
            (errorMsg.toLowerCase().contains('sandi') ||
                errorMsg.toLowerCase().contains('password'))) {
          _passwordError = errorMsg;
          _emailError = null;
        } else {
          _emailError = null;
          _passwordError = null;
        }
      });
      AppNotification.showError(
        context,
        title: 'Gagal Masuk',
        message: errorMsg,
      );
    }
  }

  // Login Google Android
  Future<void> _handleGoogleLogin() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    final result = await AuthService.loginWithGoogle();

    await _completeGoogleLogin(result);
  }

  // Login Google Web
  Future<void> _handleGoogleIdToken(String idToken) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    final result = await AuthService.loginWithGoogleIdToken(idToken);

    await _completeGoogleLogin(result);
  }

  // Proses hasil login untuk kedua platform
  Future<void> _completeGoogleLogin(AuthResult result) async {
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result.success) {
      AppNotification.showSuccess(
        context,
        title: 'Login Berhasil',
        message: 'Berhasil masuk menggunakan akun Google!',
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
        title: 'Login Google Gagal',
        message: result.errorMessage ?? 'Silakan coba kembali.',
      );
    }
  }

  void _showGoogleError(String message) {
    if (!mounted) return;

    setState(() => _isLoading = false);

    AppNotification.showError(
      context,
      title: 'Login Google Gagal',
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
          body: SafeArea(
            child: Column(
              children: [
                _buildAppBar(isWide: isWide),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.symmetric(
                        horizontal: isWide ? 24 : 0,
                        vertical: isWide ? 20 : 0,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 32 : 24,
                            vertical: isWide ? 28 : 8,
                          ),
                          decoration: isWide
                              ? BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFE5E7EB),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                )
                              : null,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isWide) const SizedBox(height: 8),
                              _buildLogoHero(),
                              const SizedBox(height: 16),
                              _buildWelcomeTitle(),
                              const SizedBox(height: 24),
                              _buildEmailInput(),
                              const SizedBox(height: 16),
                              _buildPasswordInput(),
                              const SizedBox(height: 12),
                              _buildRememberAndForgotRow(),
                              const SizedBox(height: 20),
                              _buildPrimaryLoginButton(),
                              const SizedBox(height: 18),
                              _buildDivider(),
                              const SizedBox(height: 16),
                              _buildGoogleButton(),
                              const SizedBox(height: 12),
                              _buildGuestButton(),
                              const SizedBox(height: 24),
                              _buildRegisterRow(),
                              if (!isWide) const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _buildSecurityFooter(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppBar({required bool isWide}) {
    return Container(
      color: isWide ? Colors.white : Colors.transparent,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 16 : 8, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          ),
          Row(
            children: [
              Image.asset(
                'assets/images/logo_smarttrip.png',
                width: 24,
                height: 24,
              ),
              const SizedBox(width: 8),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BebasNeueFont(
                    'Smart',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  BebasNeueFont(
                    'Trip',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.help_outline, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoHero() {
    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 125,
          height: 125,
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 20,
                spreadRadius: 3,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(18),
          child: ClipOval(
            child: Image.asset(
              'assets/images/logo_smarttrip.png',
              fit: BoxFit.contain,
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.textPrimary, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 4,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 6),
                ManropeFont(
                  '1.1301° N, 104.0529° E',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWelcomeTitle() {
    return const Column(
      children: [
        ManropeFont(
          'Selamat Datang Kembali di\nSmartTrip',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            height: 1.25,
          ),
        ),
      ],
    );
  }

  Widget _buildEmailInput() {
    return AppTextField(
      label: 'Alamat Email',
      hintText: 'nama@email.com',
      prefixIcon: Icons.email_outlined,
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      errorText: _emailError,
      onChanged: (_) {
        if (_emailError != null) {
          setState(() => _emailError = null);
        }
      },
    );
  }

  Widget _buildPasswordInput() {
    return AppTextField(
      label: 'Kata Sandi',
      hintText: 'Masukkan kata sandi',
      prefixIcon: Icons.lock_outline,
      controller: _passwordController,
      obscureText: _obscurePassword,
      errorText: _passwordError,
      suffixIcon: _obscurePassword
          ? Icons.visibility_outlined
          : Icons.visibility_off_outlined,
      onSuffixTap: () => setState(() => _obscurePassword = !_obscurePassword),
      onChanged: (_) {
        if (_passwordError != null) {
          setState(() => _passwordError = null);
        }
      },
    );
  }

  Widget _buildRememberAndForgotRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 20,
              width: 20,
              child: Checkbox(
                value: _rememberMe,
                activeColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: const BorderSide(color: AppColors.surface, width: 1.5),
                onChanged: (val) => setState(() => _rememberMe = val ?? false),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _rememberMe = !_rememberMe),
              child: ManropeFont(
                'Ingat saya',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChangePasswordPage(isForgotPassword: true),
              ),
            );
          },
          child: ManropeFont(
            'Lupa Kata Sandi?',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.secondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryLoginButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.tertiary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.tertiary.withValues(alpha: 0.6),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ManropeFont(
                    'Masuk ke SmartTrip',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 18),
                ],
              ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.surface)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ManropeFont(
            'Atau masuk dengan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.surface)),
      ],
    );
  }

  Widget _buildGoogleButton() {
    // Khusus Flutter Web (menggunakan conditional import)
    if (kIsWeb) {
      return buildGoogleWebButton(isLoading: _isLoading);
    }

    // Khusus Android
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _isLoading ? null : _handleGoogleLogin,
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
              'Login Dengan Google',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () async {
          await AuthService.clearToken();
          await AuthService.clearUser();

          if (!context.mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const HomePage(isGuest: true)),
          );
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.primary.withValues(alpha: 0.06),
          foregroundColor: AppColors.primary,
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.25),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.explore_outlined, size: 18),
        label: ManropeFont(
          'Masuk sebagai Tamu (Eksplorasi Dulu)',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildRegisterRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ManropeFont(
          'Belum punya akun SmartTrip? ',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const RegisterPage()),
              );
            },
            child: ManropeFont(
              'Daftar Sekarang',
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
    );
  }

  Widget _buildSecurityFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: const Border(top: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.verified_user_rounded,
            size: 15,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          ManropeFont(
            'Data dan privasi Anda terenkripsi aman',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

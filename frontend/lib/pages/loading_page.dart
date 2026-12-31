import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:frontend/components/font/bebas_neue_font.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/pages/login_page.dart';

class LoadingPage extends StatefulWidget {
  const LoadingPage({super.key});

  @override
  State<LoadingPage> createState() => _LoadingPageState();
}

class _LoadingPageState extends State<LoadingPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void startJourney() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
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
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWide ? 480 : double.infinity,
                ),
                child: Container(
                  margin: isWide
                      ? const EdgeInsets.symmetric(horizontal: 24, vertical: 32)
                      : EdgeInsets.zero,
                  padding: isWide
                      ? const EdgeInsets.fromLTRB(28, 36, 28, 28)
                      : EdgeInsets.zero,
                  decoration: isWide
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        )
                      : null,
                  child: Column(
                    mainAxisSize: isWide ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      if (isWide)
                        _buildHeroContent()
                      else
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              child: _buildHeroContent(),
                            ),
                          ),
                        ),
                      if (isWide) const SizedBox(height: 36),
                      _buildProgressCard(isWide: isWide),
                      _buildStartButton(isWide: isWide),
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

  Widget _buildHeroContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 125,
              height: 125,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.2),
                    spreadRadius: 10,
                    blurRadius: 10,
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
              bottom: -15,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(50),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      spreadRadius: 5,
                      blurRadius: 10,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Container(
                      width: 5,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.tertiary,
                        borderRadius: BorderRadius.circular(50),
                      ),
                    ),
                    const Column(
                      children: [
                        ManropeFont(
                          '1.1301° N',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        ManropeFont(
                          '104.0529° E',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 50),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF89F5E7).withValues(alpha: 0.16),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.16),
            ),
            borderRadius: BorderRadius.circular(50),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              const Icon(
                CupertinoIcons.compass,
                color: AppColors.primary,
                size: 18,
              ),
              const ManropeFont(
                'Batam',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const ManropeFont(
                'Kepulauan Riau',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BebasNeueFont(
                  'Smart',
                  style: TextStyle(
                    fontSize: 50,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                BebasNeueFont(
                  'Trip',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 50,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Transform.translate(
              offset: const Offset(0, -14),
              child: const ManropeFont(
                'Smart Travel Recommendation',
                style: TextStyle(
                  color: AppColors.secondary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(
              width: 320,
              child: ManropeFont(
                'Eksplorasi cerdas pesona bahari, resor tepi laut, '
                'dan kuliner legendaris Batam dalam satu genggaman.',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 36),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildTagChip('Seafood Khas'),
                _buildTagChip('Island Hop'),
                _buildTagChip('Rute Cerdas'),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTagChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ManropeFont(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildProgressCard({required bool isWide}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 0 : 20),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = (_controller.value * 100).round();
          final isCompleted = _controller.isCompleted;

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ManropeFont(
                      isCompleted
                          ? 'Siap memulai perjalanan'
                          : 'Menyiapkan perjalanan...',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    ManropeFont(
                      '$progress%',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(50),
                  child: LinearProgressIndicator(
                    value: _controller.value,
                    minHeight: 8,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStartButton({required bool isWide}) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final isCompleted = _controller.isCompleted;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            isWide ? 0 : 20,
            12,
            isWide ? 0 : 20,
            isWide ? 0 : 20,
          ),
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: isCompleted ? startJourney : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.tertiary,
                disabledBackgroundColor: Colors.grey.shade200,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.grey.shade500,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ManropeFont(
                    'Mulai Perjalanan',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: isCompleted ? Colors.white : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    CupertinoIcons.arrow_right,
                    size: 20,
                    color: isCompleted ? Colors.white : Colors.grey.shade400,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
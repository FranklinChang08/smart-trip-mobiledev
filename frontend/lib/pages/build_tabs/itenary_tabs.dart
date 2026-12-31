import 'package:flutter/material.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/components/trip_plan/trip_plan_models.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/pages/create_trip_plan_page.dart';
import 'package:frontend/pages/trip_itinerary_page.dart';
import 'package:frontend/services/trip_plan_service.dart';

class TripItineraryTab extends StatefulWidget {
  final bool isGuest;
  final VoidCallback? onLoginPrompt;

  const TripItineraryTab({super.key, this.isGuest = false, this.onLoginPrompt});

  @override
  State<TripItineraryTab> createState() => _TripItineraryTabState();
}

class _TripItineraryTabState extends State<TripItineraryTab> {
  List<SavedTripPlan> _allPlans = [];
  SavedTripPlan? _activePlan;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    setState(() => _isLoading = true);

    try {
      final plans = await TripPlanService.getAllTripPlans();

      SavedTripPlan? active;

      if (plans.isNotEmpty) {
        active = plans.firstWhere((p) => p.isActive, orElse: () => plans.first);
      }

      if (mounted) {
        setState(() {
          _allPlans = plans;
          _activePlan = active;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openCreateTripPlan() async {
    if (widget.isGuest) {
      if (widget.onLoginPrompt != null) {
        widget.onLoginPrompt!();
      }
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateTripPlanPage()),
    );

    if (result == true || result != null) {
      await _loadPlans();
    }
  }

  void _openTripDetail(SavedTripPlan plan) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TripItineraryPage(
          planId: plan.id,
          tripName: plan.tripName,
          startDate: plan.startDate,
          endDate: plan.endDate,
          startLocation: plan.startLocation,
          budget: plan.budget,
          selectedThemes: plan.selectedThemes,
          selectedAreas: plan.selectedAreas,
          notes: plan.notes,
          isDraft: plan.isDraft,
          initialHariPerjalanan: plan.hariPerjalanan,
        ),
      ),
    ).then((_) => _loadPlans());
  }

  Future<void> _setActivePlan(String planId) async {
    await TripPlanService.setActivePlan(planId);
    await _loadPlans();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rencana perjalanan berhasil diaktifkan!'),
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _confirmDeletePlan(SavedTripPlan plan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Rencana?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${plan.tripName}" dari riwayat rencana perjalanan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await TripPlanService.deleteTripPlan(plan.id);
      await _loadPlans();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Rencana "${plan.tripName}" berhasil dihapus.'),
            backgroundColor: Colors.black87,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final SavedTripPlan? heroPlan =
        _activePlan ?? (_allPlans.isNotEmpty ? _allPlans.first : null);
    final otherPlans = heroPlan != null
        ? _allPlans.where((p) => p.id != heroPlan.id).toList()
        : <SavedTripPlan>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final int crossAxisCount = width >= 1024
            ? 3 // Desktop: 3 kolom
            : width >= 600
                ? 2 // Tablet: 2 kolom
                : 1; // Mobile: 1 kolom
        final bool isWide = crossAxisCount > 1;
        final double horizontalPadding = isWide ? 24 : 20;

        return RefreshIndicator(
          onRefresh: _loadPlans,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      const ManropeFont(
                        'Rencana Perjalanan',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (_isLoading)
                        _buildLoadingState()
                      else if (_allPlans.isEmpty || heroPlan == null)
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: EmptyTripPlanView(
                              onCreatePlan: _openCreateTripPlan,
                              isGuest: widget.isGuest,
                            ),
                          ),
                        )
                      else ...[
                        _buildHeroPlanCard(heroPlan),
                        if (otherPlans.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          _buildOtherPlansSection(
                            otherPlans,
                            crossAxisCount: crossAxisCount,
                          ),
                        ],
                      ],

                      const SizedBox(height: 90),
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

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: const Column(
        children: [
          CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation(AppColors.primary),
          ),
          SizedBox(height: 14),
          ManropeFont(
            'Menghubungkan ke basis data...',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPlanCard(SavedTripPlan heroPlan) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner hero
          Container(
            height: 110,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF1E293B),
                  AppColors.primary.withValues(alpha: 0.85),
                ],
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            heroPlan.durationLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: heroPlan.isDraft
                            ? const Color(0xFFD97706)
                            : (heroPlan.isActive
                                ? const Color(0xFFC05400)
                                : Colors.blueGrey),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        heroPlan.isDraft
                            ? 'Draf'
                            : (heroPlan.isActive ? 'Aktif' : 'Tersimpan'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                ManropeFont(
                  heroPlan.tripName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          // Ringkasan rencana
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Mulai dari: ${heroPlan.startLocation}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.map_outlined,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Rute: ${heroPlan.routeLabel}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Estimasi Anggaran: ${heroPlan.budget.startsWith('Rp') ? heroPlan.budget : 'Rp ${heroPlan.budget}'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Tombol buka itinerary
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _openTripDetail(heroPlan),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.timeline, size: 16),
                        SizedBox(width: 8),
                        ManropeFont(
                          'Buka Susunan Itinerary',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward, size: 15),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtherPlanCard(SavedTripPlan p, {bool isGrid = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isGrid ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ManropeFont(
                      p.tripName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (p.isDraft) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Draf',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      p.durationLabel,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    onSelected: (val) {
                      if (val == 'activate') {
                        _setActivePlan(p.id);
                      } else if (val == 'delete') {
                        _confirmDeletePlan(p);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'activate',
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Text('Jadikan Rencana Aktif'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: Colors.red,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Hapus Rencana',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Mulai: ${p.startLocation} • Rute: ${p.routeLabel}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.grey.shade600,
                ),
                maxLines: isGrid ? 2 : 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  p.budget.startsWith('Rp') ? p.budget : 'Rp ${p.budget}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openTripDetail(p),
                icon: const Icon(Icons.arrow_forward, size: 14),
                label: const Text(
                  'Buka Itinerary',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOtherPlansSection(
    List<SavedTripPlan> otherPlans, {
    required int crossAxisCount,
  }) {
    final bool isGrid = crossAxisCount > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const ManropeFont(
              'Riwayat Rencana Lainnya',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              '${otherPlans.length} Rencana',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isGrid)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: otherPlans.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              mainAxisExtent: 175,
            ),
            itemBuilder: (context, index) =>
                _buildOtherPlanCard(otherPlans[index], isGrid: true),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: otherPlans.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _buildOtherPlanCard(otherPlans[index], isGrid: false),
          ),
      ],
    );
  }
}

class EmptyTripPlanView extends StatelessWidget {
  final VoidCallback? onCreatePlan;
  final bool isGuest;

  const EmptyTripPlanView({super.key, this.onCreatePlan, this.isGuest = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Ikon badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFE6F7F5),
                  border: Border.all(
                    color: const Color(0xFF99F6E4),
                    width: 1.5,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.luggage_outlined,
                    color: Color(0xFF0F766E),
                    size: 42,
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.2),
                  ),
                  child: const Center(
                    child: Icon(Icons.add, color: Colors.white, size: 16),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Judul
          const ManropeFont(
            'Belum Ada Rencana Perjalanan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 8),

          // Deskripsi
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: ManropeFont(
              'Anda belum memiliki rencana perjalanan yang tersimpan. Ayo buat rencana liburan cerdas Anda di Batam sekarang!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Ringkasan fitur
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              children: [
                _BenefitRow(
                  icon: Icons.auto_awesome,
                  color: Color(0xFFC05400),
                  text: 'Rekomendasi rute cerdas & terorganisir',
                ),
                SizedBox(height: 10),
                _BenefitRow(
                  icon: Icons.restaurant_menu_rounded,
                  color: Color(0xFF0F766E),
                  text: 'Pilihan kuliner & destinasi terbaik Batam',
                ),
                SizedBox(height: 10),
                _BenefitRow(
                  icon: Icons.account_balance_wallet_outlined,
                  color: Color(0xFF0284C7),
                  text: 'Estimasi anggaran liburan yang fleksibel',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _BenefitRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Center(child: Icon(icon, size: 13, color: color)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ManropeFont(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
import 'package:flutter/material.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/components/trip_plan/trip_plan_models.dart';

/// Mengisi Preferensi Perjalanan (Minat Wisata dan Kuliner)
class TripStep2Form extends StatefulWidget {
  final Set<String> selectedThemes;
  final List<TripThemeModel> availableThemes;
  final bool isHalalOnly;
  final bool isSeafoodSpecialist;
  final ValueChanged<String> onToggleTheme;
  final ValueChanged<bool> onToggleHalal;
  final ValueChanged<bool> onToggleSeafood;

  final Set<String>? selectedVisitTimes;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final ValueChanged<String>? onToggleVisitTime;
  final VoidCallback? onPickStartTime;
  final VoidCallback? onPickEndTime;
  final VoidCallback? onGenerateRecommendations;
  final VoidCallback? onSaveAsDraft;
  final VoidCallback? onSubmitPlan;

  const TripStep2Form({
    super.key,
    required this.selectedThemes,
    this.availableThemes = kTripThemes,
    required this.isHalalOnly,
    required this.isSeafoodSpecialist,
    required this.onToggleTheme,
    required this.onToggleHalal,
    required this.onToggleSeafood,
    this.selectedVisitTimes,
    this.startTime,
    this.endTime,
    this.onToggleVisitTime,
    this.onPickStartTime,
    this.onPickEndTime,
    this.onGenerateRecommendations,
    this.onSaveAsDraft,
    this.onSubmitPlan,
  });

  @override
  State<TripStep2Form> createState() => _TripStep2FormState();
}

class _TripStep2FormState extends State<TripStep2Form> {
  final TextEditingController _themeSearchController = TextEditingController();
  String _themeSearchQuery = '';
  String _selectedTypeFilter = 'Semua';

  @override
  void dispose() {
    _themeSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStep2Banner(),
        const SizedBox(height: 16),
        _buildThemesSection(),
        const SizedBox(height: 16),
        _buildFoodPreferencesSection(),
        const SizedBox(height: 16),
        _buildActionChoiceContainer(),
        const SizedBox(height: 24),
      ],
    );
  }

  /// Container 2: Pilihan Pembuatan Rencana (Rekomendasi AI vs Tambah Destinasi ke Draf)
  Widget _buildActionChoiceContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ManropeFont(
                      'Pilihan Pembuatan Rencana',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pilih generate otomatis dengan AI atau buat draf manual',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Pilihan 1: Generate Rekomendasi AI
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: borderGradientLight(),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome, size: 12, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'REKOMENDASI AI',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Langsung Dapatkan Rekomendasi Destinasi',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'AI SmartTrip akan otomatis menyusun rute wisata, restoran, dan jam kunjungan optimal berdasarkan preferensi Anda.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: widget.onGenerateRecommendations,
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text(
                      'Dapatkan Rekomendasi AI',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Pilihan 2: Tambah Destinasi ke Draf (Manual)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade700,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_note_rounded, size: 13, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'KUSTOM MANUAL',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Simpan Draf & Pilih Tempat Sendiri',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Membuat draf rencana perjalanan kosong dengan titik awal & akhir yang dapat disesuaikan per hari.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onSaveAsDraft,
                    icon: const Icon(Icons.note_add_outlined, size: 16, color: AppColors.primary),
                    label: const Text(
                      'Tambah Destinasi ke Draf',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: AppColors.primary, width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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

  Gradient borderGradientLight() {
    return LinearGradient(
      colors: [
        AppColors.primary.withValues(alpha: 0.08),
        AppColors.primary.withValues(alpha: 0.02),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  Widget _buildStep2Banner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.tune,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Preferensi Liburan Batam',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Tentukan minat wisata & restoran serta preferensi kuliner Anda. Kecamatan akan menyesuaikan otomatis dengan destinasi yang dipilih pada itinerary.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // Bagian Pilihan Minat Wisata & Restoran (Tampilan inline seperti Tambah Destinasi)
  Widget _buildThemesSection() {
    final filteredThemes = widget.availableThemes.where((theme) {
      final matchesSearch = _themeSearchQuery.isEmpty ||
          theme.title.toLowerCase().contains(_themeSearchQuery.toLowerCase()) ||
          theme.desc.toLowerCase().contains(_themeSearchQuery.toLowerCase());

      final matchesType = _selectedTypeFilter == 'Semua' ||
          (_selectedTypeFilter == 'Wisata' && theme.type == 'wisata') ||
          (_selectedTypeFilter == 'Restoran' && theme.type == 'restoran');

      return matchesSearch && matchesType;
    }).toList();

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildSectionTitle(
                  icon: Icons.interests_outlined,
                  title: 'Minat Wisata & Restoran',
                  isRequired: true,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${widget.selectedThemes.length} dipilih',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih minimal 1 kategori wisata atau restoran yang Anda minati.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),

          // Kotak Pencarian (selalu tampil agar mudah cari jika data banyak)
          TextField(
            controller: _themeSearchController,
            onChanged: (val) =>
                setState(() => _themeSearchQuery = val.trim()),
            style: const TextStyle(
                fontSize: 12.5, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Cari kategori wisata atau restoran...',
              hintStyle:
                  const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              prefixIcon: const Icon(Icons.search,
                  size: 19, color: AppColors.primary),
              suffixIcon: _themeSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 17),
                      onPressed: () {
                        _themeSearchController.clear();
                        setState(() => _themeSearchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Filter Tab: Semua / Wisata / Restoran (seperti Tambah Destinasi)
          Row(
            children: ['Semua', 'Wisata', 'Restoran'].map((tab) {
              final isTabSelected = _selectedTypeFilter == tab;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(
                    tab,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          isTabSelected ? FontWeight.bold : FontWeight.w500,
                      color:
                          isTabSelected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  selected: isTabSelected,
                  onSelected: (_) {
                    setState(() => _selectedTypeFilter = tab);
                  },
                  backgroundColor: const Color(0xFFF1F5F9),
                  selectedColor: AppColors.primary,
                  checkmarkColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  showCheckmark: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          // Daftar Kartu Kategori Inline (Scrollable jika data banyak)
          if (filteredThemes.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 32,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kategori tidak ditemukan',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                primary: false,
                itemCount: filteredThemes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final theme = filteredThemes[idx];
                  final isSelected =
                      widget.selectedThemes.contains(theme.title);
                  final isRestoran = theme.type == 'restoran';

                  return InkWell(
                    onTap: () => widget.onToggleTheme(theme.title),
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.06)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : const Color(0xFFE2E8F0),
                          width: isSelected ? 1.3 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  theme.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${isRestoran ? 'Restoran' : 'Wisata'} • ${theme.desc}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isSelected ? 'Dipilih' : '+ Pilih',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  // Preferensi Kuliner (is_halal & is_seafood)
  Widget _buildFoodPreferencesSection() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            icon: Icons.restaurant_menu_outlined,
            title: 'Preferensi Kuliner & Makanan',
          ),
          const SizedBox(height: 4),
          const Text(
            'Sesuaikan preferensi santap makanan selama agenda liburan Anda.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          _buildSwitchRow(
            title: 'Utamakan Makanan Halal Bersertifikat',
            subtitle:
                'Prioritaskan rekomendasi restoran, kafe & kedai kuliner halal',
            value: widget.isHalalOnly,
            onChanged: widget.onToggleHalal,
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _buildSwitchRow(
            title: 'Sertakan Restoran Kelong Seafood Terapung',
            subtitle:
                'Pengalaman bersantap seafood segar pesisir laut khas Batam',
            value: widget.isSeafoodSpecialist,
            onChanged: widget.onToggleSeafood,
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          activeTrackColor: AppColors.primary.withValues(alpha: 0.5),
          activeThumbColor: AppColors.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }


  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
    bool isRequired = false,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary, size: 16),
        ),
        const SizedBox(width: 8),
        ManropeFont(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        if (isRequired) ...[
          const SizedBox(width: 4),
          const Text(
            '*',
            style: TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ],
    );
  }
}

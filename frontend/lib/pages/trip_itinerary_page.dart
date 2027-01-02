import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:frontend/components/font/bebas_neue_font.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/components/trip_plan/trip_location_selector.dart';
import 'package:frontend/components/trip_plan/trip_plan_models.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/pages/build_tabs/map_screen.dart';
import 'package:frontend/services/trip_plan_service.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class _OsmSegmentMetric {
  final String durationText;
  final String distanceText;
  final String routeLabel;
  final double distanceMeters;

  const _OsmSegmentMetric({
    required this.durationText,
    required this.distanceText,
    required this.routeLabel,
    this.distanceMeters = 0,
  });
}

class _DayOsmSummary {
  final List<_OsmSegmentMetric> segments;
  final double totalDistanceMeters;
  final bool isOsrm;

  const _DayOsmSummary({
    required this.segments,
    required this.totalDistanceMeters,
    required this.isOsrm,
  });
}

/// Halaman Detail Itinerary Rencana Perjalanan
class TripItineraryPage extends StatefulWidget {
  final String? planId;
  final String tripName;
  final DateTime startDate;
  final DateTime endDate;
  final String startLocation;
  final String budget;
  final List<String> selectedThemes;
  final List<String> selectedAreas;
  final String notes;
  final bool isDraft;

  // Menggunakan model hari perjalanan
  final List<HariPerjalananModel>? initialHariPerjalanan;

  const TripItineraryPage({
    super.key,
    this.planId,
    required this.tripName,
    required this.startDate,
    required this.endDate,
    required this.startLocation,
    required this.budget,
    required this.selectedThemes,
    required this.selectedAreas,
    this.notes = '',
    this.isDraft = false,
    this.initialHariPerjalanan,
  });

  @override
  State<TripItineraryPage> createState() => _TripItineraryPageState();
}

class _TripItineraryPageState extends State<TripItineraryPage> {
  static const int _maxItemsPerDay = 7;

  int _selectedDayIndex = 0;

  // Data hari perjalanan dari database
  List<HariPerjalananModel> _days = [];

  bool _isLoadingDetails = false;
  bool _isGeneratingAi = false;
  late bool _isDraft;

  List<TripLocationModel> _availableLocations = kBatamLocations;
  List<Map<String, dynamic>> _availableDestinations = [];

  final Map<String, _DayOsmSummary> _osmCache = {};
  final Set<String> _osmLoadingKeys = {};
  final ScrollController _pageScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _isDraft = widget.isDraft;

    // Gunakan data awal jika tersedia
    if (widget.initialHariPerjalanan != null &&
        widget.initialHariPerjalanan!.isNotEmpty) {
      _days = widget.initialHariPerjalanan!;
    }

    if (widget.planId != null && widget.planId!.isNotEmpty) {
      final hasInitialItems = _days.any((d) => d.itemPerjalanan.isNotEmpty);
      _loadDetails(showLoader: !hasInitialItems);
    }

    _loadLocationsAndDestinations();
  }

  @override
  void dispose() {
    _pageScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLocationsAndDestinations() async {
    try {
      final locs = await TripPlanService.fetchLocations();
      if (mounted && locs.isNotEmpty) {
        setState(() => _availableLocations = locs);
      }
      final dests = await TripPlanService.fetchAllDestinationsForPicker();
      if (mounted && dests.isNotEmpty) {
        setState(() => _availableDestinations = dests);
      }
      if (mounted) {
        _ensureOsmDistanceForDay(_selectedDayIndex);
      }
    } catch (_) {}
  }

  Future<void> _loadDetails({bool showLoader = true}) async {
    if (showLoader) {
      setState(() => _isLoadingDetails = true);
    }

    try {
      final plan = await TripPlanService.getTripPlanById(widget.planId!);

      if (!mounted) return;

      if (plan != null) {
        debugPrint('Plan ditemukan: ${plan.tripName}');
        debugPrint('Total hari: ${plan.hariPerjalanan.length}');

        for (final hari in plan.hariPerjalanan) {
          debugPrint('Hari ke-${hari.urutanHari}');
          debugPrint('Total item: ${hari.itemPerjalanan.length}');

          for (final item in hari.itemPerjalanan) {
            debugPrint('Destinasi: ${item.destinationName}');
          }
        }
      } else {
        debugPrint('Plan tidak ditemukan');
      }

      setState(() {
        _isLoadingDetails = false;

        if (plan != null) {
          // Langsung menggunakan relasi hari_perjalanan
          _days = plan.hariPerjalanan;
          _isDraft =
              (!widget.isDraft || plan.status == 'aktif' || !plan.isDraft)
              ? false
              : plan.isDraft;

          // Pastikan index hari yang dipilih masih valid
          if (_days.isEmpty) {
            _selectedDayIndex = 0;
          } else if (_selectedDayIndex >= _days.length) {
            _selectedDayIndex = 0;
          }
        }
      });

      _ensureOsmDistanceForDay(_selectedDayIndex);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoadingDetails = false);

      debugPrint('Gagal memuat detail itinerary: $e');
    }
  }

  /// Mode 1: Navigasi langsung dari lokasi saat ini ke 1 destinasi
  void _openSingleDestinationMap(Map<String, dynamic> item) {
    final lat = item['latitude'] as double?;
    final lng = item['longitude'] as double?;

    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Koordinat untuk ${item['title']} belum tersedia.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapScreen(
          // Sesuaikan nama parameter dengan constructor MapScreen Anda
          targetDestination: {
            'id': item['destination_id'],
            'name': item['title'],
            'latitude': lat,
            'longitude': lng,
            'isRestaurant': item['isRestaurant'] == true,
          },
          useCurrentLocationAsStart: true,
        ),
      ),
    );
  }

  /// Mode 2: Rute multi-destinasi dari Titik Awal -> semua destinasi -> Titik Akhir
  void _openFullDayRouteMap(int dayIndex) {
    final day = _getDayByIndex(dayIndex);
    final dayItems = _getDestinationsForDay(dayIndex);

    final startPoint = _resolveLocationLatLng(
      directLat: day?.lokasiAwalLat,
      directLng: day?.lokasiAwalLng,
      locId: day?.lokasiAwalId,
      locName: day?.lokasiAwal ?? widget.startLocation,
    );
    final endPoint = _resolveLocationLatLng(
      directLat: day?.lokasiAkhirLat,
      directLng: day?.lokasiAkhirLng,
      locId: day?.lokasiAkhirId,
      locName: day?.lokasiAkhir ?? widget.startLocation,
    );

    // Susun daftar waypoint berurutan
    final waypoints = [];

    if (startPoint != null) {
      waypoints.add({
        'name': day?.lokasiAwal ?? widget.startLocation,
        'latitude': startPoint.latitude,
        'longitude': startPoint.longitude,
        'role': 'start',
      });
    }

    for (int i = 0; i < dayItems.length; i++) {
      final item = dayItems[i];
      final lat = item['latitude'] as double?;
      final lng = item['longitude'] as double?;
      if (lat != null && lng != null) {
        waypoints.add({
          'id': item['destination_id'],
          'name': item['title'],
          'latitude': lat,
          'longitude': lng,
          'order': i + 1,
          'role': 'stop',
        });
      }
    }

    if (endPoint != null) {
      waypoints.add({
        'name': day?.lokasiAkhir ?? widget.startLocation,
        'latitude': endPoint.latitude,
        'longitude': endPoint.longitude,
        'role': 'end',
      });
    }

    if (waypoints.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Minimal 2 titik dengan koordinat valid diperlukan untuk menampilkan rute.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapScreen(
          // Sesuaikan nama parmeter dengan constructor MapScreen Anda
          initialWaypoints: waypoints,
          autoRouteMultiDestination: true,
        ),
      ),
    );
  }

  int get _tripDays {
    final diff = widget.endDate.difference(widget.startDate).inDays;
    return diff >= 0 ? diff + 1 : 1;
  }

  int get _tripNights {
    return _tripDays > 1 ? _tripDays - 1 : 0;
  }

  String _formatMonth(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ags',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return months[month - 1];
  }

  String _formatFullMonth(int month) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    return months[month - 1];
  }

  DateTime _getDateForDay(int dayIndex) {
    return widget.startDate.add(Duration(days: dayIndex));
  }

  @override
  Widget build(BuildContext context) {
    final activeDate = _getDateForDay(_selectedDayIndex);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BebasNeueFont(
              'SmartTrip',
              style: TextStyle(
                fontSize: 20,
                letterSpacing: 0.5,
                color: AppColors.textPrimary,
              ),
            ),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                const ManropeFont(
                  'Jadwal Rencana Perjalanan Batam',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.share_outlined,
              color: AppColors.textSecondary,
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Tautan jadwal itinerary berhasil disalin!'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool isWide = constraints.maxWidth >= 600;
          final double sidePadding = isWide ? 24 : 16;

          return SingleChildScrollView(
            controller: _pageScrollController,
            physics: const BouncingScrollPhysics(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header itinerary
                    _buildTripHeaderCard(),

                    // Tab pemilih hari
                    _buildDaySelectorTabs(),

                    // Judul hari & ringkasan
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        sidePadding,
                        16,
                        sidePadding,
                        8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hari ${_selectedDayIndex + 1} • ${activeDate.day} ${_formatFullMonth(activeDate.month)} ${activeDate.year}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _getDayThemeSubtitle(_selectedDayIndex),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${_getDestinationsForDay(_selectedDayIndex).length} Destinasi',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Kesiapan Hari & Tombol Aksi Utama
                    _buildDayActionButtons(_selectedDayIndex),

                    if (_isGeneratingAi)
                      Container(
                        margin: EdgeInsets.symmetric(
                          horizontal: sidePadding,
                          vertical: 8,
                        ),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primary.withValues(alpha: 0.1),
                              Colors.blue.shade50,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation(
                                  AppColors.primary,
                                ),
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SmartTrip AI Sedang Menyusun Rekomendasi...',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Memilih tempat wisata, kuliner, dan rute terbaik untuk Anda.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    if (_isLoadingDetails)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 30),
                        child: Center(
                          child: Column(
                            children: [
                              CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation(
                                  AppColors.primary,
                                ),
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Memuat susunan destinasi itinerary dari database...',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      // Timeline destinasi harian
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: sidePadding,
                          vertical: 8,
                        ),
                        child: _buildTimelineForDay(_selectedDayIndex),
                      ),

                      // Estimasi anggaran harian
                      _buildDailyBudgetSummaryCard(),

                      // Tombol Lihat Rute Perjalanan Keseluruhan di Peta OSM
                      _buildFullOsmRouteButton(),
                    ],

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: _buildDraftBottomBar(context),
    );
  }

  Widget _buildTripHeaderCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _isDraft
                      ? Colors.amber.withValues(alpha: 0.15)
                      : AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _isDraft
                      ? 'DRAF RENCANA PERJALANAN'
                      : 'REKOMENDASI AI SMARTTRIP',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: _isDraft ? Colors.amber.shade900 : AppColors.primary,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$_tripDays Hari $_tripNights Malam',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ManropeFont(
            widget.tripName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildHeaderTag(
                icon: Icons.calendar_today_outlined,
                label:
                    '${widget.startDate.day} ${_formatMonth(widget.startDate.month)} - ${widget.endDate.day} ${_formatFullMonth(widget.endDate.month)} ${widget.endDate.year}',
              ),
              _buildHeaderTag(
                icon: Icons.location_on_outlined,
                label: widget.startLocation,
              ),
              _buildHeaderTag(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Rp ${widget.budget} / orang',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderTag({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDaySelectorTabs() {
    return Container(
      height: 48,
      margin: const EdgeInsets.only(top: 4),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _tripDays,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final isSelected = _selectedDayIndex == index;
          final date = _getDateForDay(index);

          return InkWell(
            onTap: () {
              setState(() {
                _selectedDayIndex = index;
              });
              _ensureOsmDistanceForDay(index);
            },
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF111827) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF111827)
                      : const Color(0xFFE2E8F0),
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    size: 14,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Hari ${index + 1} (${date.day} ${_formatMonth(date.month)})',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w600,
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 2 Tombol Aksi Utama: Tambah Destinasi & Dapatkan Rekomendasi beserta Counter Destinasi Hari Ini
  Widget _buildDayActionButtons(int dayIndex) {
    final dayItems = _getDestinationsForDay(dayIndex);
    final totalDayItems = dayItems.length;
    final isDayFull = totalDayItems >= _maxItemsPerDay;
    final osmSummary = _getOsmSummaryForDay(dayIndex);
    final osmKey = _buildDayOsmCacheKey(dayIndex);
    final isCalculatingOsm =
        osmKey != null &&
        _osmLoadingKeys.contains(osmKey) &&
        osmSummary == null;

    // Hitung jumlah wisata dan kuliner pada hari ini
    int wisataCount = 0;
    int kulinerCount = 0;
    for (final item in dayItems) {
      final desc = (item['desc'] as String? ?? '').toLowerCase();
      final cat = (item['category'] as String? ?? '').toLowerCase();
      if (desc.contains('kuliner') ||
          cat.contains('kuliner') ||
          cat.contains('restoran') ||
          cat.contains('seafood')) {
        kulinerCount++;
      } else {
        wisataCount++;
      }
    }

    final totalAllDays = _days.fold<int>(
      0,
      (sum, d) => sum + d.itemPerjalanan.length,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kartu Rangkuman / Counter Kesiapan Destinasi Hari Ini
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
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
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: AppColors.primary,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Kesiapan Hari ke-${dayIndex + 1}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: totalDayItems > 0
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: totalDayItems > 0
                              ? const Color(0xFFA7F3D0)
                              : const Color(0xFFFDE68A),
                        ),
                      ),
                      child: Text(
                        totalDayItems > 0
                            ? '$totalDayItems Destinasi Siap'
                            : (_isDraft
                                  ? 'Siap Rekomendasi AI'
                                  : 'Belum Ada Destinasi'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: totalDayItems > 0
                              ? const Color(0xFF065F46)
                              : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Deretan Chip Counter (Total Destinasi Hari Ini, Wisata, Kuliner, Total Trip)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildCounterChip(
                        icon: Icons.place_outlined,
                        label: 'Hari Ini: $totalDayItems/$_maxItemsPerDay',
                        color: isDayFull
                            ? const Color(0xFFD97706)
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      _buildCounterChip(
                        icon: Icons.route_outlined,
                        label: isCalculatingOsm
                            ? 'Jarak OSM: Menghitung...'
                            : (osmSummary != null &&
                                      osmSummary.totalDistanceMeters > 0
                                  ? 'Jarak OSM: ${_formatDistance(osmSummary.totalDistanceMeters)}'
                                  : 'Jarak OSM: -'),
                        color: const Color(0xFF0F766E),
                      ),
                      const SizedBox(width: 6),
                      _buildCounterChip(
                        icon: Icons.photo_camera_outlined,
                        label: '$wisataCount Wisata',
                        color: const Color(0xFF0284C7),
                      ),
                      const SizedBox(width: 6),
                      _buildCounterChip(
                        icon: Icons.restaurant_outlined,
                        label: '$kulinerCount Kuliner',
                        color: const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 6),
                      _buildCounterChip(
                        icon: Icons.calendar_today_outlined,
                        label: 'Total Trip: $totalAllDays',
                        color: const Color(0xFF6B7280),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2 Tombol Aksi Utama: Tambah Destinasi & Dapatkan Rekomendasi
          Row(
            children: [
              // Tombol 1: Tambah Destinasi (Maksimal 7 per hari)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isDayFull
                      ? null
                      : () => _showAddDestinationDialog(dayIndex),
                  icon: Icon(
                    isDayFull
                        ? Icons.block_outlined
                        : Icons.add_location_alt_outlined,
                    size: 16,
                  ),
                  label: Text(
                    isDayFull
                        ? 'Maksimal $_maxItemsPerDay Destinasi'
                        : 'Tambah Destinasi',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDayFull
                        ? Colors.grey.shade500
                        : AppColors.primary,
                    side: BorderSide(
                      color: isDayFull
                          ? Colors.grey.shade300
                          : AppColors.primary,
                      width: 1.2,
                    ),
                    backgroundColor: isDayFull
                        ? Colors.grey.shade100
                        : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              if (_isDraft) ...[
                const SizedBox(width: 10),
                // Tombol 2: Dapatkan Rekomendasi AI (hanya tampil pada mode Draf)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isGeneratingAi
                        ? null
                        : _onGenerateAiRecommendations,
                    icon: _isGeneratingAi
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(Colors.white),
                            ),
                          )
                        : const Icon(Icons.auto_awesome, size: 16),
                    label: Text(
                      _isGeneratingAi ? 'Menyusun...' : 'Dapatkan Rekomendasi',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Chip indikator counter
  Widget _buildCounterChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Bilah Navigasi Bawah khusus Draf (seperti tombol di langkah preferensi)
  Widget _buildDraftBottomBar(BuildContext context) {
    final totalAllDays = _days.fold<int>(
      0,
      (sum, d) => sum + d.itemPerjalanan.length,
    );
    final bool isWide = MediaQuery.of(context).size.width >= 600;
    final double sidePadding = isWide ? 24 : 16;

    return Container(
      padding: EdgeInsets.only(
        left: sidePadding,
        right: sidePadding,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: () => Navigator.pop(context, true),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back,
                      size: 16,
                      color: AppColors.textPrimary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Kembali',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _onSaveDraftClicked,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    totalAllDays > 0
                        ? 'Simpan Rencana ($totalAllDays Destinasi)'
                        : 'Simpan Draf Rencana',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Simpan draf rencana perjalanan & kembali
  Future<void> _onSaveDraftClicked() async {
    if (widget.planId != null && widget.planId!.isNotEmpty) {
      await TripPlanService.setActivePlan(widget.planId!);
    }

    if (!mounted) return;

    final totalAllDays = _days.fold<int>(
      0,
      (sum, d) => sum + d.itemPerjalanan.length,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                totalAllDays > 0
                    ? 'Rencana perjalanan "${widget.tripName}" dengan $totalAllDays destinasi berhasil disimpan!'
                    : 'Draf rencana perjalanan "${widget.tripName}" berhasil disimpan!',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 3),
      ),
    );

    Navigator.pop(context, true);
  }

  /// Panggil AI untuk menyusun rekomendasi itinerary rencana perjalanan ini
  Future<void> _onGenerateAiRecommendations() async {
    if (widget.planId == null || widget.planId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ID rencana tidak valid untuk menyusun rekomendasi.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isGeneratingAi = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'SmartTrip AI sedang menyusun destinasi, rute, dan jadwal rekomendasi...',
              ),
            ),
          ],
        ),
        duration: Duration(seconds: 5),
      ),
    );

    final updatedPlan = await TripPlanService.generateAiRecommendation(
      widget.planId!,
    );

    if (!mounted) return;

    setState(() => _isGeneratingAi = false);

    if (updatedPlan != null) {
      setState(() {
        _days = updatedPlan.hariPerjalanan;
        _isDraft =
            false; // Langsung beralih dari draf ke itinerary rekomendasi resmi
      });
      _ensureOsmDistanceForDay(_selectedDayIndex);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Rekomendasi itinerary untuk ${updatedPlan.tripName} berhasil disusun!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menyusun rekomendasi AI. Silakan coba lagi.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Timeline perjalanan per hari dengan titik awal dan akhir yang jelas
  Widget _buildTimelineForDay(int dayIndex) {
    final items = _getDestinationsForDay(dayIndex);
    final osmSummary = _getOsmSummaryForDay(dayIndex);
    final osmKey = _buildDayOsmCacheKey(dayIndex);
    if (osmKey != null &&
        osmSummary == null &&
        !_osmLoadingKeys.contains(osmKey)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureOsmDistanceForDay(dayIndex);
      });
    }

    _OsmSegmentMetric segmentAt(int segIndex, String fallbackRoute) {
      if (osmSummary != null &&
          segIndex >= 0 &&
          segIndex < osmSummary.segments.length) {
        return osmSummary.segments[segIndex];
      }
      final isLoading = osmKey != null && _osmLoadingKeys.contains(osmKey);
      return _OsmSegmentMetric(
        durationText: isLoading ? 'Menghitung...' : '-',
        distanceText: isLoading ? 'OSM' : 'Jarak belum tersedia',
        routeLabel: fallbackRoute,
      );
    }

    final startSeg = items.isEmpty
        ? const _OsmSegmentMetric(
            durationText: '-',
            distanceText: 'Siap berangkat',
            routeLabel: 'Berangkat dari titik awal',
          )
        : segmentAt(0, 'Berangkat dari titik awal (OSM)');

    final endSeg = items.isEmpty
        ? segmentAt(0, 'Rute langsung ke titik akhir (OSM)')
        : segmentAt(items.length, 'Menuju titik akhir (OSM)');

    // Tampilkan titik awal (dengan tombol ubah), rute transit OSM, destinasi (atau placeholder), dan titik akhir (dengan tombol ubah)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Titik Awal Node (Penjemputan / Keberangkatan)
        _buildStartLocationNode(dayIndex),

        // 2. Connector Rute dari Titik Awal
        _buildTransitConnector(
          duration: startSeg.durationText,
          distance: startSeg.distanceText,
          route: startSeg.routeLabel,
        ),

        // 3. Destinasi atau Placeholder Kosong (setiap Destination Card bisa di-drag ke atas/bawah)
        if (items.isEmpty)
          _buildEmptyDayState(dayIndex)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < items.length; i++) ...[
                    _buildDraggableDestinationCard(
                      dayIndex: dayIndex,
                      index: i,
                      item: items[i],
                      isLast: i == items.length - 1,
                      cardWidth: cardWidth,
                      canDrag: items.length > 1,
                    ),
                    if (i < items.length - 1)
                      Builder(
                        builder: (_) {
                          final seg = segmentAt(
                            i + 1,
                            'Rute antar destinasi (OSM)',
                          );
                          final connector = _buildTransitConnector(
                            duration: seg.durationText,
                            distance: seg.distanceText,
                            route: seg.routeLabel,
                          );
                          if (items.length <= 1) return connector;
                          return DragTarget<int>(
                            onWillAcceptWithDetails: (details) =>
                                details.data != i && details.data != i + 1,
                            onAcceptWithDetails: (details) {
                              final fromIdx = details.data;
                              final toIdx = fromIdx < i ? i : i + 1;
                              _onReorderDayItems(dayIndex, fromIdx, toIdx);
                            },
                            builder: (ctx, candidateData, _) {
                              final active = candidateData.isNotEmpty;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                decoration: active
                                    ? BoxDecoration(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      )
                                    : null,
                                child: connector,
                              );
                            },
                          );
                        },
                      ),
                  ],
                ],
              );
            },
          ),

        // 4. Connector Rute Menuju Titik Akhir
        _buildTransitConnector(
          duration: endSeg.durationText,
          distance: endSeg.distanceText,
          route: endSeg.routeLabel,
        ),

        // 5. Titik Akhir Node (Kepulangan / Penginapan)
        _buildEndLocationNode(dayIndex),
      ],
    );
  }

  /// Node Titik Awal Penjemputan / Keberangkatan
  Widget _buildStartLocationNode(int dayIndex) {
    HariPerjalananModel? currentDay;
    if (_days.isNotEmpty) {
      final matches = _days.where((d) => d.urutanHari == dayIndex + 1);
      if (matches.isNotEmpty) {
        currentDay = matches.first;
      } else if (dayIndex >= 0 && dayIndex < _days.length) {
        currentDay = _days[dayIndex];
      }
    }

    final startLoc = currentDay?.lokasiAwal ?? widget.startLocation;
    final startLocId = currentDay?.lokasiAwalId;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.trip_origin_rounded,
              size: 20,
              color: Colors.blue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'TITIK AWAL • PENJEMPUTAN',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Colors.blue,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  startLoc,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Tombol Ubah Titik Awal
          OutlinedButton.icon(
            onPressed: () =>
                _openChangeLocationDialog(dayIndex, isEndLocation: false),
            icon: const Icon(Icons.edit_outlined, size: 13),
            label: const Text(
              'Ubah',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Detail titik awal',
            icon: const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              if (startLocId != null && startLocId.isNotEmpty) {
                TripLocationModal.showLocationDetailById(
                  context: context,
                  locationId: startLocId,
                  fallbackName: startLoc,
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Detail tempat: $startLoc'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  /// Node Titik Akhir Kepulangan / Penginapan
  Widget _buildEndLocationNode(int dayIndex) {
    HariPerjalananModel? currentDay;
    if (_days.isNotEmpty) {
      final matches = _days.where((d) => d.urutanHari == dayIndex + 1);
      if (matches.isNotEmpty) {
        currentDay = matches.first;
      } else if (dayIndex >= 0 && dayIndex < _days.length) {
        currentDay = _days[dayIndex];
      }
    }

    final endLoc = currentDay?.lokasiAkhir ?? widget.startLocation;
    final endLocId = currentDay?.lokasiAkhirId;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.location_on, size: 20, color: Colors.red),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'TITIK AKHIR • KEPULANGAN / PENGINAPAN',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Colors.red,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  endLoc,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Tombol Ubah Titik Akhir
          OutlinedButton.icon(
            onPressed: () =>
                _openChangeLocationDialog(dayIndex, isEndLocation: true),
            icon: const Icon(Icons.edit_outlined, size: 13),
            label: const Text(
              'Ubah',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Detail titik akhir',
            icon: const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              if (endLocId != null && endLocId.isNotEmpty) {
                TripLocationModal.showLocationDetailById(
                  context: context,
                  locationId: endLocId,
                  fallbackName: endLoc,
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Detail tempat: $endLoc'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  /// Placeholder ketika satu hari perjalanan belum memiliki destinasi
  Widget _buildEmptyDayState(int dayIndex) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Hari ke-${dayIndex + 1} Belum Ada Destinasi',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _isDraft
                ? 'Tekan "Dapatkan Rekomendasi" agar AI menyusunkan jadwal secara otomatis, atau tambahkan destinasi pilihan Anda secara mandiri.'
                : 'Belum ada destinasi untuk hari ini. Tambahkan destinasi pilihan Anda secara mandiri.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          // Badge counter status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  '0 Destinasi Hari Ini • Total Trip: ${_days.fold<int>(0, (sum, d) => sum + d.itemPerjalanan.length)} Destinasi',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showAddDestinationDialog(dayIndex),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Tambah Destinasi',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              if (_isDraft) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isGeneratingAi
                        ? null
                        : _onGenerateAiRecommendations,
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text(
                      'Rekomendasi AI',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Dialog pemilihan Titik Awal / Akhir Perjalanan pada hari tertentu
  void _openChangeLocationDialog(int dayIndex, {required bool isEndLocation}) {
    HariPerjalananModel? currentDay;
    if (_days.isNotEmpty) {
      final matches = _days.where((d) => d.urutanHari == dayIndex + 1);
      if (matches.isNotEmpty) {
        currentDay = matches.first;
      } else if (dayIndex >= 0 && dayIndex < _days.length) {
        currentDay = _days[dayIndex];
      }
    }

    final currentLocName = isEndLocation
        ? (currentDay?.lokasiAkhir ?? widget.startLocation)
        : (currentDay?.lokasiAwal ?? widget.startLocation);

    TripLocationModal.showLocationDialog(
      context: context,
      availableLocations: _availableLocations,
      currentSelectedName: currentLocName,
      isEndLocation: isEndLocation,
      onLocationSelected: (loc) async {
        if (currentDay == null) return;

        final locCoords = (loc.latitude != null && loc.longitude != null)
            ? {'latitude': loc.latitude, 'longitude': loc.longitude}
            : null;

        final updatedDay = isEndLocation
            ? currentDay.copyWith(
                lokasiAkhir: loc.name,
                lokasiAkhirId: loc.id,
                lokasiAkhirType: loc.modelType,
                lokasiAkhirLocation: locCoords,
              )
            : currentDay.copyWith(
                lokasiAwal: loc.name,
                lokasiAwalId: loc.id,
                lokasiAwalType: loc.modelType,
                lokasiAwalLocation: locCoords,
              );

        setState(() {
          final idx = _days.indexWhere((d) => d.idHari == currentDay!.idHari);
          if (idx != -1) {
            _days[idx] = updatedDay;
          }
        });
        _ensureOsmDistanceForDay(dayIndex);

        // Simpan pembaruan ke backend
        if (widget.planId != null &&
            widget.planId!.isNotEmpty &&
            currentDay.idHari.isNotEmpty) {
          await TripPlanService.updateDayLocation(
            widget.planId!,
            currentDay.idHari,
            lokasiAwal: !isEndLocation ? loc.name : null,
            lokasiAwalId: !isEndLocation ? loc.id : null,
            lokasiAwalType: !isEndLocation ? loc.modelType : null,
            lokasiAkhir: isEndLocation ? loc.name : null,
            lokasiAkhirId: isEndLocation ? loc.id : null,
            lokasiAkhirType: isEndLocation ? loc.modelType : null,
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${isEndLocation ? "Titik akhir" : "Titik awal"} Hari ke-${dayIndex + 1} diubah ke ${loc.name}',
              ),
              backgroundColor: AppColors.primary,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      onShowDetail: (loc) {
        TripLocationModal.showLocationDetail(context: context, location: loc);
      },
    );
  }

  /// Menampilkan modal pemilih destinasi (Wisata & Restoran di Batam)
  void _showAddDestinationDialog(int dayIndex) {
    final currentDay = _getDayByIndex(dayIndex);
    if ((currentDay?.itemPerjalanan.length ?? 0) >= _maxItemsPerDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maksimal $_maxItemsPerDay destinasi per hari telah tercapai.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String searchQuery = '';
    String selectedCategoryFilter = 'Semua';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredDestinations = _availableDestinations.where((item) {
              final name = (item['name'] ?? '').toString().toLowerCase();
              final category = (item['category'] ?? '')
                  .toString()
                  .toLowerCase();
              final area = (item['area'] ?? '').toString().toLowerCase();
              final type = (item['type'] ?? '').toString().toLowerCase();

              final matchesSearch =
                  searchQuery.isEmpty ||
                  name.contains(searchQuery.toLowerCase()) ||
                  area.contains(searchQuery.toLowerCase()) ||
                  category.contains(searchQuery.toLowerCase());

              final matchesCategory =
                  selectedCategoryFilter == 'Semua' ||
                  (selectedCategoryFilter == 'Wisata' && type == 'wisata') ||
                  (selectedCategoryFilter == 'Restoran' && type == 'restoran');

              return matchesSearch && matchesCategory;
            }).toList();

            final bool isWide = MediaQuery.of(context).size.width >= 600;

            return Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWide ? 640 : double.infinity,
                ),
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.8,
                  margin: isWide
                      ? const EdgeInsets.only(bottom: 16, left: 16, right: 16)
                      : EdgeInsets.zero,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: isWide
                        ? BorderRadius.circular(24)
                        : const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.add_location_alt_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tambah Destinasi Hari ke-${dayIndex + 1}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const Text(
                                  'Pilih destinasi wisata atau kuliner di Kota Batam',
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
                      const SizedBox(height: 14),

                      // Kotak Pencarian
                      TextField(
                        onChanged: (val) {
                          setModalState(() {
                            searchQuery = val;
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Cari tempat wisata, kuliner, daerah...',
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Filter Kategori
                      Row(
                        children: ['Semua', 'Wisata', 'Restoran'].map((tab) {
                          final isSelected = selectedCategoryFilter == tab;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(
                                tab,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              selected: isSelected,
                              onSelected: (val) {
                                setModalState(() {
                                  selectedCategoryFilter = tab;
                                });
                              },
                              backgroundColor: const Color(0xFFF1F5F9),
                              selectedColor: AppColors.primary,
                              checkmarkColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              showCheckmark: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const Divider(height: 18),

                      // Daftar Destinasi
                      Expanded(
                        child: filteredDestinations.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.search_off_rounded,
                                      size: 40,
                                      color: Colors.grey.shade400,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Destinasi tidak ditemukan',
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                itemCount: filteredDestinations.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, idx) {
                                  final dest = filteredDestinations[idx];
                                  final isRestaurant =
                                      dest['type'] == 'restoran';

                                  final rawPaths = <String>[];
                                  final pickerFotos = dest['foto_destinasis'];
                                  if (pickerFotos is List) {
                                    for (final f in pickerFotos) {
                                      if (f is Map) {
                                        final u =
                                            (f['link_photo'] ??
                                                    f['url_foto_destinasi'] ??
                                                    f['url_foto_restoran'] ??
                                                    f['foto'])
                                                ?.toString()
                                                .trim();
                                        if (u != null &&
                                            u.isNotEmpty &&
                                            !rawPaths.contains(u)) {
                                          rawPaths.add(u);
                                        }
                                      }
                                    }
                                  }
                                  final singlePhoto = dest['photo']
                                      ?.toString()
                                      .trim();
                                  if (singlePhoto != null &&
                                      singlePhoto.isNotEmpty &&
                                      !rawPaths.contains(singlePhoto)) {
                                    rawPaths.add(singlePhoto);
                                  }

                                  final photoCandidates = rawPaths
                                      .map(
                                        (p) =>
                                            TripPlanService.resolveAdminPhotoCandidates(
                                              p,
                                              isRestaurant: isRestaurant,
                                            ),
                                      )
                                      .expand((list) => list)
                                      .toList();

                                  return InkWell(
                                    onTap: () => _confirmAddDestination(
                                      modalContext: modalContext,
                                      dayIndex: dayIndex,
                                      currentDay: currentDay,
                                      destination: dest,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: SizedBox(
                                              width: 52,
                                              height: 52,
                                              child: photoCandidates.isEmpty
                                                  ? _buildAdminEmptyPhotoBox(
                                                      iconSize: 22,
                                                      borderRadius: 12,
                                                    )
                                                  : _FallbackNetworkImage(
                                                      candidates:
                                                          photoCandidates,
                                                      fit: BoxFit.cover,
                                                      loadingBuilder: () =>
                                                          _buildAdminEmptyPhotoBox(
                                                            iconSize: 20,
                                                            borderRadius: 12,
                                                            isLoading: true,
                                                          ),
                                                      errorBuilder: () =>
                                                          _buildAdminEmptyPhotoBox(
                                                            iconSize: 22,
                                                            borderRadius: 12,
                                                          ),
                                                    ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  dest['name'] ?? '',
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${dest['category']} • ${dest['area']}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Row(
                                              children: [
                                                Icon(
                                                  Icons.add,
                                                  size: 14,
                                                  color: AppColors.primary,
                                                ),
                                                SizedBox(width: 2),
                                                Text(
                                                  'Pilih',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ],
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
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Eksekusi penambahan destinasi yang dipilih
  void _confirmAddDestination({
    required BuildContext modalContext,
    required int dayIndex,
    required HariPerjalananModel? currentDay,
    required Map<String, dynamic> destination,
  }) async {
    Navigator.pop(modalContext);

    if (currentDay == null || widget.planId == null || widget.planId!.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ID rencana tidak valid.')));
      return;
    }

    final count = currentDay.itemPerjalanan.length;
    if (count >= _maxItemsPerDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maksimal $_maxItemsPerDay destinasi per hari telah tercapai.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final startHour = (9 + (count * 2)).clamp(9, 21);
    final depTime = '${startHour.toString().padLeft(2, '0')}:00';
    final arrTime =
        '${(startHour + 1).clamp(10, 22).toString().padLeft(2, '0')}:30';

    final result = await TripPlanService.addItemToDayResult(
      widget.planId!,
      currentDay.idHari,
      destinasiId: destination['id'],
      destinasiType: destination['type'],
      departureTime: depTime,
      arrivalTime: arrTime,
    );

    if (result['success'] == true) {
      await _loadDetails();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${destination['name']} berhasil ditambahkan ke Hari ke-${dayIndex + 1}!',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message']?.toString() ??
                  'Gagal menambahkan destinasi. Silakan coba lagi.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Hapus destinasi dari jadwal hari ini
  void _deleteDestinationItem(String itemId, String title) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Destinasi'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "$title" dari jadwal hari ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final success = await TripPlanService.deleteItem(itemId);
      if (success) {
        await _loadDetails();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"$title" berhasil dihapus dari jadwal.')),
          );
        }
      }
    }
  }

  Future<void> _onReorderDayItems(
    int dayIndex,
    int oldIndex,
    int newIndex,
  ) async {
    final day = _getDayByIndex(dayIndex);
    if (day == null || day.itemPerjalanan.length < 2) return;

    if (oldIndex == newIndex) return;

    final currentItems = List<ItemPerjalananModel>.from(day.itemPerjalanan);
    if (oldIndex < 0 ||
        oldIndex >= currentItems.length ||
        newIndex < 0 ||
        newIndex >= currentItems.length) {
      return;
    }

    // Pertahankan slot waktu kunjungan secara kronologis (posisi 1 paling pagi -> terakhir)
    final chronologicalSlots =
        currentItems
            .map((e) => (dep: e.departureTime, arr: e.arrivalTime))
            .toList()
          ..sort((a, b) => a.dep.compareTo(b.dep));

    final moved = currentItems.removeAt(oldIndex);
    currentItems.insert(newIndex, moved);

    final reorderedItems = <ItemPerjalananModel>[];
    for (int i = 0; i < currentItems.length; i++) {
      final slot = i < chronologicalSlots.length ? chronologicalSlots[i] : null;
      reorderedItems.add(
        slot != null
            ? currentItems[i].copyWith(
                departureTime: slot.dep,
                arrivalTime: slot.arr,
              )
            : currentItems[i],
      );
    }

    final idx = _days.indexWhere((d) => d.idHari == day.idHari);
    if (idx != -1) {
      setState(() {
        _days[idx] = day.copyWith(itemPerjalanan: reorderedItems);
      });
    }

    _ensureOsmDistanceForDay(dayIndex);

    if (widget.planId != null &&
        widget.planId!.isNotEmpty &&
        day.idHari.isNotEmpty) {
      final itemIds = reorderedItems
          .map((e) => e.idItem)
          .where((id) => id.isNotEmpty)
          .toList();
      if (itemIds.isNotEmpty) {
        final ok = await TripPlanService.updateDayItemOrder(
          widget.planId!,
          day.idHari,
          itemIds,
        );
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gagal menyimpan urutan terbaru ke server.'),
              backgroundColor: Colors.red,
            ),
          );
          await _loadDetails(showLoader: false);
        }
      }
    }
  }

  void _handleAutoScrollOnDrag(DragUpdateDetails details) {
    if (!_pageScrollController.hasClients) return;
    final screenHeight = MediaQuery.of(context).size.height;
    final dy = details.globalPosition.dy;
    final pos = _pageScrollController.position;

    if (dy < 130 && pos.pixels > pos.minScrollExtent) {
      final target = (pos.pixels - 18).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      _pageScrollController.jumpTo(target);
    } else if (dy > screenHeight - 130 && pos.pixels < pos.maxScrollExtent) {
      final target = (pos.pixels + 18).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      _pageScrollController.jumpTo(target);
    }
  }

  Widget _buildDraggableDestinationCard({
    required int dayIndex,
    required int index,
    required Map<String, dynamic> item,
    required bool isLast,
    required double cardWidth,
    required bool canDrag,
  }) {
    final card = _buildTimelineCard(item, isLast, orderNumber: index + 1);

    if (!canDrag) return card;

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) =>
          _onReorderDayItems(dayIndex, details.data, index),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final decoratedCard = AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: isHovered
                ? Border.all(color: AppColors.primary, width: 2)
                : null,
          ),
          child: isHovered
              ? Stack(
                  children: [
                    Opacity(opacity: 0.72, child: card),
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Text(
                            'Pindah ke urutan #${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : card,
        );

        return LongPressDraggable<int>(
          key: ValueKey(
            'drag_card_${dayIndex}_${item['id_item'] ?? item['destination_id'] ?? index}',
          ),
          data: index,
          delay: const Duration(milliseconds: 220),
          axis: Axis.vertical,
          hapticFeedbackOnStart: true,
          onDragUpdate: _handleAutoScrollOnDrag,
          feedback: Material(
            color: Colors.transparent,
            elevation: 10,
            borderRadius: BorderRadius.circular(18),
            shadowColor: Colors.black.withValues(alpha: 0.25),
            child: SizedBox(
              width: cardWidth,
              child: AbsorbPointer(child: Opacity(opacity: 0.94, child: card)),
            ),
          ),
          childWhenDragging: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                'Menggeser "${item['title']}"...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          child: decoratedCard,
        );
      },
    );
  }

  Widget _buildTimelineCard(
    Map<String, dynamic> item,
    bool isLast, {
    int orderNumber = 1,
  }) {
    final photoCandidates =
        (item['photoCandidates'] as List?)
            ?.whereType<List>()
            .map((e) => e.whereType<String>().toList())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <List<String>>[];
    final isClosed = item['isClosed'] == true;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header utama: Kiri (nomor, judul, jam buka, jadwal kunjungan, kategori & harga) | Kanan (Carousel Foto)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$orderNumber',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item['title'] as String,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Jam Buka / Tutup Destinasi
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 13.5,
                          color: isClosed
                              ? Colors.red.shade600
                              : const Color(0xFF0F766E),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            (item['openingHours'] ??
                                    'Jam operasional belum tersedia')
                                as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isClosed
                                  ? Colors.red.shade700
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Jadwal Kunjungan
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getTimeColor(item['timeOfDay'] as String),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_available_outlined,
                            size: 13,
                            color: _getTimeTextColor(
                              item['timeOfDay'] as String,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Kunjungan: ${item['visitSchedule'] ?? item['timeSlot']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _getTimeTextColor(
                                  item['timeOfDay'] as String,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Kategori & Harga Per Destinasi
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item['category'] as String,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFED7AA)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.payments_outlined,
                                size: 11.5,
                                color: Color(0xFFC05400),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                item['costEstimate'] as String,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFC05400),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Foto Destinasi di Sebelah Kanan (mendukung Carousel geser & tap perbesar)
              _DestinationPhotoCarousel(
                key: ValueKey(
                  'card_photo_${item['id_item'] ?? item['title']}_${photoCandidates.length}',
                ),
                photoCandidates: photoCandidates,
                title: item['title'] as String,
                fallbackEmoji: item['emoji'] as String? ?? '📍',
                width: 96,
                height: 96,
                onTapPhoto: (initialIdx) => _showPhotoCarouselDialog(
                  title: item['title'] as String,
                  photoCandidates: photoCandidates,
                  initialIndex: initialIdx,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Deskripsi singkat destinasi
          Text(
            item['desc'] as String,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 10),

          // Tombol aksi
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  _openSingleDestinationMap(item);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Membuka navigasi peta untuk ${item['title']}...',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.map_outlined, size: 14),
                label: const Text(
                  'Navigasi Peta',
                  style: TextStyle(fontSize: 11.5),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () {
                  _showDetailModal(item);
                },
                icon: const Icon(Icons.info_outline, size: 14),
                label: const Text(
                  'Info Lengkap',
                  style: TextStyle(fontSize: 11.5),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
              const Spacer(),
              if (item['id_item'] != null &&
                  (item['id_item'] as String).isNotEmpty)
                IconButton(
                  tooltip: 'Hapus destinasi dari jadwal',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: Colors.red.shade400,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => _deleteDestinationItem(
                    item['id_item'] as String,
                    item['title'] as String? ?? 'Destinasi',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransitConnector({
    required String duration,
    required String distance,
    required String route,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(width: 24),
          Column(
            children: [
              Container(width: 2, height: 12, color: Colors.grey.shade300),
              const Icon(
                Icons.directions_car_filled,
                size: 16,
                color: AppColors.primary,
              ),
              Container(width: 2, height: 12, color: Colors.grey.shade300),
            ],
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    duration == '-'
                        ? distance
                        : (distance == 'OSM'
                              ? '$duration ($distance)'
                              : '$duration • $distance'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '• $route',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyBudgetSummaryCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estimasi Pengeluaran Hari Ini:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _getDayBudgetEstimate(_selectedDayIndex),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullOsmRouteButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            _openFullDayRouteMap(_selectedDayIndex);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Integrasi rute keseluruhan itinerary ke peta.'),
                duration: Duration(seconds: 2),
              ),
            );
          },
          icon: const Icon(Icons.alt_route_rounded, size: 20),
          label: const Text(
            'Lihat Rute ',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
        ),
      ),
    );
  }

void _showPhotoCarouselDialog({
    required String title,
    required List<List<String>> photoCandidates,
    int initialIndex = 0,
  }) {
    if (photoCandidates.isEmpty) return;

    showDialog(
      context: context,
      builder: (ctx) {
        final controller = PageController(initialPage: initialIndex);
        final thumbController = ScrollController();
        final transformationController = TransformationController();
        int activeIndex = initialIndex;
        bool isZoomed = false;
        TapDownDetails? doubleTapDetails;

        void scrollThumbTo(int index) {
          if (!thumbController.hasClients) return;
          const double itemExtent = 72; // 64px width + 8px spacing
          final double targetOffset = (index * itemExtent) - 100;
          thumbController.animateTo(
            targetOffset.clamp(
              thumbController.position.minScrollExtent,
              thumbController.position.maxScrollExtent,
            ),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }

        void resetZoom() {
          transformationController.value = Matrix4.identity();
          isZoomed = false;
        }

        return StatefulBuilder(
          builder: (context, setDialogState) {
            final bool isWide = MediaQuery.of(context).size.width >= 600;

            void handleDoubleTap() {
              if (transformationController.value != Matrix4.identity()) {
                setDialogState(() {
                  transformationController.value = Matrix4.identity();
                  isZoomed = false;
                });
              } else if (doubleTapDetails != null) {
                final position = doubleTapDetails!.localPosition;
                const double scale = 2.5;
                final zoomed = Matrix4.identity()
                  ..translate(
                    -position.dx * (scale - 1),
                    -position.dy * (scale - 1),
                  )
                  ..scale(scale);
                setDialogState(() {
                  transformationController.value = zoomed;
                  isZoomed = true;
                });
              }
            }

            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              clipBehavior: Clip.antiAlias,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 32,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header: Nama Tempat + Indikator + Reset Zoom + Close
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Foto ${activeIndex + 1} dari ${photoCandidates.length}'
                                  '${isZoomed ? ' • Zoom aktif' : ' • Ketuk 2x untuk zoom'}',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isZoomed)
                            IconButton(
                              tooltip: 'Reset zoom',
                              icon: const Icon(
                                Icons.zoom_out_map,
                                color: AppColors.primary,
                              ),
                              onPressed: () {
                                setDialogState(resetZoom);
                              },
                            ),
                          IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Colors.grey.shade200),

                    // Preview Foto Utama dengan Double-Tap Zoom
                    Container(
                      color: const Color(0xFFF8FAFC),
                      height: isWide ? 420 : 300,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PageView.builder(
                            controller: controller,
                            physics: isZoomed
                                ? const NeverScrollableScrollPhysics()
                                : const BouncingScrollPhysics(),
                            itemCount: photoCandidates.length,
                            onPageChanged: (idx) {
                              setDialogState(() {
                                activeIndex = idx;
                                resetZoom();
                              });
                              scrollThumbTo(idx);
                            },
                            itemBuilder: (_, idx) {
                              return GestureDetector(
                                onDoubleTapDown: (details) =>
                                    doubleTapDetails = details,
                                onDoubleTap: handleDoubleTap,
                                child: InteractiveViewer(
                                  transformationController:
                                      transformationController,
                                  minScale: 1.0,
                                  maxScale: 4.0,
                                  onInteractionEnd: (_) {
                                    final currentScale =
                                        transformationController.value
                                            .getMaxScaleOnAxis();
                                    final nowZoomed = currentScale > 1.05;
                                    if (nowZoomed != isZoomed) {
                                      setDialogState(
                                        () => isZoomed = nowZoomed,
                                      );
                                    }
                                  },
                                  child: _FallbackNetworkImage(
                                    candidates: photoCandidates[idx],
                                    fit: BoxFit.contain,
                                    errorBuilder: () => Center(
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.grey.shade400,
                                        size: 48,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (photoCandidates.length > 1) ...[
                            Positioned(
                              left: 8,
                              child: IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.9),
                                  foregroundColor: AppColors.textPrimary,
                                  elevation: 2,
                                ),
                                icon: const Icon(Icons.chevron_left),
                                onPressed: activeIndex > 0
                                    ? () {
                                        setDialogState(resetZoom);
                                        controller.previousPage(
                                          duration: const Duration(
                                            milliseconds: 250,
                                          ),
                                          curve: Curves.easeOut,
                                        );
                                      }
                                    : null,
                              ),
                            ),
                            Positioned(
                              right: 8,
                              child: IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.9),
                                  foregroundColor: AppColors.textPrimary,
                                  elevation: 2,
                                ),
                                icon: const Icon(Icons.chevron_right),
                                onPressed:
                                    activeIndex < photoCandidates.length - 1
                                        ? () {
                                            setDialogState(resetZoom);
                                            controller.nextPage(
                                              duration: const Duration(
                                                milliseconds: 250,
                                              ),
                                              curve: Curves.easeOut,
                                            );
                                          }
                                        : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // List Thumbnail Foto Horizontal
                    if (photoCandidates.length > 1) ...[
                      Divider(height: 1, color: Colors.grey.shade200),
                      Container(
                        height: 80,
                        width: double.infinity,
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: ListView.separated(
                          controller: thumbController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: photoCandidates.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final selected = idx == activeIndex;
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  activeIndex = idx;
                                  resetZoom();
                                });
                                controller.animateToPage(
                                  idx,
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                                scrollThumbTo(idx);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 64,
                                height: 60,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.primary
                                        : Colors.grey.shade300,
                                    width: selected ? 2.2 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: Opacity(
                                    opacity: selected ? 1.0 : 0.65,
                                    child: _FallbackNetworkImage(
                                      candidates: photoCandidates[idx],
                                      fit: BoxFit.cover,
                                      errorBuilder: () => Container(
                                        color: Colors.grey.shade100,
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          size: 18,
                                          color: Colors.grey.shade400,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ] else
                      const SizedBox(height: 12),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDetailModal(Map<String, dynamic> item) {
    final bool isRestaurant = item['isRestaurant'] == true;
    final String destId = (item['destination_id'] ?? '').toString();

    List<String> categories =
        (item['categories'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (categories.isEmpty &&
        (item['category']?.toString().isNotEmpty ?? false)) {
      categories = [item['category'].toString()];
    }

    String title = (item['title'] ?? 'Destinasi').toString();
    String subtitle =
        (item['subtitle'] ??
                (isRestaurant
                    ? 'Kuliner Kota Batam'
                    : 'Destinasi Wisata Kota Batam'))
            .toString();
    String kecamatan = (item['kecamatan'] ?? '').toString().trim();
    String address = (item['address'] ?? '').toString().trim();
    String priceLabel = isRestaurant ? 'Estimasi / Orang' : 'Tiket Masuk';
    String priceValue = (item['costEstimate'] ?? '-').toString();
    String thirdLabel = isRestaurant ? 'Jenis Hidangan' : 'Kategori Utama';
    String thirdValue =
        (item['thirdValue'] ??
                (categories.isNotEmpty ? categories.first : 'Destinasi'))
            .toString();
    String aboutTitle = isRestaurant ? 'Tentang Restoran' : 'Tentang Destinasi';
    String description = (item['desc'] ?? 'Deskripsi belum tersedia.')
        .toString();
    List<String> facilities =
        (item['facilities'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];

    bool didTriggerFetch = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (!didTriggerFetch && destId.isNotEmpty) {
              didTriggerFetch = true;
              final needsEnrichment =
                  kecamatan.isEmpty ||
                  address.isEmpty ||
                  (isRestaurant && facilities.isEmpty);
              if (needsEnrichment) {
                TripPlanService.fetchDestinationDetail(
                  destId,
                  isRestaurant: isRestaurant,
                ).then((detail) {
                  if (detail == null || !modalContext.mounted) return;
                  setModalState(() {
                    final rawKats = detail['kategoris'];
                    if (rawKats is List) {
                      final parsedKats = rawKats
                          .map(
                            (k) => k is Map
                                ? (k['nama_kategori'] ?? k['name'] ?? '')
                                      .toString()
                                      .trim()
                                : k.toString().trim(),
                          )
                          .where((s) => s.isNotEmpty)
                          .toList();
                      if (parsedKats.isNotEmpty) categories = parsedKats;
                    }

                    final rawKec = detail['kecamatan'];
                    if (rawKec is Map) {
                      final kName = (rawKec['nama_kecamatan'] ?? '')
                          .toString()
                          .trim();
                      if (kName.isNotEmpty) kecamatan = kName;
                    }

                    final rawAddr =
                        (detail['alamat_detail_wisata'] ??
                                detail['alamat_detail_restoran'] ??
                                detail['alamat'] ??
                                '')
                            .toString()
                            .trim();
                    if (rawAddr.isNotEmpty) address = rawAddr;

                    final rawDesc = (detail['deskripsi'] ?? '')
                        .toString()
                        .trim();
                    if (rawDesc.isNotEmpty) description = rawDesc;

                    if (isRestaurant) {
                      final tf = (detail['type_food'] ?? '').toString().trim();
                      if (tf.isNotEmpty) {
                        subtitle = 'Kuliner $tf • Batam';
                        thirdValue = tf;
                      }
                    } else if (categories.isNotEmpty) {
                      thirdValue = categories.first;
                    }

                    final rawFas = detail['fasilitas'];
                    if (rawFas is List) {
                      facilities = rawFas
                          .map(
                            (f) => f is Map
                                ? (f['nama_fasilitas'] ?? f['name'] ?? '')
                                      .toString()
                                      .trim()
                                : f.toString().trim(),
                          )
                          .where((s) => s.isNotEmpty)
                          .toList();
                    }
                  });
                });
              }
            }

            final locationDisplay = kecamatan.isNotEmpty
                ? (address.isNotEmpty
                      ? 'Kec. $kecamatan • $address'
                      : 'Kec. $kecamatan')
                : (address.isNotEmpty ? address : 'Kota Batam');

            final bool isWide = MediaQuery.of(context).size.width >= 600;

            return SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isWide ? 600 : double.infinity,
                    maxHeight: MediaQuery.of(context).size.height * 0.82,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isWide ? 26 : 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 44,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Data tempat bagian atas (tanpa foto)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['emoji'] as String? ?? '📍',
                              style: const TextStyle(fontSize: 28),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          locationDisplay,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (categories.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: categories
                                .map(
                                  (cat) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      cat,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // Tentang Destinasi
                        Text(
                          aboutTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          description,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Ringkasan Info Tempat (Harga, Kategori/Jenis Hidangan, Kecamatan)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              _buildModalInfoRow(priceLabel, priceValue),
                              const Divider(height: 14),
                              _buildModalInfoRow(thirdLabel, thirdValue),
                              if (kecamatan.isNotEmpty) ...[
                                const Divider(height: 14),
                                _buildModalInfoRow('Kecamatan', kecamatan),
                              ],
                            ],
                          ),
                        ),

                        // Fasilitas (ditampilkan hanya jika ada; disembunyikan jika kosong)
                        if (facilities.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Fasilitas Tersedia',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '${facilities.length} Fasilitas',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: facilities
                                .map(
                                  (fas) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          fas,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(modalContext),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Tutup',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildModalInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Color _getTimeColor(String timeOfDay) {
    switch (timeOfDay) {
      case 'PAGI':
        return Colors.blue.shade50;
      case 'SIANG':
        return Colors.amber.shade50;
      case 'SORE':
        return Colors.orange.shade50;
      case 'MALAM':
        return Colors.indigo.shade50;
      default:
        return Colors.grey.shade100;
    }
  }

  Color _getTimeTextColor(String timeOfDay) {
    switch (timeOfDay) {
      case 'PAGI':
        return Colors.blue.shade800;
      case 'SIANG':
        return Colors.amber.shade900;
      case 'SORE':
        return Colors.orange.shade900;
      case 'MALAM':
        return Colors.indigo.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  String _getDayThemeSubtitle(int dayIndex) {
    if (_days.isNotEmpty && dayIndex < _days.length) {
      final day = _days.firstWhere(
        (d) => d.urutanHari == dayIndex + 1,
        orElse: () => _days[dayIndex],
      );

      if (day.itemPerjalanan.isNotEmpty) {
        final names = day.itemPerjalanan
            .take(3)
            .map((item) => item.destinationName)
            .where((name) => name.isNotEmpty)
            .toList();

        if (names.isNotEmpty) {
          return names.join(' • ');
        }
      } else {
        return _isDraft
            ? 'Draf perjalanan • Belum ada destinasi ditentukan'
            : 'Rekomendasi AI • Belum ada destinasi ditentukan';
      }
    }

    if (widget.selectedThemes.isNotEmpty) {
      return widget.selectedThemes.join(', ');
    }

    return 'Draf perjalanan • Belum ada destinasi';
  }

  String _getDayBudgetEstimate(int dayIndex) {
    if (_days.isNotEmpty) {
      HariPerjalananModel? day;
      final matches = _days.where((d) => d.urutanHari == dayIndex + 1);

      if (matches.isNotEmpty) {
        day = matches.first;
      } else if (dayIndex >= 0 && dayIndex < _days.length) {
        day = _days[dayIndex];
      }

      if (day != null) {
        if (day.itemPerjalanan.isEmpty) {
          if (_isDraft) {
            return 'Rp 0 / orang (Draf - belum ada destinasi)';
          }
          return 'Rp 0 / orang (Belum ada destinasi)';
        }

        final total = day.estimasiBiaya;
        if (total > 0) {
          final formatted = total.toInt().toString().replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]}.',
          );

          return '~Rp $formatted / orang '
              '(Total estimasi aktivitas & kuliner hari ini)';
        } else {
          return 'Gratis / Bebas Biaya Tiket';
        }
      }
    }

    final items = _getDestinationsForDay(dayIndex);
    if (items.isEmpty) {
      if (_isDraft) {
        return 'Rp 0 / orang (Draf - belum ada destinasi)';
      }
      return 'Rp 0 / orang (Belum ada destinasi)';
    }

    return 'Gratis / Bebas Biaya Tiket';
  }

  HariPerjalananModel? _getDayByIndex(int dayIndex) {
    if (_days.isEmpty) return null;
    final matches = _days.where((d) => d.urutanHari == dayIndex + 1);
    if (matches.isNotEmpty) return matches.first;
    if (dayIndex >= 0 && dayIndex < _days.length) return _days[dayIndex];
    return null;
  }

  LatLng? _toValidLatLng(double? lat, double? lng) {
    if (lat == null || lng == null) return null;
    if (lat == 0 && lng == 0) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    return LatLng(lat, lng);
  }

  LatLng? _resolveLocationLatLng({
    required double? directLat,
    required double? directLng,
    required String? locId,
    required String? locName,
  }) {
    final direct = _toValidLatLng(directLat, directLng);
    if (direct != null) return direct;

    if (locId != null && locId.isNotEmpty) {
      for (final loc in _availableLocations) {
        if (loc.id == locId) {
          final parsed = _toValidLatLng(loc.latitude, loc.longitude);
          if (parsed != null) return parsed;
        }
      }
    }

    final targetName = locName?.trim().toLowerCase() ?? '';
    if (targetName.isNotEmpty) {
      for (final loc in _availableLocations) {
        if (loc.name.trim().toLowerCase() == targetName) {
          final parsed = _toValidLatLng(loc.latitude, loc.longitude);
          if (parsed != null) return parsed;
        }
      }
    }
    return null;
  }

  LatLng? _resolveItemLatLng(ItemPerjalananModel item) {
    final direct = _toValidLatLng(item.latitude, item.longitude);
    if (direct != null) return direct;

    final targetId = item.destinasiId;
    if (targetId.isNotEmpty) {
      for (final dest in _availableDestinations) {
        if (dest['id']?.toString() == targetId) {
          final rawLat = dest['latitude'];
          final rawLng = dest['longitude'];
          final lat = rawLat is num
              ? rawLat.toDouble()
              : double.tryParse(rawLat?.toString() ?? '');
          final lng = rawLng is num
              ? rawLng.toDouble()
              : double.tryParse(rawLng?.toString() ?? '');
          final parsed = _toValidLatLng(lat, lng);
          if (parsed != null) return parsed;
        }
      }
    }
    return null;
  }

  List<LatLng?> _resolveDayWaypoints(int dayIndex) {
    final day = _getDayByIndex(dayIndex);
    final items = day != null
        ? day.itemPerjalanan.take(_maxItemsPerDay).toList()
        : <ItemPerjalananModel>[];

    final startPoint = _resolveLocationLatLng(
      directLat: day?.lokasiAwalLat,
      directLng: day?.lokasiAwalLng,
      locId: day?.lokasiAwalId,
      locName: day?.lokasiAwal ?? widget.startLocation,
    );

    final endPoint = _resolveLocationLatLng(
      directLat: day?.lokasiAkhirLat,
      directLng: day?.lokasiAkhirLng,
      locId: day?.lokasiAkhirId,
      locName: day?.lokasiAkhir ?? widget.startLocation,
    );

    return [
      startPoint,
      for (final item in items) _resolveItemLatLng(item),
      endPoint,
    ];
  }

  String? _buildDayOsmCacheKey(int dayIndex) {
    final waypoints = _resolveDayWaypoints(dayIndex);
    if (waypoints.whereType<LatLng>().length < 2) return null;
    final signature = waypoints
        .map(
          (w) => w == null
              ? 'null'
              : '${w.latitude.toStringAsFixed(5)},${w.longitude.toStringAsFixed(5)}',
        )
        .join(';');
    return '$dayIndex|$signature';
  }

  _DayOsmSummary? _getOsmSummaryForDay(int dayIndex) {
    final key = _buildDayOsmCacheKey(dayIndex);
    if (key == null) return null;
    return _osmCache[key];
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double seconds, {bool approximate = false}) {
    final prefix = approximate ? '~' : '';
    final totalMinutes = (seconds / 60).round().clamp(1, 1440);
    if (totalMinutes < 60) {
      return '$prefix$totalMinutes menit';
    }
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (mins == 0) return '$prefix$hours jam';
    return '$prefix$hours jam $mins menit';
  }

  Future<void> _ensureOsmDistanceForDay(int dayIndex) async {
    final key = _buildDayOsmCacheKey(dayIndex);
    if (key == null) return;
    if (_osmCache.containsKey(key) || _osmLoadingKeys.contains(key)) return;

    final waypoints = _resolveDayWaypoints(dayIndex);
    _osmLoadingKeys.add(key);
    if (mounted) setState(() {});

    try {
      final segmentCount = waypoints.length - 1;
      final segments = <_OsmSegmentMetric>[];
      double totalMeters = 0;
      bool usedOsrm = false;

      // Kumpulkan index waypoint yang koordinatnya valid
      final validIndices = <int>[];
      for (int i = 0; i < waypoints.length; i++) {
        if (waypoints[i] != null) validIndices.add(i);
      }

      final Map<int, _OsmSegmentMetric> directPairResults = {};
      if (validIndices.length >= 2) {
        final coordPath = validIndices
            .map(
              (idx) =>
                  '${waypoints[idx]!.longitude},${waypoints[idx]!.latitude}',
            )
            .join(';');

        try {
          final uri = Uri.parse(
            '${AppConstants.osrmBaseUrl}/$coordPath?overview=false&steps=false',
          );
          final response = await http
              .get(uri, headers: {'Accept': 'application/json'})
              .timeout(const Duration(seconds: 10));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            if (data['code'] == 'Ok' &&
                data['routes'] is List &&
                (data['routes'] as List).isNotEmpty) {
              final legs = data['routes'][0]['legs'];
              if (legs is List && legs.length == validIndices.length - 1) {
                usedOsrm = true;
                for (int j = 0; j < legs.length; j++) {
                  final fromIdx = validIndices[j];
                  final toIdx = validIndices[j + 1];
                  // Simpan hanya untuk pasangan berurutan langsung
                  if (toIdx == fromIdx + 1) {
                    final dist =
                        (legs[j]['distance'] as num?)?.toDouble() ?? 0.0;
                    final dur =
                        (legs[j]['duration'] as num?)?.toDouble() ?? 0.0;
                    directPairResults[fromIdx] = _OsmSegmentMetric(
                      durationText: _formatDuration(dur),
                      distanceText: _formatDistance(dist),
                      routeLabel: 'Rute jalan OSM',
                      distanceMeters: dist,
                    );
                  }
                }
              }
            }
          }
        } catch (e) {
          debugPrint('OSRM route fetch error, fallback Haversine: $e');
        }
      }

      const haversine = Distance();
      for (int i = 0; i < segmentCount; i++) {
        final existing = directPairResults[i];
        if (existing != null) {
          segments.add(existing);
          totalMeters += existing.distanceMeters;
          continue;
        }

        final a = waypoints[i];
        final b = waypoints[i + 1];
        if (a != null && b != null) {
          final meters = haversine.as(LengthUnit.Meter, a, b);
          // Estimasi waktu tempuh rata-rata 35 km/jam (~9.72 m/s) jika OSRM offline
          final estSeconds = (meters / 9.72).clamp(60.0, 86400.0);
          totalMeters += meters;
          segments.add(
            _OsmSegmentMetric(
              durationText: _formatDuration(estSeconds, approximate: true),
              distanceText: '~${_formatDistance(meters)}',
              routeLabel: 'Estimasi jarak OSM',
              distanceMeters: meters,
            ),
          );
        } else {
          segments.add(
            const _OsmSegmentMetric(
              durationText: '-',
              distanceText: 'Koordinat belum tersedia',
              routeLabel: 'Perlu koordinat lokasi',
            ),
          );
        }
      }

      _osmCache[key] = _DayOsmSummary(
        segments: segments,
        totalDistanceMeters: totalMeters,
        isOsrm: usedOsrm,
      );
    } finally {
      _osmLoadingKeys.remove(key);
      if (mounted) setState(() {});
    }
  }

  List<Map<String, dynamic>> _getDestinationsForDay(int dayIndex) {
    if (_days.isNotEmpty) {
      final matchingDays = _days.where((d) => d.urutanHari == dayIndex + 1);

      if (matchingDays.isNotEmpty) {
        final matchedDay = matchingDays.first;
        final dayDate = matchedDay.tanggal ?? _getDateForDay(dayIndex);
        final dayItems = matchedDay.itemPerjalanan
            .take(_maxItemsPerDay)
            .toList();

        if (dayItems.isNotEmpty) {
          return dayItems.map((item) {
            String emoji = '📍';
            String timeOfDay = 'PAGI';

            // Mengambil jam dari departureTime
            final startHour =
                int.tryParse(item.departureTime.split(':').first) ?? 9;

            if (startHour < 12) {
              timeOfDay = 'PAGI';
            } else if (startHour < 15) {
              timeOfDay = 'SIANG';
            } else if (startHour < 18) {
              timeOfDay = 'SORE';
            } else {
              timeOfDay = 'MALAM';
            }

            // Mengambil informasi destinasi
            final lowType = item.type.toLowerCase();

            final kategori =
                item.destinasi?['kategori']?.toString() ??
                item.destinasi?['nama_kategori']?.toString() ??
                '';

            final lowKat = kategori.toLowerCase();

            // Menentukan emoji berdasarkan tipe dan kategori
            if (lowType.contains('restoran')) {
              emoji = '🦞';
            } else if (lowKat.contains('kuliner') ||
                lowKat.contains('seafood') ||
                lowKat.contains('santap')) {
              emoji = '🦞';
            } else if (lowKat.contains('pantai') || lowKat.contains('bahari')) {
              emoji = '🏖️';
            } else if (lowKat.contains('sejarah') ||
                lowKat.contains('museum')) {
              emoji = '🏛️';
            } else if (lowKat.contains('belanja') || lowKat.contains('mall')) {
              emoji = '🛍️';
            } else if (lowKat.contains('alam') || lowKat.contains('taman')) {
              emoji = '🌲';
            }

            // Mengubah HH:mm:ss menjadi HH:mm
            String formatTime(String time) {
              final parts = time.split(':');

              if (parts.length >= 2) {
                return '${parts[0]}:${parts[1]}';
              }

              return time;
            }

            final startTime = formatTime(item.departureTime);
            final endTime = formatTime(item.arrivalTime);
            final visitSchedule = '$startTime - $endTime WIB';

            final isRestaurant = lowType.contains('restoran');

            Map<String, dynamic>? matchedPickerDest;
            if (item.destinasiId.isNotEmpty) {
              for (final dest in _availableDestinations) {
                if (dest['id']?.toString() == item.destinasiId) {
                  matchedPickerDest = dest;
                  break;
                }
              }
            }

            List<Map<String, dynamic>> schedules = item.jamOperasis;
            if (schedules.isEmpty &&
                matchedPickerDest != null &&
                matchedPickerDest['jam_operasis'] is List) {
              schedules = (matchedPickerDest['jam_operasis'] as List)
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            }

            final openingHours =
                ItemPerjalananModel.formatOpeningHoursForWeekday(
                  schedules,
                  dayDate.weekday,
                );
            final openingHoursDetail =
                ItemPerjalananModel.formatAllOpeningHours(schedules);
            final isClosed = openingHours.toLowerCase().startsWith('tutup');

            // Harga per destinasi (dari item.destinasi atau fallback picker)
            double itemPrice = item.estimasiBiaya;
            if (itemPrice <= 0 && matchedPickerDest != null) {
              final rawPrice = matchedPickerDest['price'];
              itemPrice = rawPrice is num
                  ? rawPrice.toDouble()
                  : double.tryParse(rawPrice?.toString() ?? '') ?? 0;
            }
            final costEstimate = ItemPerjalananModel.formatCostEstimate(
              itemPrice,
              isRestaurant: isRestaurant,
            );

            // Daftar foto destinasi untuk carousel
            final rawPaths = <String>[...item.rawPhotoPaths];
            if (rawPaths.isEmpty && matchedPickerDest != null) {
              final pickerFotos = matchedPickerDest['foto_destinasis'];
              if (pickerFotos is List) {
                for (final f in pickerFotos) {
                  if (f is Map) {
                    final u =
                        (f['link_photo'] ??
                                f['url_foto_destinasi'] ??
                                f['url_foto_restoran'] ??
                                f['foto'])
                            ?.toString()
                            .trim();
                    if (u != null && u.isNotEmpty && !rawPaths.contains(u)) {
                      rawPaths.add(u);
                    }
                  }
                }
              }
              final singlePhoto = matchedPickerDest['photo']?.toString().trim();
              if (singlePhoto != null &&
                  singlePhoto.isNotEmpty &&
                  !rawPaths.contains(singlePhoto)) {
                rawPaths.add(singlePhoto);
              }
            }
            final photoCandidates = rawPaths
                .map(
                  (p) => TripPlanService.resolveAdminPhotoCandidates(
                    p,
                    isRestaurant: isRestaurant,
                  ),
                )
                .where((list) => list.isNotEmpty)
                .toList();

            final rawDesc =
                (item.destinasi?['deskripsi'] ??
                        matchedPickerDest?['desc'] ??
                        '')
                    .toString()
                    .trim();

            final categories = <String>[...item.categoryNames];
            if (categories.isEmpty && matchedPickerDest != null) {
              final rawKats = matchedPickerDest['kategoris'];
              if (rawKats is List) {
                for (final k in rawKats) {
                  final name = k is Map
                      ? (k['nama_kategori'] ?? k['name'] ?? '')
                            .toString()
                            .trim()
                      : k.toString().trim();
                  if (name.isNotEmpty && !categories.contains(name)) {
                    categories.add(name);
                  }
                }
              }
              final singleKat = (matchedPickerDest['category'] ?? '')
                  .toString()
                  .trim();
              if (singleKat.isNotEmpty && !categories.contains(singleKat)) {
                categories.add(singleKat);
              }
            }
            if (categories.isEmpty && kategori.isNotEmpty) {
              categories.add(kategori);
            }

            final facilities = <String>[...item.facilities];
            if (facilities.isEmpty &&
                matchedPickerDest != null &&
                matchedPickerDest['fasilitas'] is List) {
              for (final f in matchedPickerDest['fasilitas'] as List) {
                final name = f is Map
                    ? (f['nama_fasilitas'] ?? f['name'] ?? '').toString().trim()
                    : f.toString().trim();
                if (name.isNotEmpty && !facilities.contains(name)) {
                  facilities.add(name);
                }
              }
            }

            final kecamatan = item.kecamatanName.isNotEmpty
                ? item.kecamatanName
                : (matchedPickerDest?['area'] ?? '').toString().trim();
            final address = item.alamatDetail.isNotEmpty
                ? item.alamatDetail
                : (matchedPickerDest?['alamat'] ?? '').toString().trim();
            final typeFood = item.typeFood.isNotEmpty
                ? item.typeFood
                : (matchedPickerDest?['type_food'] ?? '').toString().trim();
            final subtitle = isRestaurant
                ? (typeFood.isNotEmpty
                      ? 'Kuliner $typeFood • Batam'
                      : 'Kuliner Kota Batam')
                : 'Destinasi Wisata Kota Batam';
            final primaryCategory = categories.isNotEmpty
                ? categories.first
                : (kategori.isNotEmpty ? kategori : item.type);
            final thirdValue = isRestaurant && typeFood.isNotEmpty
                ? typeFood
                : primaryCategory;

            final coords = _resolveItemLatLng(item);

            return {
              'id_item': item.idItem,
              'destination_id': item.destinasiId,
              'isRestaurant': isRestaurant,
              'latitude': coords?.latitude,
              'longitude': coords?.longitude,
              'emoji': emoji,
              'timeOfDay': timeOfDay,
              'timeSlot': visitSchedule,
              'visitSchedule': visitSchedule,
              'openingHours': openingHours,
              'openingHoursDetail': openingHoursDetail,
              'isClosed': isClosed,
              'photoCandidates': photoCandidates,
              'title': item.destinationName,
              'subtitle': subtitle,
              'kecamatan': kecamatan,
              'address': address,
              'categories': categories,
              'facilities': facilities,
              'thirdValue': thirdValue,
              'category': primaryCategory,
              'desc': rawDesc.isNotEmpty
                  ? rawDesc
                  : (isRestaurant
                        ? 'Destinasi kuliner rekomendasi di Pulau Batam.'
                        : 'Destinasi wisata rekomendasi di Pulau Batam.'),
              'duration': '$startTime s.d. $endTime',
              'costEstimate': costEstimate,
            };
          }).toList();
        }
      }
    }

    // Pertahankan seluruh fallback destinasi statis milikmu
    // mulai dari if (dayIndex == 0) sampai akhir fungsi.

    return [];
  }
}

/// Kotak placeholder foto kosong bergaya tabel Web Admin
Widget _buildAdminEmptyPhotoBox({
  double iconSize = 24,
  double borderRadius = 12,
  bool isLoading = false,
}) {
  return Container(
    width: double.infinity,
    height: double.infinity,
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: const Color(0xFFE2E8F0)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Center(
      child: isLoading
          ? SizedBox(
              width: iconSize * 0.75,
              height: iconSize * 0.75,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
              ),
            )
          : Icon(
              Icons.image_outlined,
              size: iconSize,
              color: const Color(0xFFCBD5E1),
            ),
    ),
  );
}

class _FallbackNetworkImage extends StatefulWidget {
  final List<String> candidates;
  final BoxFit fit;
  final Widget Function()? loadingBuilder;
  final Widget Function() errorBuilder;

  const _FallbackNetworkImage({
    required this.candidates,
    required this.fit,
    this.loadingBuilder,
    required this.errorBuilder,
  });

  @override
  State<_FallbackNetworkImage> createState() => _FallbackNetworkImageState();
}

class _FallbackNetworkImageState extends State<_FallbackNetworkImage> {
  int _candidateIndex = 0;

  @override
  void didUpdateWidget(covariant _FallbackNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.candidates.length != widget.candidates.length ||
        (widget.candidates.isNotEmpty &&
            oldWidget.candidates.isNotEmpty &&
            oldWidget.candidates.first != widget.candidates.first)) {
      _candidateIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.candidates.isEmpty ||
        _candidateIndex >= widget.candidates.length) {
      return widget.errorBuilder();
    }

    final url = widget.candidates[_candidateIndex];
    return Image.network(
      url,
      fit: widget.fit,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return widget.loadingBuilder?.call() ?? const SizedBox.shrink();
      },
      errorBuilder: (_, _, _) {
        if (_candidateIndex + 1 < widget.candidates.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _candidateIndex++);
            }
          });
          return widget.loadingBuilder?.call() ?? const SizedBox.shrink();
        }
        return widget.errorBuilder();
      },
    );
  }
}

class _DestinationPhotoCarousel extends StatefulWidget {
  final List<List<String>> photoCandidates;
  final String title;
  final String fallbackEmoji;
  final double width;
  final double height;
  final void Function(int index)? onTapPhoto;

  const _DestinationPhotoCarousel({
    super.key,
    required this.photoCandidates,
    required this.title,
    required this.fallbackEmoji,
    required this.width,
    required this.height,
    this.onTapPhoto,
  });

  @override
  State<_DestinationPhotoCarousel> createState() =>
      _DestinationPhotoCarouselState();
}

class _DestinationPhotoCarouselState extends State<_DestinationPhotoCarousel> {
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didUpdateWidget(covariant _DestinationPhotoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentIndex >= widget.photoCandidates.length &&
        widget.photoCandidates.isNotEmpty) {
      _currentIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photoCandidates;

    if (photos.isEmpty) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: _buildAdminEmptyPhotoBox(iconSize: 28, borderRadius: 14),
      );
    }

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: photos.length,
              onPageChanged: (idx) {
                if (mounted) {
                  setState(() => _currentIndex = idx);
                }
              },
              itemBuilder: (_, idx) {
                return GestureDetector(
                  onTap: () => widget.onTapPhoto?.call(idx),
                  child: _FallbackNetworkImage(
                    candidates: photos[idx],
                    fit: BoxFit.cover,
                    loadingBuilder: () => Container(
                      color: const Color(0xFFF1F5F9),
                      child: const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    errorBuilder: () => _buildAdminEmptyPhotoBox(
                      iconSize: 24,
                      borderRadius: 14,
                    ),
                  ),
                );
              },
            ),
            if (photos.length > 1) ...[
              // Badge jumlah foto di pojok kanan atas
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_currentIndex + 1}/${photos.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              // Tombol panah geser kiri/kanan agar tetap mudah diakses
              if (_currentIndex > 0)
                Positioned(
                  left: 3,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: InkWell(
                      onTap: () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_left,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_currentIndex < photos.length - 1)
                Positioned(
                  right: 3,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: InkWell(
                      onTap: () => _pageController.nextPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              // Indikator titik carousel di bawah
              Positioned(
                bottom: 5,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(photos.length, (idx) {
                    final active = idx == _currentIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: active ? 10 : 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: active ? Colors.white : Colors.white54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

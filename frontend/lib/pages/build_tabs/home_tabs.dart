import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/components/font/noto_font.dart';
import 'package:frontend/components/search_and_filter.dart';
import 'package:frontend/pages/build_tabs/detail_destination_tabs.dart';
import 'package:frontend/services/api_service.dart';
import 'package:http/http.dart' as http;

import 'package:frontend/components/slider_home.dart';
import 'package:frontend/core/theme/app_colors.dart';

class HomeTabs extends StatefulWidget {
  final VoidCallback onSeeAllPressed;
  final void Function({String keyword, String filter, Set<String> categories})
  onNavigateToExplore;

  const HomeTabs({
    super.key,
    required this.onSeeAllPressed,
    required this.onNavigateToExplore,
  });

  @override
  State<HomeTabs> createState() => _HomeTabsState();
}

class _HomeTabsState extends State<HomeTabs> {
  int currentIndex = 0;

  final String _homeSelectedFilter = 'Semua';
  final Set<String> _homeSelectedCategories = {};
  // ==========================================
  // VARIABEL API & STATE
  // ==========================================
  bool _isLoading = true;
  List _destinations = [];
  List _restaurants = [];
  final TextEditingController _homeSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchHomeData();
  }

  @override
  void dispose() {
    _homeSearchController.dispose();
    super.dispose();
  }

  String _resolveImageUrl(dynamic linkFoto, String endpointType) {
    if (linkFoto == null || linkFoto.toString().trim().isEmpty) {
      return 'http://127.0.0.1:8000/storage/placeholder.jpg';
    }

    final String fotoStr = linkFoto.toString().trim();

    if (fotoStr.startsWith('http://') || fotoStr.startsWith('https://')) {
      return fotoStr;
    }

    if (endpointType == 'wisata') {
      return ApiService.fotoWisataUrl(fotoStr);
    } else {
      return ApiService.fotoRestoranUrl(fotoStr);
    }
  }

  Future<void> _fetchHomeData() async {
    setState(() {
      _isLoading = true;
    });

    await Future.wait([_fetchDestinations(), _fetchRestaurants()]);

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _fetchDestinations() async {
    try {
      final response = await http.get(
        Uri.parse(ApiService.wisataUrl),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);

        final List<dynamic> items = jsonResponse is List
            ? jsonResponse
            : (jsonResponse['data'] as List<dynamic>? ?? []);

        _destinations = items.take(8).map((item) {
          final destination = Map<String, dynamic>.from(item);

          final kategoris = destination['kategoris'] as List<dynamic>? ?? [];

          final kategori = kategoris.isNotEmpty
              ? kategoris[0]['nama_kategori'] ?? 'Wisata'
              : 'Wisata';

          final fotoDestinasis =
              destination['foto_destinasis'] as List<dynamic>? ?? [];

          final linkFoto = fotoDestinasis.isNotEmpty
              ? fotoDestinasis[0]['link_photo']
              : null;

          final imageUrl = _resolveImageUrl(
            linkFoto ?? destination['image_url'],
            'wisata',
          );

          final kecamatan = destination['kecamatan'];

          return {
            ...destination,
            'id': destination['id_wisata']?.toString() ?? '',
            'title': destination['nama_wisata'] ?? 'Destinasi Wisata',
            'desc':
                destination['deskripsi_wisata'] ??
                destination['deskripsi'] ??
                '',
            'tag': kategori,
            'district': kecamatan is Map
                ? kecamatan['nama_kecamatan'] ?? ''
                : '',
            'address': destination['alamat_detail_wisata'] ?? 'Kecamatan Batam',
            'price': destination['harga_tiket_masuk'] ?? 'Gratis',
            'image': imageUrl,
            'rating': double.tryParse('${destination['rating']}') ?? 4.8,
            'total_visit': destination['total_visit'] ?? '85k+ visit',
          };
        }).toList();
      } else {
        debugPrint('Gagal mengambil wisata: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching destinations: $e');
    }
  }

  Future<void> _fetchRestaurants() async {
    try {
      final responseResto = await http.get(
        Uri.parse(ApiService.restoranUrl),
        headers: {'Accept': 'application/json'},
      );

      if (responseResto.statusCode == 200) {
        final jsonResponseResto = jsonDecode(responseResto.body);

        final List<dynamic> items = jsonResponseResto is List
            ? jsonResponseResto
            : (jsonResponseResto['data'] as List<dynamic>? ?? []);

        _restaurants = items.take(5).map((item) {
          final resto = Map<String, dynamic>.from(item);

          final fotoResto = resto['foto_destinasis'] as List<dynamic>? ?? [];

          final linkFoto = fotoResto.isNotEmpty
              ? fotoResto[0]['link_photo']
              : null;

          final imageUrl = _resolveImageUrl(
            linkFoto ?? resto['image_url'],
            'restoran',
          );

          final kecamatan = resto['kecamatan'];

          return {
            ...resto,
            'id': resto['id_restoran']?.toString() ?? '',
            'title': resto['nama_restoran'] ?? 'Restoran Pilihan',
            'location': kecamatan is Map
                ? kecamatan['nama_kecamatan'] ?? 'Kelong Apung'
                : 'Kelong Apung',
            'price': resto['harga_makan_per_orang'] != null
                ? 'Rp ${double.tryParse(resto['harga_makan_per_orang'].toString())?.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => "${m[1]}.") ?? resto['harga_makan_per_orang']}'
                : (resto['harga_rata_rata'] ?? 'Rp 45.000'),
            'desc': resto['deskripsi'] ?? 'Kuliner lezat khas Batam.',
            'jam': resto['jam_operasional'] ?? '10:00 - 21:00 WIB',
            'image': imageUrl,
            'jenis_data': 'restoran',
          };
        }).toList();
      } else {
        debugPrint('Gagal mengambil restoran: ${responseResto.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching restaurants: $e');

      _restaurants = [
        {
          'title': 'Gonggong Rebus Piayu Laut',
          'location': 'Kelong Apung',
          'price': 'Rp 45.000',
          'desc':
              'Siput laut khas Kepri dengan sambal asam pedas jeruk kesturi.',
          'jam': '10:00 - 21:00 WIB',
          'image': _resolveImageUrl('placeholder.jpg', 'restoran'),
          'jenis_data': 'restoran',
        },
        {
          'title': 'Mie Lendir Harum Manis',
          'location': 'Sarapan Favorit',
          'price': 'Rp 18.000',
          'desc': 'Kuah kacang kental rempah ubi manis telur rebus khas Tanjungpinang.',
          'jam': '06:30 - 13:00 WIB',
          'image': _resolveImageUrl('placeholder.jpg', 'restoran'),
          'jenis_data': 'restoran',
        },
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: CircularProgressIndicator(color: Color(0xFF00685F)),
        ),
      );
    }

    // Ambil 3 teratas untuk Destinasi Populer
    final popularDestinations = List.from(
      _destinations,
    )..sort((a, b) => (b['rating'] as double).compareTo(a['rating'] as double));
    final top3Popular = popularDestinations.take(3).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 600;
        final double horizontalPadding = isWide ? 24 : 16;

        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Slider melebar penuh mengikuti layar
                    const AutoSlider(),
                    const SizedBox(height: 20),

                    CustomSearchBar(
                      controller: _homeSearchController,
                      onChanged: (_) {},
                      readOnly: false,
                      selectedFilter: _homeSelectedFilter,
                      selectedCategories: _homeSelectedCategories,
                      onApplyFilter: (_) {},
                      onApplyCategories: (_) {},
                      onSubmitted: (keyword) {
                        widget.onNavigateToExplore(
                          keyword: keyword,
                          filter: _homeSelectedFilter,
                          categories: _homeSelectedCategories,
                        );
                      },
                      onApply: (filter, categories) {
                        widget.onNavigateToExplore(
                          keyword: _homeSearchController.text,
                          filter: filter,
                          categories: categories,
                        );
                      },
                    ),

                    const SizedBox(height: 30),
                    const ManropeFont(
                      'Jelajahi Batam',
                      style: TextStyle(color: Color(0xFF00685F), fontSize: 16),
                    ),

                    // Header Destinasi
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(height: 4),
                              NotoFont(
                                'Rekomendasi Terbaik di Batam',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: widget.onSeeAllPressed,
                          child: const Row(
                            children: [
                              ManropeFont('Lihat Semua'),
                              Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Destinasi: Tetap Horizontal Slider di semua ukuran layar
                    SizedBox(
                      height: 350,
                      child: _destinations.isEmpty
                          ? const Center(
                              child: ManropeFont('Belum ada data destinasi'),
                            )
                          : ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _destinations.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 16),
                              itemBuilder: (context, index) {
                                final dest = _destinations[index];
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            DetailDestinationTabs(
                                              wisataId: dest['id'],
                                            ),
                                      ),
                                    );
                                  },
                                  child: _buildDestinationCard(
                                    dest['title'],
                                    dest['desc'],
                                    dest['district'],
                                    dest['price'],
                                    dest['image'],
                                    isGrid: false,
                                  ),
                                );
                              },
                            ),
                    ),

                    const SizedBox(height: 28),
                    const ManropeFont(
                      'Pilihan Restoran & Kuliner',
                      style: TextStyle(color: AppColors.tertiary, fontSize: 16),
                    ),

                    // Header Kuliner/Restoran
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(height: 4),
                              NotoFont(
                                'Kuliner Ikonik Batam',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () =>
                              widget.onNavigateToExplore(filter: 'Restoran'),
                          child: const Row(
                            children: [
                              ManropeFont('Jelajah Rasa'),
                              Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Restoran: List vertikal di mobile, Grid 2x2 di atas mobile
                    if (isWide)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _restaurants.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              mainAxisExtent: 185,
                            ),
                        itemBuilder: (context, index) {
                          final resto = _restaurants[index];
                          return GestureDetector(
                            onTap: () {
                              final id = resto['id']?.toString() ?? '';
                              if (id.isNotEmpty) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => DetailDestinationTabs(
                                      wisataId: id,
                                      jenis: 'restoran',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: _buildFoodCard(
                              resto['title'],
                              resto['location'],
                              resto['price'],
                              resto['desc'],
                              resto['jam'],
                              resto['image'],
                            ),
                          );
                        },
                      )
                    else
                      Column(
                        children: _restaurants.map((resto) {
                          return GestureDetector(
                            onTap: () {
                              final id = resto['id']?.toString() ?? '';
                              if (id.isNotEmpty) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => DetailDestinationTabs(
                                      wisataId: id,
                                      jenis: 'restoran',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: _buildFoodCard(
                              resto['title'],
                              resto['location'],
                              resto['price'],
                              resto['desc'],
                              resto['jam'],
                              resto['image'],
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 28),
                    const ManropeFont(
                      'PALING RAMAI DIKUNJUNGI',
                      style: TextStyle(
                        color: Color(0xFF006399),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const NotoFont(
                      'Destinasi Terpopuler di Batam',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Destinasi Populer: List di mobile, Grid 3 kolom (3x3) di atas mobile
                    if (isWide)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: top3Popular.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              mainAxisExtent: 90,
                            ),
                        itemBuilder: (context, index) {
                          final dest = top3Popular[index];
                          final colors = [0xFFC05400, 0xFF00685F, 0xFF006399];
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => DetailDestinationTabs(
                                    wisataId: dest['id'],
                                  ),
                                ),
                              );
                            },
                            child: _buildPopularDestinationCard(
                              colors[index % colors.length],
                              '#${index + 1}',
                              dest['title'],
                              dest['total_visit'],
                              dest['district'],
                            ),
                          );
                        },
                      )
                    else
                      Column(
                        children: List.generate(top3Popular.length, (index) {
                          final dest = top3Popular[index];
                          final colors = [0xFFC05400, 0xFF00685F, 0xFF006399];
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => DetailDestinationTabs(
                                    wisataId: dest['id'],
                                  ),
                                ),
                              );
                            },
                            child: _buildPopularDestinationCard(
                              colors[index % colors.length],
                              '#${index + 1}',
                              dest['title'],
                              dest['total_visit'],
                              dest['district'],
                            ),
                          );
                        }),
                      ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- FUNGSI HELPER CARD ---

  Widget _buildDestinationCard(
    String title,
    String desc,
    String district,
    String price,
    String image, {
    bool isGrid = false,
  }) {
    return SizedBox(
      width: isGrid ? double.infinity : 340,
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 150,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    image: DecorationImage(
                      image: NetworkImage(image),
                      fit: BoxFit.cover,
                      onError: (_, __) {},
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: const Icon(Icons.bookmark_outline, size: 20),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: ManropeFont(
                      district,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NotoFont(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ManropeFont(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const Divider(thickness: 0.25),
                  const SizedBox(height: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ManropeFont(
                        'Tiket Masuk',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      ManropeFont(
                        (double.tryParse(price.toString()) ?? 0) == 0
                            ? 'Gratis'
                            : "Rp $price",
                        style: const TextStyle(
                          color: Color(0xFF00685F),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodCard(
    String title,
    String location,
    String price,
    String desc,
    String jam,
    String image,
  ) {
    return SizedBox(
      width: double.infinity,
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                height: 140,
                width: 140,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(12),
                  image: DecorationImage(
                    image: NetworkImage(image),
                    fit: BoxFit.cover,
                    onError: (_, __) {},
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00685F)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: ManropeFont(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF00685F),
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.clock,
                              size: 14,
                              color: AppColors.tertiary,
                            ),
                            const SizedBox(width: 4),
                            ManropeFont(
                              jam,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    NotoFont(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ManropeFont(
                      desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ManropeFont(
                          price,
                          style: const TextStyle(
                            color: AppColors.tertiary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const ManropeFont(
                          ' / Porsi',
                          style: TextStyle(
                            color: AppColors.tertiary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopularDestinationCard(
    int color,
    String rank,
    String title,
    String totalVisit,
    String desc,
  ) {
    return SizedBox(
      width: double.infinity,
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                height: 50,
                width: 50,
                decoration: BoxDecoration(
                  color: Color(color),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: ManropeFont(
                    rank,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ManropeFont(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ManropeFont(
                      desc,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF00685F).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ManropeFont(
                  totalVisit,
                  style: const TextStyle(
                    color: Color(0xFF00685F),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

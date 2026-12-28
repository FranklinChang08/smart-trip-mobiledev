import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/components/font/manrope_font.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/pages/build_tabs/map_screen.dart';
import 'package:frontend/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class DetailDestinationTabs extends ConsumerStatefulWidget {
  final String wisataId;

  /// Mendukung: 'wisata', 'restoran', 'penginapan', 'hotel', 'transportasi', 'titik_lokasi'
  final String jenis;

  const DetailDestinationTabs({
    super.key,
    required this.wisataId,
    this.jenis = 'wisata',
  });

  @override
  ConsumerState<DetailDestinationTabs> createState() =>
      _DetailDestinationTabsState();
}

class _DetailDestinationTabsState extends ConsumerState<DetailDestinationTabs> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _detailData;

  String get _normalizedJenis => widget.jenis.toLowerCase().trim();
  bool get _isRestoran => _normalizedJenis == 'restoran';
  bool get _isTitikLokasi =>
      _normalizedJenis == 'penginapan' ||
      _normalizedJenis == 'hotel' ||
      _normalizedJenis == 'transportasi' ||
      _normalizedJenis == 'titik_lokasi';

  static const Map<int, String> _dayNames = <int, String>{
    1: 'Senin',
    2: 'Selasa',
    3: 'Rabu',
    4: 'Kamis',
    5: 'Jumat',
    6: 'Sabtu',
    7: 'Minggu',
  };

  @override
  void initState() {
    super.initState();
    _fetchDetailDestination();
  }

  String _formatNumber(dynamic number) {
    if (number == null) return '0';
    try {
      final double val = double.parse(number.toString());
      final int intVal = val.toInt();
      return intVal.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]}.',
      );
    } catch (_) {
      return number.toString();
    }
  }

  String _resolvePhotoUrl(
    dynamic path, {
    required bool isHotel,
    required bool isTransport,
  }) {
    if (_isRestoran) return ApiService.fotoRestoranUrl(path);
    if (isHotel) return ApiService.fotoPenginapanUrl(path);
    if (isTransport) return ApiService.fotoTransportasiUrl(path);
    return ApiService.fotoWisataUrl(path);
  }

  /// Mengambil koordinat dari kolom latitude/longitude atau mengekstrak dari link_on_maps
  LatLng? _extractCoordinates(Map<String, dynamic> destination) {
    final rawLat = destination['latitude'] ?? destination['lat'];
    final rawLng =
        destination['longitude'] ?? destination['lng'] ?? destination['lon'];

    final lat = double.tryParse(rawLat?.toString() ?? '');
    final lng = double.tryParse(rawLng?.toString() ?? '');
    if (lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      return LatLng(lat, lng);
    }

    final mapsLink = (destination['link_on_maps'] ?? '').toString();
    final regex = RegExp(r'[@=](-?\d+\.\d+),\s*(-?\d+\.\d+)');
    final match = regex.firstMatch(mapsLink);
    if (match != null) {
      final parsedLat = double.tryParse(match.group(1)!);
      final parsedLng = double.tryParse(match.group(2)!);
      if (parsedLat != null && parsedLng != null) {
        return LatLng(parsedLat, parsedLng);
      }
    }

    return null;
  }

  String _formatTime(dynamic rawTime) {
    if (rawTime == null) return '';
    final str = rawTime.toString().trim();
    if (str.length >= 5) return str.substring(0, 5);
    return str;
  }

  /// Mengubah input angka/teks hari tunggal menjadi indeks 1..7 (Senin=1 .. Minggu=7)
  int? _parseSingleDayIndex(dynamic raw) {
    if (raw == null) return null;
    final trimmed = raw.toString().trim().toLowerCase();
    if (trimmed.isEmpty) return null;

    final asInt = int.tryParse(trimmed);
    if (asInt != null) {
      if (asInt == 0 || asInt == 7) return 7;
      if (asInt >= 1 && asInt <= 6) return asInt;
    }

    if (trimmed.startsWith('senin')) return 1;
    if (trimmed.startsWith('selasa')) return 2;
    if (trimmed.startsWith('rabu')) return 3;
    if (trimmed.startsWith('kamis')) return 4;
    if (trimmed.startsWith('jumat') || trimmed.startsWith("jum'at")) return 5;
    if (trimmed.startsWith('sabtu')) return 6;
    if (trimmed.startsWith('minggu') || trimmed.startsWith('ahad')) return 7;

    return null;
  }

  /// Mengembalikan daftar indeks hari (1..7) yang dicakup oleh sebuah entry jadwal
  List<int> _expandDayRange(int start, int end) {
    if (start == end) return [start];
    if (start < end) {
      return [for (int d = start; d <= end; d++) d];
    }
    // Wrap-around (misal: Sabtu (6) - Senin (1))
    return [
      for (int d = start; d <= 7; d++) d,
      for (int d = 1; d <= end; d++) d,
    ];
  }

  /// Konversi angka hari (1=Senin .. 7=Minggu, 0=Minggu) atau string rentang angka ke nama hari Indonesia
  String _mapDayName(dynamic rawDay) {
    if (rawDay == null) return '';
    final trimmed = rawDay.toString().trim();
    if (trimmed.isEmpty) return '';

    final singleIdx = _parseSingleDayIndex(trimmed);
    if (singleIdx != null) {
      return _dayNames[singleIdx]!;
    }

    // Jika berupa rentang angka dalam string (misal: "1-5" atau "1 - 5" atau "6 s/d 7")
    final rangeMatch = RegExp(
      r'^(\d)\s*(?:-|–|—|s/d|sd|sampai|to)\s*(\d)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (rangeMatch != null) {
      final start = _parseSingleDayIndex(rangeMatch.group(1));
      final end = _parseSingleDayIndex(rangeMatch.group(2));
      if (start != null && end != null) {
        return start == end
            ? _dayNames[start]!
            : '${_dayNames[start]} - ${_dayNames[end]}';
      }
    }

    return trimmed;
  }

  /// Menentukan urutan kronologis hari (Senin = 1 ... Minggu = 7) berdasarkan hari awal jadwal
  int _dayOrderRank(String label) {
    final normalized = label.toLowerCase().trim();
    if (normalized.startsWith('senin')) return 1;
    if (normalized.startsWith('selasa')) return 2;
    if (normalized.startsWith('rabu')) return 3;
    if (normalized.startsWith('kamis')) return 4;
    if (normalized.startsWith('jumat') || normalized.startsWith("jum'at")) {
      return 5;
    }
    if (normalized.startsWith('sabtu')) return 6;
    if (normalized.startsWith('minggu') || normalized.startsWith('ahad')) {
      return 7;
    }
    if (normalized.startsWith('setiap')) return 8;
    return 99;
  }

  /// Mengelompokkan hari-hari yang kosong (tidak ada di jadwal buka) menjadi entri "Tutup"
  List _buildClosedSchedules(Set<int> openDays) {
    final closedDays = [
      for (int d = 1; d <= 7; d++)
        if (!openDays.contains(d)) d,
    ];

    if (closedDays.isEmpty) return const [];

    final result = [];
    int rangeStart = closedDays.first;
    int prev = closedDays.first;

    for (int i = 1; i <= closedDays.length; i++) {
      final current = i < closedDays.length ? closedDays[i] : null;
      if (current != null && current == prev + 1) {
        prev = current;
      } else {
        final label = rangeStart == prev
            ? _dayNames[rangeStart]!
            : '${_dayNames[rangeStart]} - ${_dayNames[prev]}';
        result.add({'hari': label, 'jam': 'Tutup', 'is_closed': 'true'});
        if (current != null) {
          rangeStart = current;
          prev = current;
        }
      }
    }

    return result;
  }

  IconData _platformIcon(String urlFrom) {
    final lower = urlFrom.toLowerCase();
    if (lower.contains('youtube')) return Icons.play_circle_outline_rounded;
    if (lower.contains('instagram') ||
        lower.contains('tiktok') ||
        lower.contains('facebook')) {
      return Icons.share_outlined;
    }
    if (lower.contains('whatsapp') || lower.contains('wa')) {
      return Icons.chat_outlined;
    }
    if (lower.contains('traveloka') ||
        lower.contains('agoda') ||
        lower.contains('tiket')) {
      return Icons.confirmation_number_outlined;
    }
    return Icons.link_rounded;
  }

  Future<void> _fetchDetailDestination() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final String url;
      if (_isRestoran) {
        url = ApiService.detailRestoranUrl(widget.wisataId);
      } else if (_isTitikLokasi) {
        url = ApiService.detailTitikLokasiUrl(widget.wisataId);
      } else {
        url = ApiService.detailWisataUrl(widget.wisataId);
      }

      final response = await http.get(
        Uri.parse(url),
        headers: ApiService.headers,
      );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        final rawData = jsonResponse is Map && jsonResponse.containsKey('data')
            ? jsonResponse['data']
            : jsonResponse;

        if (rawData == null) {
          throw Exception('Data destinasi kosong.');
        }

        final destination = Map<String, dynamic>.from(rawData);

        // Deteksi tipe entitas aktual dari response ExploreController@showTitikLokasi
        final bool isHotel =
            _isTitikLokasi &&
            (destination['is_hotel'] == true ||
                destination.containsKey('nama_penginapan'));
        final bool isTransport =
            _isTitikLokasi &&
            !isHotel &&
            (destination['is_hotel'] == false ||
                destination.containsKey('nama_lokasi'));

        // 1. Ekstraksi Semua Kategori dari relasi `kategoris`
        final rawKategoris = destination['kategoris'] is List
            ? destination['kategoris'] as List<dynamic>
            : const <dynamic>[];
        final categoryNames = rawKategoris
            .map(
              (k) => k is Map
                  ? (k['nama_kategori'] ?? k['name'] ?? '').toString().trim()
                  : k.toString().trim(),
            )
            .where((s) => s.isNotEmpty)
            .toList();

        if (categoryNames.isEmpty) {
          if (_isRestoran) {
            categoryNames.add('Kuliner');
          } else if (isHotel) {
            categoryNames.add(
              (destination['type_penginapan'] ?? 'Penginapan').toString(),
            );
          } else if (isTransport) {
            categoryNames.add(
              (destination['type_lokasi'] ?? 'Transportasi').toString(),
            );
          } else {
            categoryNames.add('Destinasi Wisata');
          }
        }

        // 2. Ekstraksi Galeri Foto dari relasi `foto_destinasis`
        final fotoDestinasis = destination['foto_destinasis'] is List
            ? destination['foto_destinasis'] as List<dynamic>
            : const <dynamic>[];
        final galleryImages = fotoDestinasis
            .map((foto) {
              if (foto is Map) {
                return _resolvePhotoUrl(
                  foto['link_photo'] ?? foto['foto'] ?? foto['url'],
                  isHotel: isHotel,
                  isTransport: isTransport,
                );
              }
              return _resolvePhotoUrl(
                foto,
                isHotel: isHotel,
                isTransport: isTransport,
              );
            })
            .where((u) => u.isNotEmpty)
            .toList();

        final mainFotoLink =
            fotoDestinasis.isNotEmpty && fotoDestinasis[0] is Map
            ? (fotoDestinasis[0]['link_photo'] ?? fotoDestinasis[0]['foto'])
            : null;
        final rawMainFoto = destination['image_url'] ?? mainFotoLink;
        final imageUrl = _resolvePhotoUrl(
          rawMainFoto,
          isHotel: isHotel,
          isTransport: isTransport,
        );

        // 3. Ekstraksi Fasilitas dari relasi `fasilitas`
        final rawFasilitas = destination['fasilitas'] is List
            ? destination['fasilitas'] as List<dynamic>
            : const <dynamic>[];
        final extractedFacilities = rawFasilitas
            .map(
              (f) => f is Map
                  ? (f['nama_fasilitas'] ?? f['name'] ?? '').toString().trim()
                  : f.toString().trim(),
            )
            .where((s) => s.isNotEmpty)
            .toList();

        // 4. Ekstraksi Jam Operasional lengkap dari relasi `jam_operasis` (Wisata & Restoran)
        final jamOperasis = destination['jam_operasis'] is List
            ? destination['jam_operasis'] as List<dynamic>
            : const <dynamic>[];
        final schedules = [];
        final openDays = <int>{};
        bool coversAllWeek = false;

        for (int i = 0; i < jamOperasis.length; i++) {
          final item = jamOperasis[i];
          if (item is! Map) continue;

          // Cek format rentang hari (misal: hari_mulai = 1, hari_selesai = 5 -> Senin - Jumat)
          final rawMulai =
              item['hari_mulai'] ??
              item['hari_awal'] ??
              item['start_day'] ??
              item['dari_hari'];
          final rawSelesai =
              item['hari_selesai'] ??
              item['hari_akhir'] ??
              item['end_day'] ??
              item['sampai_hari'];

          final hariMulai = _mapDayName(rawMulai);
          final hariSelesai = _mapDayName(rawSelesai);

          String hari;
          if (hariMulai.isNotEmpty && hariSelesai.isNotEmpty) {
            hari = hariMulai.toLowerCase() == hariSelesai.toLowerCase()
                ? hariMulai
                : '$hariMulai - $hariSelesai';

            final startIdx = _parseSingleDayIndex(rawMulai);
            final endIdx = _parseSingleDayIndex(rawSelesai);
            if (startIdx != null && endIdx != null) {
              openDays.addAll(_expandDayRange(startIdx, endIdx));
            }
          } else {
            // Cek kolom hari tunggal (baik angka 1..7 maupun teks)
            final rawSingle =
                item['hari_buka'] ??
                item['hari'] ??
                item['nama_hari'] ??
                item['day'] ??
                item['day_of_week'] ??
                item['keterangan'];

            final mappedSingle = _mapDayName(rawSingle);

            if (mappedSingle.isNotEmpty) {
              hari = mappedSingle;
            } else {
              // Fallback dinamis jika nama kolom berbeda (mendukung int maupun String)
              final dynamicEntry = item.entries.firstWhere(
                (e) {
                  final key = e.key.toString().toLowerCase();
                  if (key.contains('jam') ||
                      key.contains('id') ||
                      key.contains('type') ||
                      key.contains('_at')) {
                    return false;
                  }
                  return _mapDayName(e.value).isNotEmpty;
                },
                orElse: () => MapEntry(
                  'fallback',
                  jamOperasis.length > 1 ? 'Jadwal ${i + 1}' : 'Setiap Hari',
                ),
              );
              hari = _mapDayName(dynamicEntry.value);
            }

            // Catat hari yang buka ke dalam set `openDays`
            final lowerHari = hari.toLowerCase();
            if (lowerHari.contains('setiap')) {
              coversAllWeek = true;
            } else {
              final parts = lowerHari.split(
                RegExp(r'\s*(?:-|–|—|s/d|sd|sampai)\s*'),
              );
              if (parts.length == 2) {
                final sIdx = _parseSingleDayIndex(parts[0]);
                final eIdx = _parseSingleDayIndex(parts[1]);
                if (sIdx != null && eIdx != null) {
                  openDays.addAll(_expandDayRange(sIdx, eIdx));
                }
              } else {
                final sIdx = _parseSingleDayIndex(hari);
                if (sIdx != null) {
                  openDays.add(sIdx);
                }
              }
            }
          }

          final buka = _formatTime(item['jam_buka']);
          final tutup = _formatTime(item['jam_tutup']);
          if (buka.isNotEmpty && tutup.isNotEmpty) {
            schedules.add({
              'hari': hari.isEmpty ? 'Setiap Hari' : hari,
              'jam': '$buka - $tutup WIB',
              'is_closed': 'false',
            });
          } else if (hari.isNotEmpty) {
            // Jika baris jadwal memang menandai tutup (jam_buka/jam_tutup null)
            schedules.add({'hari': hari, 'jam': 'Tutup', 'is_closed': 'true'});
          }
        }

        // Jika ada data jadwal namun tidak mencakup 7 hari penuh, tambahkan sisa hari sebagai "Tutup"
        if (schedules.isNotEmpty && !coversAllWeek && openDays.isNotEmpty) {
          schedules.addAll(_buildClosedSchedules(openDays));
        }

        // Urutkan jadwal secara kronologis: Senin (1) -> Minggu (7)
        schedules.sort(
          (a, b) =>
              _dayOrderRank(a['hari'] ?? '')
                  .compareTo(_dayOrderRank(b['hari'] ?? '')),
        );

        // 5. Ekstraksi daftar Link Website / Platform dari relasi `link_websites`
        final rawLinks = destination['link_websites'] is List
            ? destination['link_websites'] as List<dynamic>
            : (destination['link_website'] is List
                  ? destination['link_website'] as List<dynamic>
                  : const <dynamic>[]);

        final websiteLinks = [];
        for (final item in rawLinks) {
          if (item is Map) {
            final linkUrl = (item['link_url'] ?? '').toString().trim();
            if (linkUrl.isNotEmpty) {
              final platform =
                  (item['url_from'] ?? 'Website').toString().trim();
              websiteLinks.add({
                'url_from': platform.isEmpty ? 'Website' : platform,
                'link_url': linkUrl,
              });
            }
          }
        }

        // 6. Judul, Alamat, Harga, dan Tipe Sesuai Model & Controller
        final String title;
        final String location;
        final String priceLabel;
        final String priceValue;
        final String thirdCardLabel;
        final String thirdCardValue;
        final IconData thirdCardIcon;
        final String subtitle;
        final String aboutTitle;
        final IconData mapPinIcon;

        if (_isRestoran) {
          title = (destination['nama_restoran'] ?? 'Restoran')
              .toString()
              .trim();
          location =
              (destination['alamat_detail_restoran'] ??
                      destination['alamat'] ??
                      'Kota Batam')
                  .toString()
                  .trim();
          final rawPrice = destination['harga_makan_per_orang'];
          priceLabel = 'Estimasi / Orang';
          priceValue = rawPrice != null
              ? 'Rp ${_formatNumber(rawPrice)} / orang'
              : 'Harga Variatif';
          final typeFood = (destination['type_food'] ?? '').toString().trim();
          subtitle = typeFood.isNotEmpty
              ? 'Kuliner $typeFood • Batam'
              : 'Kuliner Kota Batam';
          thirdCardIcon = Icons.restaurant_menu_rounded;
          thirdCardLabel = 'Jenis Hidangan';
          thirdCardValue = typeFood.isNotEmpty ? typeFood : categoryNames.first;
          aboutTitle = 'Tentang Restoran';
          mapPinIcon = Icons.restaurant;
        } else if (isHotel) {
          title = (destination['nama_penginapan'] ?? 'Penginapan')
              .toString()
              .trim();
          location =
              (destination['alamat_detail_penginapan'] ??
                      destination['alamat'] ??
                      'Kota Batam')
                  .toString()
                  .trim();
          final rawPrice = destination['harga_penginapan'];
          priceLabel = 'Tarif Menginap';
          priceValue = rawPrice != null
              ? 'Rp ${_formatNumber(rawPrice)} / malam'
              : 'Hubungi Properti';
          final typePenginapan = (destination['type_penginapan'] ?? '')
              .toString()
              .trim();
          subtitle = typePenginapan.isNotEmpty
              ? '$typePenginapan • Kota Batam'
              : 'Akomodasi Kota Batam';
          thirdCardIcon = Icons.hotel_class_outlined;
          thirdCardLabel = 'Tipe Properti';
          thirdCardValue = typePenginapan.isNotEmpty
              ? typePenginapan
              : categoryNames.first;
          aboutTitle = 'Tentang Penginapan';
          mapPinIcon = Icons.hotel;
        } else if (isTransport) {
          title = (destination['nama_lokasi'] ?? 'Lokasi Transportasi')
              .toString()
              .trim();
          location =
              (destination['alamat_detail_lokasi'] ??
                      destination['alamat'] ??
                      'Kota Batam')
                  .toString()
                  .trim();
          final typeLokasi = (destination['type_lokasi'] ?? 'Transportasi')
              .toString()
              .trim();
          priceLabel = 'Jenis Titik';
          priceValue = typeLokasi;
          subtitle = '$typeLokasi • Kota Batam';
          thirdCardIcon = Icons.directions_boat_outlined;
          thirdCardLabel = 'Akses Transportasi';
          thirdCardValue = typeLokasi;
          aboutTitle = 'Tentang Lokasi Transportasi';
          mapPinIcon = Icons.directions_transit;
        } else {
          title = (destination['nama_wisata'] ?? 'Destinasi Wisata')
              .toString()
              .trim();
          location =
              (destination['alamat_detail_wisata'] ??
                      destination['alamat'] ??
                      'Kota Batam')
                  .toString()
                  .trim();
          final rawPrice = destination['harga_tiket_masuk'];
          priceLabel = 'Tiket Masuk';
          if (rawPrice == null ||
              rawPrice.toString() == '0' ||
              rawPrice.toString() == '0.00') {
            priceValue = 'Gratis';
          } else {
            priceValue = 'Rp ${_formatNumber(rawPrice)}';
          }
          subtitle = 'Destinasi Wisata Kota Batam';
          thirdCardIcon = Icons.category_outlined;
          thirdCardLabel = 'Kategori Utama';
          thirdCardValue = categoryNames.first;
          aboutTitle = 'Tentang Destinasi';
          mapPinIcon = Icons.place;
        }

        final kecamatanName =
            (destination['kecamatan']?['nama_kecamatan'] ?? 'Kota Batam')
                .toString()
                .trim();

        final description =
            (destination['deskripsi'] ??
                    destination['deskripsi_wisata'] ??
                    'Deskripsi belum tersedia.')
                .toString()
                .trim();

        final coords = _extractCoordinates(destination);

        setState(() {
          _detailData = {
            ...destination,
            'id':
                destination[_isRestoran
                    ? 'id_restoran'
                    : (isHotel
                          ? 'id_penginapan'
                          : (isTransport ? 'id_lokasi' : 'id_wisata'))] ??
                widget.wisataId,
            'is_hotel': isHotel,
            'is_transport': isTransport,
            'title': title,
            'subtitle': subtitle,
            'about_title': aboutTitle,
            'map_pin_icon': mapPinIcon,
            'categories': categoryNames,
            'location': location,
            'kecamatan': kecamatanName,
            'coords': coords,
            'price_label': priceLabel,
            'price_value': priceValue,
            'third_card_icon': thirdCardIcon,
            'third_card_label': thirdCardLabel,
            'third_card_value': thirdCardValue,
            'image': imageUrl,
            'gallery': galleryImages,
            'description': description,
            'schedules': schedules,
            'facilities': extractedFacilities,
            'website_links': websiteLinks,
            'link_on_maps': (destination['link_on_maps'] ?? '').toString(),
          };
          _isLoading = false;
        });
      } else if (response.statusCode == 404) {
        setState(() {
          _errorMessage = 'Data destinasi tidak ditemukan.';
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Gagal memuat data (Kode: ${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Terjadi kesalahan jaringan atau format data. Periksa koneksi Anda.';
        _isLoading = false;
      });
    }
  }

  /// Membuka link website / platform eksternal destinasi (Android & Web)
  Future<void> _openExternalWebsite(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tautan website destinasi belum tersedia.'),
        ),
      );
      return;
    }

    final normalizedUrl =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';

    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null || !uri.hasAuthority) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Format tautan website tidak valid.'),
        ),
      );
      return;
    }

    try {
      bool launched = false;

      if (kIsWeb) {
        // Khusus Web (Chrome, Edge, dll.) -> buka di tab baru
        launched = await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
          webOnlyWindowName: '_blank',
        );
      } else {
        // Khusus Android / iOS -> buka di aplikasi browser eksternal
        launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        // Fallback jika perangkat tidak mengizinkan externalApplication langsung
        if (!launched) {
          launched = await launchUrl(
            uri,
            mode: LaunchMode.platformDefault,
          );
        }
      }

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka tautan website tersebut.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka browser: $e'),
        ),
      );
    }
  }

  /// Pin lokasi destinasi di MapScreen dan hitung rute dari posisi user
  /// (menggunakan state lokal MapScreen agar tidak mengotori tab Map utama)
  Future<void> _openInAppMapAndRoute(Map<String, dynamic> data) async {
    final LatLng? coords = data['coords'] as LatLng?;
    if (coords == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Koordinat lokasi destinasi belum tersedia.'),
        ),
      );
      return;
    }

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MapScreen(
          targetDestination: {
            'id': data['id'],
            'name': data['title'].toString(),
            'latitude': coords.latitude,
            'longitude': coords.longitude,
          },
          useCurrentLocationAsStart: true,
        ),
      ),
    );
  }

  void _openGalleryPreview(List<String> images, int initialIndex) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) {
        final controller = PageController(initialPage: initialIndex);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.65,
                child: PageView.builder(
                  controller: controller,
                  itemCount: images.length,
                  itemBuilder: (_, idx) => InteractiveViewer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        images[idx],
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.broken_image,
                            color: Colors.white54,
                            size: 48,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: AppColors.background, body: _buildBody());
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: AppColors.errorRed,
              ),
              const SizedBox(height: 16),
              ManropeFont(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: _fetchDetailDestination,
                child: const ManropeFont(
                  'Coba Lagi',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_detailData == null) {
      return const Center(
        child: ManropeFont(
          'Data destinasi kosong.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    final data = _detailData!;
    final bool hasScheduleFeature =
        !(data['is_hotel'] == true || data['is_transport'] == true);
    final categories = (data['categories'] as List<String>?) ?? const [];
    final gallery = (data['gallery'] as List<String>?) ?? const [];
    final facilities = (data['facilities'] as List<String>?) ?? const [];
    final schedules = (data['schedules'] as List?) ?? const [];
    final websiteLinks =
        (data['website_links'] as List?) ?? const [];
    final LatLng? coords = data['coords'] as LatLng?;

    return Stack(
      children: [
        SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Banner Gambar Utama
              Stack(
                children: [
                  GestureDetector(
                    onTap: gallery.isNotEmpty
                        ? () => _openGalleryPreview(gallery, 0)
                        : null,
                    child: Image.network(
                      data['image'].toString(),
                      height: 300,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        height: 300,
                        color: AppColors.border,
                        child: const Icon(
                          Icons.image_not_supported,
                          size: 50,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.black45,
                            child: IconButton(
                              icon: const Icon(
                                Icons.arrow_back,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ),
                          CircleAvatar(
                            backgroundColor: Colors.black45,
                            child: IconButton(
                              tooltip: 'Salin info destinasi',
                              icon: const Icon(
                                Icons.share,
                                color: Colors.white,
                                size: 18,
                              ),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        '${data['title']} - ${data['location']}',
                                  ),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Info lokasi berhasil disalin!',
                                    ),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 2. Konten Utama
              Transform.translate(
                offset: const Offset(0, -30),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Card: Semua Kategori + Nama + Kecamatan
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(20),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: categories
                                  .map(
                                    (cat) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withAlpha(28),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: ManropeFont(
                                        cat,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 10),
                            ManropeFont(
                              data['title'].toString(),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ManropeFont(
                              data['subtitle'].toString(),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: AppColors.primary,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: ManropeFont(
                                    'Kec. ${data['kecamatan']}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Info Ringkas (Tanpa Parkir — Sesuai Model)
                      Row(
                        children: [
                          Expanded(
                            child: _buildInfoCard(
                              Icons.payments_outlined,
                              data['price_label'].toString(),
                              data['price_value'].toString(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildInfoCard(
                              data['third_card_icon'] as IconData,
                              data['third_card_label'].toString(),
                              data['third_card_value'].toString(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Galeri Foto Destinasi (`foto_destinasis`)
                      if (gallery.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: _cardDecoration(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const ManropeFont(
                                    'Galeri Destinasi',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  ManropeFont(
                                    '${gallery.length} Foto',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 96,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: gallery.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, index) {
                                    return GestureDetector(
                                      onTap: () =>
                                          _openGalleryPreview(gallery, index),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(
                                          gallery[index],
                                          width: 132,
                                          height: 96,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            width: 132,
                                            height: 96,
                                            color: AppColors.border,
                                            child: const Icon(
                                              Icons.broken_image,
                                              size: 24,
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
                        const SizedBox(height: 16),
                      ],

                      // Jam Operasional (`jam_operasis` - untuk Wisata & Restoran)
                      if (hasScheduleFeature) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: _cardDecoration(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.access_time_rounded,
                                    color: AppColors.primary,
                                    size: 19,
                                  ),
                                  SizedBox(width: 8),
                                  ManropeFont(
                                    'Jam Operasional',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (schedules.isEmpty)
                                const ManropeFont(
                                  'Informasi jam operasional belum tersedia.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                )
                              else
                                Column(
                                  children: schedules.map((s) {
                                    final isClosed = s['is_closed'] == 'true';
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: ManropeFont(
                                              s['hari'] ?? 'Setiap Hari',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: isClosed
                                                    ? AppColors.textSecondary
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isClosed
                                                  ? AppColors.errorRed
                                                        .withAlpha(20)
                                                  : AppColors.background,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isClosed
                                                    ? AppColors.errorRed
                                                          .withAlpha(80)
                                                    : AppColors.border,
                                              ),
                                            ),
                                            child: ManropeFont(
                                              s['jam'] ?? '-',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: isClosed
                                                    ? AppColors.errorRed
                                                    : AppColors.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Deskripsi Lengkap
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: _cardDecoration(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ManropeFont(
                              data['about_title'].toString(),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ManropeFont(
                              data['description'].toString(),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                                height: 1.55,
                              ),
                            ),
                            if (categories.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              const ManropeFont(
                                'KATEGORI DESTINASI',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: categories
                                    .map(
                                      (cat) => Chip(
                                        backgroundColor: AppColors.background,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          side: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        label: ManropeFont(
                                          cat,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Fasilitas (`fasilitas` - tampil jika tersedia dari API)
                      if (facilities.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: _cardDecoration(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const ManropeFont(
                                    'Fasilitas Tersedia',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  ManropeFont(
                                    '${facilities.length} Fasilitas',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 8,
                                      childAspectRatio: 3.4,
                                    ),
                                itemCount: facilities.length,
                                itemBuilder: (context, index) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ManropeFont(
                                            facilities[index],
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Informasi & Website Resmi (`link_websites` - sebelum Lokasi & Navigasi)
                      if (websiteLinks.isNotEmpty) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: _cardDecoration(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.language_rounded,
                                        color: AppColors.primary,
                                        size: 19,
                                      ),
                                      SizedBox(width: 8),
                                      ManropeFont(
                                        'Informasi & Website Resmi',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  ManropeFont(
                                    '${websiteLinks.length} Tautan',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const ManropeFont(
                                'Kunjungi website atau platform resmi untuk informasi tambahan destinasi ini.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Column(
                                children: websiteLinks.map((link) {
                                  final platform =
                                      link['url_from'] ?? 'Website';
                                  final url = link['link_url'] ?? '';
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => _openExternalWebsite(url),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: AppColors.secondary
                                                    .withAlpha(24),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Icon(
                                                _platformIcon(platform),
                                                size: 18,
                                                color: AppColors.secondary,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  ManropeFont(
                                                    platform,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 2),
                                                  ManropeFont(
                                                    url,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppColors
                                                          .textSecondary,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(
                                              Icons.open_in_new_rounded,
                                              size: 18,
                                              color: AppColors.secondary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Lokasi & Navigasi (Mini Map OSM + Tombol Buka Peta & Rute)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _cardDecoration(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const ManropeFont(
                                  'Lokasi & Navigasi',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _openInAppMapAndRoute(data),
                                  child: const ManropeFont(
                                    'Lihat Rute →',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                height: 170,
                                width: double.infinity,
                                child: coords != null
                                    ? Stack(
                                        children: [
                                          FlutterMap(
                                            key: ValueKey(
                                              'detail_map_${data['id']}',
                                            ),
                                            options: MapOptions(
                                              initialCenter: coords,
                                              initialZoom: 15.0,
                                              interactionOptions:
                                                  const InteractionOptions(
                                                    flags:
                                                        InteractiveFlag
                                                            .pinchZoom |
                                                        InteractiveFlag.drag,
                                                  ),
                                              onTap: (_, _) =>
                                                  _openInAppMapAndRoute(data),
                                            ),
                                            children: [
                                              TileLayer(
                                                urlTemplate:
                                                    AppConstants.osmTileUrl,
                                                userAgentPackageName:
                                                    'com.example.osm_flutter_map',
                                              ),
                                              MarkerLayer(
                                                markers: [
                                                  Marker(
                                                    point: coords,
                                                    width: 44,
                                                    height: 44,
                                                    child: Container(
                                                      decoration: BoxDecoration(
                                                        color:
                                                            AppColors.primary,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: Colors.white,
                                                          width: 2.5,
                                                        ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withAlpha(60),
                                                            blurRadius: 6,
                                                          ),
                                                        ],
                                                      ),
                                                      child: Icon(
                                                        data['map_pin_icon']
                                                            as IconData,
                                                        color: Colors.white,
                                                        size: 22,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      )
                                    : Container(
                                        color: AppColors.border,
                                        child: const Center(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.location_off_outlined,
                                                size: 32,
                                                color: AppColors.textSecondary,
                                              ),
                                              SizedBox(height: 6),
                                              ManropeFont(
                                                'Koordinat peta belum tersedia',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ManropeFont(
                              data['location'].toString(),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () =>
                                        _openInAppMapAndRoute(data),
                                    icon: const Icon(
                                      Icons.navigation,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    label: const ManropeFont(
                                      'Buka Peta',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: data['location'].toString(),
                                        ),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Alamat berhasil disalin ke clipboard!',
                                              ),
                                              duration: Duration(seconds: 2),
                                            ),
                                          );
                                    },
                                    icon: const Icon(
                                      Icons.copy,
                                      size: 16,
                                      color: AppColors.textPrimary,
                                    ),
                                    label: const ManropeFont(
                                      'Salin Alamat',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
                                      ),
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
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(13),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ManropeFont(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                ManropeFont(
                  value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
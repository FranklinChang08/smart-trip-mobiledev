import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frontend/components/trip_plan/trip_plan_models.dart';
import 'package:frontend/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:frontend/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layanan manajemen data rencana perjalanan
class TripPlanService {
  static String get baseUrl => _baseUrl;
  static String get storageBaseUrl =>
      _baseUrl.replaceFirst(RegExp(r'/api$'), '');

  static String get _baseUrl {
    if (kIsWeb) return 'http://127.0.0.1:8000/api';
    return defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:8000/api'
        : 'http://127.0.0.1:8000/api';
  }

  /// Menghasilkan daftar kandidat URL foto sesuai penyimpanan 
  static List<String> resolveAdminPhotoCandidates(
    String rawPath, {
    required bool isRestaurant,
  }) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) return const [];

    final candidates = <String>[];
    void addUnique(String url) {
      if (url.isNotEmpty && !candidates.contains(url)) {
        candidates.add(url);
      }
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final isLocalOrigin = trimmed.contains('localhost') ||
          trimmed.contains('127.0.0.1') ||
          trimmed.contains('10.0.2.2');
      if (!isLocalOrigin) {
        addUnique(trimmed);
        return candidates;
      }
      final uri = Uri.tryParse(trimmed);
      final pathPart = uri?.path.replaceFirst(RegExp(r'^/+'), '') ?? '';
      if (pathPart.isNotEmpty) {
        addUnique('$storageBaseUrl/$pathPart');
        addUnique('${ApiService.storageBaseUrl}/$pathPart');
      }
      addUnique(trimmed);
      return candidates;
    }

    var clean = trimmed.replaceFirst(RegExp(r'^/+'), '');
    if (clean.startsWith('storage/')) {
      clean = clean.substring('storage/'.length);
    }

    final folder = isRestaurant ? 'restoran' : 'wisata';

    //  URL storage persis seperti Web Admin 
    addUnique('$storageBaseUrl/storage/$clean');
    addUnique('${ApiService.storageBaseUrl}/storage/$clean');

    // Cadangan route API FotoController
    addUnique('$_baseUrl/$folder/foto/$clean');
    addUnique(
      isRestaurant
          ? ApiService.fotoRestoranUrl(clean)
          : ApiService.fotoWisataUrl(clean),
    );

    return candidates;
  }

  /// Pemetaan icon kategori wisata & restoran
  static IconData getIconForCategory(String name, {String type = 'wisata'}) {
    switch (name.toLowerCase().trim()) {
      case 'wisata alam':
        return Icons.forest_outlined;
      case 'wisata pantai':
        return Icons.beach_access_outlined;
      case 'wisata sejarah':
        return Icons.history_edu_outlined;
      case 'wisata budaya':
        return Icons.theater_comedy_outlined;
      case 'wisata religi':
        return Icons.mosque_outlined;
      case 'wisata edukasi':
        return Icons.school_outlined;
      case 'wisata rekreasi':
        return Icons.attractions_outlined;
      case 'wisata belanja':
        return Icons.shopping_bag_outlined;
      case 'masakan indonesia':
        return Icons.rice_bowl_outlined;
      case 'masakan melayu':
        return Icons.soup_kitchen_outlined;
      case 'seafood':
        return Icons.set_meal_outlined;
      case 'masakan chinese':
        return Icons.ramen_dining_outlined;
      case 'masakan western':
        return Icons.dinner_dining_outlined;
      case 'fast food':
        return Icons.fastfood_outlined;
      case 'kafe dan kedai kopi':
        return Icons.local_cafe_outlined;
      case 'dessert dan roti':
        return Icons.bakery_dining_outlined;
      default:
        return type == 'restoran'
            ? Icons.restaurant_outlined
            : Icons.explore_outlined;
    }
  }

  /// Deskripsi kategori wisata & restoran
  static String getDescForCategory(String name, {String type = 'wisata'}) {
    switch (name.toLowerCase().trim()) {
      case 'wisata alam':
        return 'Hutan mangrove, bukit pandang & konservasi alam';
      case 'wisata pantai':
        return 'Pasir putih, pulau kecil & sunset pesisir laut';
      case 'wisata sejarah':
        return 'Camp Vietnam, tugu sejarah & museum Kota Batam';
      case 'wisata budaya':
        return 'Perkampungan Melayu & seni pertunjukan lokal';
      case 'wisata religi':
        return 'Masjid Sultan Mahmud Riayat Syah & Vihara';
      case 'wisata edukasi':
        return 'Wisata belajar flora-fauna & kebun edukasi';
      case 'wisata rekreasi':
        return 'Taman bermain keluarga & wahana santai';
      case 'wisata belanja':
        return 'Kawasan belanja Nagoya & barang duty free';
      case 'masakan indonesia':
        return 'Kuliner nusantara & hidangan khas Indonesia';
      case 'masakan melayu':
        return 'Kuliner khas Melayu & cita rasa lokal Batam';
      case 'seafood':
        return 'Restoran hidangan laut segar khas pesisir Batam';
      case 'masakan chinese':
        return 'Hidangan Chinese food & restoran keluarga';
      case 'masakan western':
        return 'Steak, pasta, burger & hidangan gaya barat';
      case 'fast food':
        return 'Sajian cepat saji yang praktis & ramah keluarga';
      case 'kafe dan kedai kopi':
        return 'Tempat ngopi santai, teh tarik & tempat nongkrong';
      case 'dessert dan roti':
        return 'Roti, kue oleh-oleh, kek lapis & hidangan penutup';
      default:
        return type == 'restoran'
            ? 'Kategori kuliner & restoran pilihan di Kota Batam'
            : 'Destinasi wisata unggulan di Pulau Batam';
    }
  }

  /// Daftar kategori wisata & restoran dari API
  static Future<List<TripThemeModel>> fetchCategories() async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/kategori'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is List) {
          final list = json['data'] as List;
          final parsed = <TripThemeModel>[];
          for (final item in list) {
            final jenis = (item['jenis_kategori'] ?? 'wisata')
                .toString()
                .toLowerCase()
                .trim();
            if (jenis != 'wisata' && jenis != 'restoran') continue;
            final name = item['nama_kategori']?.toString().trim() ?? '';
            if (name.isEmpty) continue;
            parsed.add(
              TripThemeModel(
                title: name,
                desc: getDescForCategory(name, type: jenis),
                icon: getIconForCategory(name, type: jenis),
                type: jenis,
              ),
            );
          }
          if (parsed.isNotEmpty) {
            return parsed;
          }
        }
      }
    } catch (_) {}
    return kTripThemes;
  }

  /// Deskripsi kecamatan
  static String getDescForKecamatan(String name) {
    switch (name.toLowerCase().trim()) {
      case 'batam kota':
        return 'Pusat pemerintahan, Museum Raja Ali Haji, Welcome to Batam & ferry';
      case 'lubuk baja':
        return 'Pusat belanja terlengkap Nagoya, Grand Batam Mall & sentra kuliner';
      case 'batu ampar':
        return 'Pelabuhan Ferry Harbour Bay, kawasan pesisir bisnis & hotel';
      case 'nongsa':
        return 'Kawasan resort bahari mewah, pantai pasir putih & lapangan golf';
      case 'galang':
        return 'Jembatan 5-6 Barelang, situs sejarah Camp Vietnam & pantai eksotis';
      case 'sagulung':
        return 'Ikon Jembatan 1 Barelang & Masjid Agung Sultan Mahmud Riayat Syah';
      case 'sekupang':
        return 'Taman Rusa, Hutan Mata Kucing, bukit senja & pelabuhan domestik';
      case 'bengkong':
        return 'Pusat seafood Golden Prawn, replika kapal Cheng Ho & wahana rekreasi';
      case 'batu aji':
        return 'Pusat perdagangan grosir, kuliner lokal & sentra perumahan';
      case 'sei beduk':
        return 'Waduk Duriangkang, kawasan industri Panbil & perbukitan hijau';
      case 'belakang padang':
        return 'Pulau Penawar Rindu, wisata becak dayung, kuliner kopi & pesisir';
      case 'bulang':
        return 'Kepulauan pesisir tradisi Melayu & ekowisata perairan mangrove';
      default:
        return 'Wilayah administrasi dan destinasi Kota Batam';
    }
  }

  /// Icon kecamatan
  static String getIconForKecamatan(String name) {
    switch (name.toLowerCase().trim()) {
      case 'batam kota':
        return '🏛️';
      case 'lubuk baja':
        return '🏬';
      case 'batu ampar':
        return '🚢';
      case 'nongsa':
        return '🏖️';
      case 'galang':
        return '🏝️';
      case 'sagulung':
        return '🌉';
      case 'sekupang':
        return '🌲';
      case 'bengkong':
        return '🦐';
      case 'batu aji':
        return '🛍️';
      case 'sei beduk':
        return '🏞️';
      case 'belakang padang':
        return '⛵';
      case 'bulang':
        return '🛶';
      default:
        return '📍';
    }
  }

  /// Mengambil daftar
  static Future<List<TripAreaModel>> fetchKecamatan() async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/kecamatan'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is List) {
          final list = json['data'] as List;
          if (list.isNotEmpty) {
            final seenNames = <String>{};
            final result = <TripAreaModel>[];

            for (final item in list) {
              final id = item['id_kecamatan'] as int?;
              final name = item['nama_kecamatan'].toString();

              if (seenNames.add(name)) {
                result.add(
                  TripAreaModel(
                    id: id,
                    name: name,
                    desc: getDescForKecamatan(name),
                    icon: getIconForKecamatan(name),
                  ),
                );
              }
            }
            return result;
          }
        }
      }
    } catch (_) {}
    return kBatamKecamatanList;
  }

  /// Mengambil daftar titik lokasi (transportasi & hotel)
  static Future<List<TripLocationModel>> fetchLocations() async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/titik-lokasi'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is List) {
          final list = json['data'] as List;
          if (list.isNotEmpty) {
            return list
                .map((item) => TripLocationModel.fromJson(
                    Map<String, dynamic>.from(item)))
                .toList();
          }
        }
      }
    } catch (e) {
      debugPrint('Gagal memuat titik lokasi dari API: $e');
    }
    return kBatamLocations;
  }

  /// Mengambil detail satu titik lokasi (hotel / transportasi) dari database
  static Future<Map<String, dynamic>?> fetchLocationDetail(String id) async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/titik-lokasi/$id'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is Map) {
          return Map<String, dynamic>.from(json['data']);
        }
      }
    } catch (e) {
      debugPrint('Gagal memuat detail titik lokasi: $e');
    }
    return null;
  }

  static Future<String> _getStorageKey() async {
    final user = await AuthService.getSavedUser();
    final userId = user?['id_pengguna'] ?? user?['id'];
    if (userId != null) {
      return 'saved_batam_trip_plans_$userId';
    }
    return 'saved_batam_trip_plans_guest';
  }

  /// Menyimpan rencana perjalanan
  static Future<SavedTripPlan?> saveTripPlan(SavedTripPlan plan, {bool isDraft = false}) async {
    SavedTripPlan? savedResult;
    final isDraftMode = isDraft || plan.isDraft;
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final numericBudget = double.tryParse(
        plan.budget.replaceAll(RegExp(r'[^0-9]'), ''),
      );

      final body = jsonEncode({
        'nama_rencana': plan.tripName,
        'hari_start': plan.startDate.toIso8601String().split('T').first,
        'hari_end': plan.endDate.toIso8601String().split('T').first,
        'tanggal_mulai': plan.startDate.toIso8601String().split('T').first,
        'tanggal_selesai': plan.endDate.toIso8601String().split('T').first,
        'titik_awal': plan.startLocation,
        'titik_awal_id': plan.titikAwalId,
        'titik_awal_type': plan.titikAwalType,
        'titik_akhir': plan.endLocation,
        'titik_akhir_id': plan.titikAkhirId,
        'titik_akhir_type': plan.titikAkhirType,
        'budget_trip': numericBudget,
        'total_anggaran': numericBudget,
        'type_food': plan.isHalal
            ? 'Halal'
            : (plan.isSeafood ? 'Seafood' : 'Semua'),
        'kategori_minat': plan.selectedThemes,
        if (plan.selectedAreas.isNotEmpty)
          'kecamatan_pilihan': plan.selectedAreas,
        'is_halal': plan.isHalal,
        'is_seafood': plan.isSeafood,
        'is_draft': isDraftMode,
        'mode': isDraftMode ? 'manual' : 'ai',
        'status': isDraftMode ? 'draf' : 'aktif',
      });

      final response = await http
          .post(
            Uri.parse('$_baseUrl/rencana-perjalanan'),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: 90));

      // Tampilkan informasi request dan response
      debugPrint('========== REQUEST FLUTTER ==========');
      debugPrint(body);

      debugPrint('========== RESPONSE LARAVEL ==========');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final json = jsonDecode(response.body);

        if (json is Map && json['success'] == true && json['data'] is Map) {
          savedResult = SavedTripPlan.fromJson(
            Map<String, dynamic>.from(json['data']),
          );

          debugPrint('BERHASIL MENERIMA DATA DARI LARAVEL');
        } else {
          debugPrint('Response berhasil, tetapi format data tidak sesuai.');
        }
      } else {
        debugPrint('GAGAL MENYIMPAN KE BACKEND');
      }
    } catch (e, stackTrace) {
      debugPrint('Sinkronisasi backend rencana perjalanan: $e');
      debugPrint('Stack trace: $stackTrace');
    }

    if (!isDraftMode && savedResult == null) {
      return null;
    }

    final planToSave = savedResult ?? plan;

    // Simpan ke cache lokal
    try {
      final storageKey = await _getStorageKey();
      final prefs = await SharedPreferences.getInstance();
      final plans = await getAllTripPlans();

      // Nonaktifkan rencana lainnya
      final updatedPlans = plans
          .where((p) => p.id != planToSave.id)
          .map((p) => p.copyWith(isActive: false))
          .toList();

      final activeNewPlan = planToSave.copyWith(isActive: true);

      // Tambahkan rencana baru
      updatedPlans.insert(0, activeNewPlan);

      final jsonList = updatedPlans.map((p) => p.toJson()).toList();
      await prefs.setString(storageKey, jsonEncode(jsonList));
      return activeNewPlan;
    } catch (e) {
      debugPrint('Error saving trip plan: $e');
      return planToSave;
    }
  }

  /// Seluruh daftar rencana perjalanan
  static Future<List<SavedTripPlan>> getAllTripPlans() async {
    final storageKey = await _getStorageKey();
    final prefs = await SharedPreferences.getInstance();

    // Bersihkan cache lama
    if (prefs.containsKey('saved_batam_trip_plans')) {
      await prefs.remove('saved_batam_trip_plans');
    }

    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{'Accept': 'application/json'};
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .get(Uri.parse('$_baseUrl/rencana-perjalanan'), headers: headers)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['success'] == true && json['data'] is List) {
          final list = (json['data'] as List)
              .map((e) => SavedTripPlan.fromJson(e as Map<String, dynamic>))
              .toList();

          // Perbarui cache lokal
          final jsonList = list.map((p) => p.toJson()).toList();
          await prefs.setString(storageKey, jsonEncode(jsonList));
          return list;
        }
      }
    } catch (e) {
      debugPrint('Notice fetch backend trip plans: $e');
    }

    try {
      final jsonStr = prefs.getString(storageKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List decoded = jsonDecode(jsonStr);
        return decoded
            .map((e) => SavedTripPlan.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Error loading trip plans locally: $e');
    }
    return [];
  }

  /// Mengambil rencana perjalanan yang sedang berstatus aktif
  static Future<SavedTripPlan> getActiveTripPlan() async {
    final plans = await getAllTripPlans();
    if (plans.isEmpty) {
      return SavedTripPlan.defaultPlan();
    }
    return plans.firstWhere((p) => p.isActive, orElse: () => plans.first);
  }

  /// Mengambil satu rencana perjalanan beserta detail itinerarinya
  static Future<SavedTripPlan?> getTripPlanById(String id) async {
    try {

      final token = await AuthService.getToken();
      final headers = <String, String>{'Accept': 'application/json'};

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .get(Uri.parse('$_baseUrl/rencana-perjalanan/$id'), headers: headers)
          .timeout(const Duration(seconds: 12));

      debugPrint('HTTP Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);

        if (json['success'] == true && json['data'] is Map) {
          final plan = SavedTripPlan.fromJson(
            json['data'] as Map<String, dynamic>,
          );

          debugPrint('Plan berhasil dikonversi!');
          debugPrint('Nama rencana: ${plan.tripName}');

          return plan;
        }
      }

      debugPrint('Plan gagal ditemukan atau response tidak valid.');
    } catch (e, stackTrace) {
      debugPrint('ERROR fetch trip plan detail: $e');
      debugPrint('STACK TRACE: $stackTrace');
    }

    debugPrint('Mengembalikan null karena data tidak ditemukan.');
    debugPrint('==========================================');

    return null;
  }

  // Menjadikan rencana perjalanan tertentu sebagai rencana aktif
  static Future<void> setActivePlan(String planId) async {
    try {
      final token = await AuthService.getToken();

      final headers = <String, String>{'Accept': 'application/json'};

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      await http
          .put(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId/aktif'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Notice setActivePlan on backend: $e');
    }

    try {
      final storageKey = await _getStorageKey();
      final prefs = await SharedPreferences.getInstance();
      final plans = await getAllTripPlans();

      final updated = plans.map((p) {
        return p.copyWith(isActive: p.id == planId);
      }).toList();

      final jsonList = updated.map((p) => p.toJson()).toList();

      await prefs.setString(storageKey, jsonEncode(jsonList));
    } catch (e) {
      debugPrint('Error setting active plan: $e');
    }
  }

  static Future<bool> deleteTripPlan(String planId) async {
    bool isSuccess = false;
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{'Accept': 'application/json'};
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .delete(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        isSuccess = true;
      }
    } catch (e) {
      debugPrint('Notice delete trip plan from backend: $e');
    }

    try {
      final storageKey = await _getStorageKey();
      final prefs = await SharedPreferences.getInstance();
      final plans = await getAllTripPlans();
      final updated = plans.where((p) => p.id != planId).toList();
      final jsonList = updated.map((p) => p.toJson()).toList();
      await prefs.setString(storageKey, jsonEncode(jsonList));
      return true;
    } catch (_) {}

    return isSuccess;
  }

  /// Generate rekomendasi itinerary AI untuk rencana yang sudah tersimpan
  static Future<SavedTripPlan?> generateAiRecommendation(String planId) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .post(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId/generate-ai'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 120));

      debugPrint('Generate AI Status: ${response.statusCode}');
      debugPrint('Generate AI Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final json = jsonDecode(response.body);
        if (json is Map && json['success'] == true && json['data'] is Map) {
          final updatedPlan = SavedTripPlan.fromJson(
            Map<String, dynamic>.from(json['data']),
          );

          // Update cache lokal
          try {
            final storageKey = await _getStorageKey();
            final prefs = await SharedPreferences.getInstance();
            final plans = await getAllTripPlans();
            final updatedList = plans
                .map((p) => p.id == planId ? updatedPlan : p)
                .toList();
            await prefs.setString(
              storageKey,
              jsonEncode(updatedList.map((p) => p.toJson()).toList()),
            );
          } catch (_) {}

          return updatedPlan;
        }
      }
    } catch (e) {
      debugPrint('Error generate AI recommendation: $e');
    }
    return null;
  }

  /// Update Titik Awal atau Titik Akhir pada satu hari perjalanan
  static Future<HariPerjalananModel?> updateDayLocation(
    String planId,
    String dayId, {
    String? lokasiAwal,
    String? lokasiAwalType,
    String? lokasiAwalId,
    String? lokasiAkhir,
    String? lokasiAkhirType,
    String? lokasiAkhirId,
  }) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final body = <String, dynamic>{};
      if (lokasiAwal != null) body['lokasi_awal'] = lokasiAwal;
      if (lokasiAwalType != null) body['lokasi_awal_type'] = lokasiAwalType;
      if (lokasiAwalId != null) body['lokasi_awal_id'] = lokasiAwalId;
      if (lokasiAkhir != null) body['lokasi_akhir'] = lokasiAkhir;
      if (lokasiAkhirType != null) body['lokasi_akhir_type'] = lokasiAkhirType;
      if (lokasiAkhirId != null) body['lokasi_akhir_id'] = lokasiAkhirId;

      final response = await http
          .put(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId/hari/$dayId/lokasi'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json is Map && json['success'] == true && json['data'] is Map) {
          return HariPerjalananModel.fromJson(
            Map<String, dynamic>.from(json['data']),
          );
        }
      }
    } catch (e) {
      debugPrint('Error update day location: $e');
    }
    return null;
  }

  /// Tambah destinasi item manual ke hari perjalanan (mengembalikan status & pesan)
  static Future<Map<String, dynamic>> addItemToDayResult(
    String planId,
    String dayId, {
    required String destinasiId,
    required String destinasiType,
    String? departureTime,
    String? arrivalTime,
  }) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final body = jsonEncode({
        'destinasi_id': destinasiId,
        'destinasi_type': destinasiType,
        'departure_time': departureTime ?? '09:00',
        'arrival_time': arrivalTime ?? '10:30',
      });

      final response = await http
          .post(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId/hari/$dayId/item'),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      String? message;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['message'] != null) {
          message = decoded['message'].toString();
        }
      } catch (_) {}

      final ok = response.statusCode == 200 || response.statusCode == 201;
      return {'success': ok, 'message': message};
    } catch (e) {
      debugPrint('Error adding item to day: $e');
      return {'success': false, 'message': null};
    }
  }

  /// Tambah destinasi item manual ke hari perjalanan
  static Future<bool> addItemToDay(
    String planId,
    String dayId, {
    required String destinasiId,
    required String destinasiType,
    String? departureTime,
    String? arrivalTime,
  }) async {
    final res = await addItemToDayResult(
      planId,
      dayId,
      destinasiId: destinasiId,
      destinasiType: destinasiType,
      departureTime: departureTime,
      arrivalTime: arrivalTime,
    );
    return res['success'] == true;
  }

  /// Hapus destinasi item dari jadwal hari perjalanan
  static Future<bool> deleteItem(String itemId) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{'Accept': 'application/json'};
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .delete(
            Uri.parse('$_baseUrl/rencana-perjalanan/item/$itemId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error deleting item: $e');
      return false;
    }
  }

  /// Simpan urutan item perjalanan baru ke backend (hasil drag & drop)
  static Future<bool> updateDayItemOrder(
    String planId,
    String dayId,
    List<String> itemIds,
  ) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .put(
            Uri.parse('$_baseUrl/rencana-perjalanan/$planId/urutan'),
            headers: headers,
            body: jsonEncode({
              'id_hari': dayId,
              'item_ids': itemIds,
            }),
          )
          .timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error updating item order: $e');
      return false;
    }
  }

  /// Ambil detail lengkap wisata atau restoran (termasuk kecamatan, kategori, foto, fasilitas)
  static Future<Map<String, dynamic>?> fetchDestinationDetail(
    String destinasiId, {
    required bool isRestaurant,
  }) async {
    if (destinasiId.isEmpty) return null;
    try {
      final endpoint = isRestaurant ? 'restoran' : 'wisata';
      final response = await http
          .get(
            Uri.parse('$_baseUrl/$endpoint/$destinasiId'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['data'] is Map) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
    } catch (e) {
      debugPrint('Error fetching destination detail: $e');
    }
    return null;
  }

  /// Mengambil seluruh data wisata dan restoran untuk dialog pilih destinasi
  static Future<List<Map<String, dynamic>>> fetchAllDestinationsForPicker() async {
    final results = <Map<String, dynamic>>[];
    try {
      final resWisata = await http
          .get(
            Uri.parse('$_baseUrl/wisata'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      if (resWisata.statusCode == 200) {
        final j = jsonDecode(resWisata.body);
        if (j['data'] is List) {
          for (final item in j['data']) {
            results.add({
              'id': item['id_wisata']?.toString() ?? '',
              'name': item['nama_wisata']?.toString() ?? '',
              'type': 'wisata',
              'category': item['kategori']?.toString() ?? 'Wisata',
              'area': item['kecamatan']?['nama_kecamatan']?.toString() ?? '',
              'kecamatan': item['kecamatan'],
              'alamat': item['alamat_detail_wisata']?.toString() ?? '',
              'kategoris': item['kategoris'],
              'price': item['harga_tiket_masuk'] ?? 0,
              'latitude': item['latitude'],
              'longitude': item['longitude'],
              'jam_operasis': item['jam_operasis'],
              'foto_destinasis': item['foto_destinasis'],
              'desc':
                  item['deskripsi_singkat_wisata'] ?? item['deskripsi'] ?? '',
              'photo':
                  item['foto_destinasis'] is List &&
                          (item['foto_destinasis'] as List).isNotEmpty
                      ? (item['foto_destinasis'][0]['link_photo'] ??
                          item['foto_destinasis'][0]['url_foto_destinasi'])
                      : null,
            });
          }
        }
      }

      final resResto = await http
          .get(
            Uri.parse('$_baseUrl/restoran'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      if (resResto.statusCode == 200) {
        final j = jsonDecode(resResto.body);
        if (j['data'] is List) {
          for (final item in j['data']) {
            results.add({
              'id': item['id_restoran']?.toString() ?? '',
              'name': item['nama_restoran']?.toString() ?? '',
              'type': 'restoran',
              'category': 'Kuliner • ${item['type_food'] ?? 'Restoran'}',
              'area': item['kecamatan']?['nama_kecamatan']?.toString() ?? '',
              'kecamatan': item['kecamatan'],
              'alamat': item['alamat_detail_restoran']?.toString() ?? '',
              'kategoris': item['kategoris'],
              'fasilitas': item['fasilitas'],
              'type_food': item['type_food']?.toString() ?? '',
              'price': item['harga_makan_per_orang'] ?? 0,
              'latitude': item['latitude'],
              'longitude': item['longitude'],
              'jam_operasis': item['jam_operasis'],
              'foto_destinasis': item['foto_destinasis'] ?? item['foto_restorans'],
              'desc': item['deskripsi'] ?? '',
              'photo':
                  item['foto_destinasis'] is List &&
                          (item['foto_destinasis'] as List).isNotEmpty
                      ? (item['foto_destinasis'][0]['link_photo'] ??
                          item['foto_destinasis'][0]['url_foto_restoran'])
                      : (item['foto_restorans'] is List &&
                              (item['foto_restorans'] as List).isNotEmpty
                          ? (item['foto_restorans'][0]['link_photo'] ??
                              item['foto_restorans'][0]['url_foto_restoran'])
                          : null),
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching destinations for picker: $e');
    }
    return results;
  }
}

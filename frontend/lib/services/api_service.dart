import 'dart:io';

import 'package:flutter/foundation.dart';

class ApiService {
  // ==========================================
  // BASE URL (UBAH DI SATU TEMPAT INI SAJA)
  // ==========================================
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api';
    } else if (Platform.isAndroid) {
      // Gunakan 10.0.2.2 untuk Android Emulator, atau ganti ke IP LAN laptop jika pakai HP fisik
      return 'http://10.91.114.211:8000/api';
    } else {
      return 'http://127.0.0.1:8000/api';
    }
  }

  static String get storageBaseUrl =>
      baseUrl.replaceFirst(RegExp(r'/api$'), '');

  // ==========================================
  // API ENDPOINTS (SESUAI ExploreController)
  // ==========================================
  static const String wisataEndpoint = '/wisata';
  static const String kategoriEndpoint = '/kategori-list';
  static const String restoranEndpoint = '/restoran';
  static const String penginapanEndpoint = '/penginapan';
  static const String titikLokasiEndpoint = '/titik-lokasi';

  // ==========================================
  // URL BUILDER
  // ==========================================
  static String endpoint(String path) {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    return '$baseUrl/$normalizedPath';
  }

  static String get wisataUrl => endpoint(wisataEndpoint);
  static String get kategoriUrl => endpoint(kategoriEndpoint);
  static String get restoranUrl => endpoint(restoranEndpoint);
  static String get penginapanUrl => endpoint(penginapanEndpoint);
  static String get titikLokasiUrl => endpoint(titikLokasiEndpoint);

  static String detailWisataUrl(dynamic id) => endpoint('$wisataEndpoint/$id');
  static String detailRestoranUrl(dynamic id) =>
      endpoint('$restoranEndpoint/$id');
  static String detailPenginapanUrl(dynamic id) =>
      endpoint('$penginapanEndpoint/$id');
  static String detailTitikLokasiUrl(dynamic id) =>
      endpoint('$titikLokasiEndpoint/$id');

  static String _resolveMedia(String folder, dynamic path) {
    if (path == null || path.toString().trim().isEmpty) {
      return '$storageBaseUrl/storage/placeholder.jpg';
    }
    final str = path.toString().trim();
    if (str.startsWith('http://') || str.startsWith('https://')) return str;
    final cleanPath = str.replaceFirst(RegExp(r'^/+'), '');
    return '$baseUrl/$folder/foto/$cleanPath';
  }

  static String fotoWisataUrl(dynamic path) => _resolveMedia('wisata', path);
  static String fotoRestoranUrl(dynamic path) =>
      _resolveMedia('restoran', path);
  static String fotoPenginapanUrl(dynamic path) =>
      _resolveMedia('penginapan', path);
  static String fotoTransportasiUrl(dynamic path) =>
      _resolveMedia('transportasi', path);

  // ==========================================
  // DEFAULT HEADERS
  // ==========================================
  static Map<String, String> get headers => {'Accept': 'application/json'};

  static Map<String, String> authHeaders(String token) => {
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };
}

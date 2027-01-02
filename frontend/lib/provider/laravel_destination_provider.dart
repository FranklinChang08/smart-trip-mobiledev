import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/models/place_models.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:frontend/services/api_service.dart';

typedef _JsonMap = Map<String, dynamic>;

/// Dio khusus API backend Laravel SmartTrip menggunakan ApiService.baseUrl
final laravelApiDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: ApiService.baseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      headers: ApiService.headers,
    ),
  );
});

/// Helper untuk mengambil data dari satu endpoint lalu menempelkan tipe pastinya
Future<List<PlaceModel>> _fetchByType({
  required Dio dio,
  required String endpoint,
  required String type,
  required String query,
  required CancelToken cancelToken,
}) async {
  try {
    final response = await dio.get<dynamic>(
      endpoint,
      queryParameters: {
        if (query.isNotEmpty) 'q': query,
        if (query.isNotEmpty) 'search': query,
        // Naikkan limit agar semua data dari database ikut terambil sebelum difilter
        'limit': 100,
      },
      cancelToken: cancelToken,
    );

    final body = response.data;
    final List<dynamic> rawList;
    if (body is _JsonMap) {
      final dataField = body['data'];
      if (dataField is List<dynamic>) {
        rawList = dataField;
      } else if (dataField is _JsonMap && dataField['data'] is List<dynamic>) {
        // Handle response pagination Laravel: { data: { data: [...] } }
        rawList = dataField['data'] as List<dynamic>;
      } else {
        rawList = const <dynamic>[];
      }
    } else if (body is List<dynamic>) {
      rawList = body;
    } else {
      rawList = const <dynamic>[];
    }

    final items = <PlaceModel>[];
    for (final element in rawList) {
      if (element is _JsonMap) {
        final normalized = Map<String, dynamic>.of(element);
        normalized['type'] = type;

        final place = PlaceModel.fromLaravelJson(normalized);

        if (place.latLng.latitude == 0 && place.latLng.longitude == 0) continue;

        // Filter lokal jika backend belum memfilter parameter q/search
        if (query.isNotEmpty) {
          final q = query.toLowerCase();
          final matches =
              place.shortName.toLowerCase().contains(q) ||
              place.displayName.toLowerCase().contains(q) ||
              type.toLowerCase().contains(q);
          if (!matches) continue;
        }

        items.add(place);
      }
    }
    return items;
  } on DioException catch (e) {
    if (CancelToken.isCancel(e)) return const <PlaceModel>[];
    return const <PlaceModel>[];
  }
}

/// Mengambil data dari 4 endpoint ApiService (wisata, restoran, penginapan, titik lokasi)
final laravelDestinationsProvider = FutureProvider.autoDispose
    .family<List<PlaceModel>, String>((ref, query) async {
      final dio = ref.watch(laravelApiDioProvider);
      final trimmed = query.trim();

      final cancelToken = CancelToken();
      ref.onDispose(() {
        if (!cancelToken.isCancelled) {
          cancelToken.cancel('Query berubah');
        }
      });

      final results = await Future.wait<List<PlaceModel>>([
        _fetchByType(
          dio: dio,
          endpoint: ApiService.wisataEndpoint,
          type: 'wisata',
          query: trimmed,
          cancelToken: cancelToken,
        ),
        _fetchByType(
          dio: dio,
          endpoint: ApiService.restoranEndpoint,
          type: 'restoran',
          query: trimmed,
          cancelToken: cancelToken,
        ),
        _fetchByType(
          dio: dio,
          endpoint: ApiService.penginapanEndpoint,
          type: 'penginapan',
          query: trimmed,
          cancelToken: cancelToken,
        ),
        _fetchByType(
          dio: dio,
          endpoint: ApiService.titikLokasiEndpoint,
          type: 'transportasi',
          query: trimmed,
          cancelToken: cancelToken,
        ),
      ]);

      return [...results[0], ...results[1], ...results[2], ...results[3]];
    });

/// Mengambil saran lokasi bawaan OpenStreetMap / Nominatim.
final osmRouteSuggestionsProvider = FutureProvider.autoDispose
    .family<List<PlaceModel>, String>((ref, query) async {
      final trimmed = query.trim();
      if (trimmed.length < 3) return const <PlaceModel>[];

      final dio = ref.watch(dioProvider);
      final cancelToken = CancelToken();
      ref.onDispose(() {
        if (!cancelToken.isCancelled) {
          cancelToken.cancel('Query berubah');
        }
      });

      try {
        final response = await dio.get<dynamic>(
          '/search',
          queryParameters: {
            'q': trimmed,
            'format': 'json',
            'limit': 8,
            'addressdetails': 1,
          },
          cancelToken: cancelToken,
        );

        final data = response.data;
        if (data is! List) return const <PlaceModel>[];

        final items = <PlaceModel>[];
        for (final element in data) {
          if (element is _JsonMap) {
            final normalized = Map<String, dynamic>.of(element);
            normalized['type'] = 'osm';
            items.add(PlaceModel.fromJson(normalized));
          }
        }
        return items;
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) {
          return const <PlaceModel>[];
        }
        return const <PlaceModel>[];
      }
    });

/// Menggabungkan hasil search SmartTrip (prioritas atas) + OpenStreetMap.
/// Maksimal 8 item: cari dulu di database, jika sisa slot (< 8) baru isi dari OSM.
final combinedRouteSuggestionsProvider = FutureProvider.autoDispose<List<PlaceModel>>((
  ref,
) async {
  const int maxTotal = 8;
  final query = ref.watch(searchQueryProvider).trim();

  // 1. Cari dulu di seluruh database SmartTrip
  final smartTripPlaces = await ref.watch(
    laravelDestinationsProvider(query).future,
  );

  final seen = <String>{};
  final merged = <PlaceModel>[];

  for (final place in smartTripPlaces) {
    if (merged.length >= maxTotal) break;
    final key =
        '${place.shortName.toLowerCase()}_${place.latLng.latitude.toStringAsFixed(4)}_${place.latLng.longitude.toStringAsFixed(4)}';
    if (seen.add(key)) {
      merged.add(place);
    }
  }

  // 2. Jika sudah penuh 8 atau query terlalu pendek, langsung kembalikan
  if (merged.length >= maxTotal || query.length < 3) {
    return merged;
  }

  // 3. Jika masih ada sisa slot (< 8), isi sisanya dari OSM
  final osmPlaces = await ref.watch(osmRouteSuggestionsProvider(query).future);

  for (final place in osmPlaces) {
    if (merged.length >= maxTotal) break;
    final key =
        '${place.shortName.toLowerCase()}_${place.latLng.latitude.toStringAsFixed(4)}_${place.latLng.longitude.toStringAsFixed(4)}';
    if (seen.add(key)) {
      merged.add(place);
    }
  }

  return merged;
});

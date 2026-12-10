import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/models/place_models.dart';
import 'package:frontend/provider/search_provider.dart';

typedef _JsonMap = Map<String, dynamic>;

/// Dio khusus API backend Laravel SmartTrip saat dijalankan melalui Chrome.
final laravelApiDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: 'http://127.0.0.1:8000/api',
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      headers: const {'Accept': 'application/json'},
    ),
  );
});

/// Mengambil hasil pencarian dari 1 route khusus di Laravel: GET /api/route-suggestions?q=...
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

      try {
        final response = await dio.get<dynamic>(
          '/route-suggestions',
          queryParameters: {if (trimmed.isNotEmpty) 'q': trimmed, 'limit': 8},
          cancelToken: cancelToken,
        );
        final body = response.data;
        final List<dynamic> rawList;
        if (body is _JsonMap) {
          final dataField = body['data'];
          rawList = dataField is List<dynamic> ? dataField : const <dynamic>[];
        } else if (body is List<dynamic>) {
          rawList = body;
        } else {
          rawList = const <dynamic>[];
        }

        final items = <PlaceModel>[];
        for (final element in rawList) {
          if (element is _JsonMap) {
            final normalized = Map<String, dynamic>.of(element);
            normalized['type'] = 'smarttrip';
            items.add(PlaceModel.fromLaravelJson(normalized));
          }
        }

        return items
            .where((p) => p.latLng.latitude != 0 || p.latLng.longitude != 0)
            .toList();
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) {
          return const <PlaceModel>[];
        }
        return const <PlaceModel>[];
      }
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
            'limit': 5,
            'addressdetails': 1,
          },
          cancelToken: cancelToken,
        );

        final data = response.data;
        if (data is! List) return const <PlaceModel>[];

        final items = <PlaceModel>[];
        for (final element in data) {
          if (element is _JsonMap) {
            items.add(PlaceModel.fromJson(element));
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
final combinedRouteSuggestionsProvider =
    FutureProvider.autoDispose<List<PlaceModel>>((ref) async {
      final query = ref.watch(searchQueryProvider).trim();

      if (query.length < 3) {
        return ref.watch(laravelDestinationsProvider(query).future);
      }

      final results = await Future.wait<List<PlaceModel>>([
        ref.watch(laravelDestinationsProvider(query).future),
        ref.watch(osmRouteSuggestionsProvider(query).future),
      ]);

      final smartTripPlaces = results[0];
      final osmPlaces = results[1];

      final seen = <String>{};
      final merged = <PlaceModel>[];

      for (final place in [...smartTripPlaces, ...osmPlaces]) {
        final key =
            '${place.shortName.toLowerCase()}_${place.latLng.latitude.toStringAsFixed(4)}_${place.latLng.longitude.toStringAsFixed(4)}';
        if (seen.add(key)) {
          merged.add(place);
        }
      }

      return merged;
    });

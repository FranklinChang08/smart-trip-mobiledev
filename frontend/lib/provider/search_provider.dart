// lib/features/search/providers/search_provider.dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/models/place_models.dart';

// ── Dio singleton
final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: AppConstants.nominatimBaseUrl,
      headers: {'User-Agent': 'OsmFlutterApp/1.0'},
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ), // BaseOptions
  ); // Dio
}); // Provider

// ── Search query notifier
final searchQueryProvider = StateProvider<String>((ref) => '');

// ── Autocomplete suggestions
final searchSuggestionsProvider = FutureProvider.autoDispose<List<PlaceModel>>((
  ref,
) async {
  final query = ref.watch(searchQueryProvider);
  if (query.trim().length < 3) return [];

  final dio = ref.watch(dioProvider);

  try {
    final response = await dio.get(
      '/search',
      queryParameters: {
        'q': query,
        'format': 'json',
        'limit': 5,
        'addressdetails': 1,
      },
    );

    final List data = response.data as List;
    return data
        .map((e) => PlaceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  } on DioException {
    return [];
  }
});

// ── Selected destination
final selectedPlaceProvider = StateProvider<PlaceModel?>((ref) => null);

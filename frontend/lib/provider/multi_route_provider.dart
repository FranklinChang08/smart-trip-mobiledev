import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:frontend/models/place_models.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/provider/route_provider.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:latlong2/latlong.dart';

final multiRouteProvider =
    StateNotifierProvider<MultiRouteNotifier, MultiRouteState>((ref) {
      return MultiRouteNotifier(ref);
    });

class MultiRouteNotifier extends StateNotifier<MultiRouteState> {
  final Ref _ref;
  int _idCounter = 2;

  WaypointRole _activeRole = WaypointRole.destination;
  int? _activeDestIndex = 0;

  WaypointRole get activeRole => _activeRole;
  int? get activeDestIndex => _activeDestIndex;

  MultiRouteNotifier(this._ref)
    : super(
        const MultiRouteState(
          origin: WaypointEntry(id: 'origin', role: WaypointRole.origin),
          destinations: [
            WaypointEntry(id: 'dest_1', role: WaypointRole.destination),
          ],
        ),
      );

  void setActiveTarget({required WaypointRole role, int? destIndex}) {
    _activeRole = role;
    _activeDestIndex = role == WaypointRole.destination ? destIndex : null;
  }

  /// Mengatur rute langsung dari lokasi GPS user (A) ke 1 destinasi dari halaman detail (1)
  Future<void> setDirectRouteToDestination({
    required PlaceModel destination,
    LatLng? userPosition,
  }) async {
    _idCounter = 2;
    _activeRole = WaypointRole.destination;
    _activeDestIndex = 0;

    final originEntry = userPosition != null
        ? WaypointEntry(
            id: 'origin',
            role: WaypointRole.origin,
            place: PlaceModel(
              shortName: 'Lokasi Saya',
              displayName: 'Lokasi Saya Saat Ini',
              latLng: userPosition,
              type: 'current_location',
            ),
          )
        : const WaypointEntry(id: 'origin', role: WaypointRole.origin);

    final destEntry = WaypointEntry(
      id: 'dest_1',
      role: WaypointRole.destination,
      place: destination,
    );

    state = MultiRouteState(origin: originEntry, destinations: [destEntry]);

    if (userPosition != null) {
      await recalculateRoute(showValidationMessageIfIncomplete: false);
    } else {
      _ref.read(routeProvider.notifier).clearRoute();
    }
  }

  LatLng? _tryParseLatLng(String raw) {
    final parts = raw.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  Future<List<PlaceModel>> _searchNominatim(String query) async {
    final dio = _ref.read(dioProvider);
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
      return const [];
    }
  }

  Future<void> selectPlace({
    required PlaceModel place,
    required WaypointRole role,
    int? destIndex,
  }) async {
    if (role == WaypointRole.origin) {
      state = state.copyWith(
        origin: state.origin.copyWith(
          place: place,
          isLoading: false,
          clearError: true,
        ),
      );
    } else if (destIndex != null &&
        destIndex >= 0 &&
        destIndex < state.destinations.length) {
      final updated = [...state.destinations];
      updated[destIndex] = updated[destIndex].copyWith(
        place: place,
        isLoading: false,
        clearError: true,
      );
      state = state.copyWith(destinations: updated);
    }

    await recalculateRoute(showValidationMessageIfIncomplete: false);
  }

  Future<bool> searchAndAssignLocation({
    required String query,
    required WaypointRole role,
    int? destIndex,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _setError(role, destIndex, 'Input lokasi tidak boleh kosong.');
      return false;
    }

    _setLoading(role, destIndex, true);

    try {
      final parsedCoords = _tryParseLatLng(trimmed);
      if (parsedCoords != null) {
        final coordPlace = PlaceModel(
          shortName:
              '${parsedCoords.latitude.toStringAsFixed(5)},${parsedCoords.longitude.toStringAsFixed(5)}',
          displayName:
              'Koordinat (${parsedCoords.latitude},${parsedCoords.longitude})',
          latLng: parsedCoords,
          type: 'coordinate',
        );
        await selectPlace(place: coordPlace, role: role, destIndex: destIndex);
        return true;
      }

      final results = await _searchNominatim(trimmed);
      if (results.isEmpty) {
        _setError(role, destIndex, 'Lokasi "$trimmed" tidak ditemukan.');
        return false;
      }

      await selectPlace(place: results.first, role: role, destIndex: destIndex);
      return true;
    } catch (_) {
      _setError(role, destIndex, 'Gagal mencari lokasi. Coba lagi.');
      return false;
    }
  }

  void clearWaypoint({required WaypointRole role, int? destIndex}) {
    if (role == WaypointRole.origin) {
      state = state.copyWith(
        origin: state.origin.copyWith(
          clearPlace: true,
          isLoading: false,
          clearError: true,
        ),
        clearPolyline: true,
        clearRouteError: true,
      );
    } else if (destIndex != null &&
        destIndex >= 0 &&
        destIndex < state.destinations.length) {
      final updated = [...state.destinations];
      updated[destIndex] = updated[destIndex].copyWith(
        clearPlace: true,
        isLoading: false,
        clearError: true,
      );
      state = state.copyWith(
        destinations: updated,
        clearPolyline: true,
        clearRouteError: true,
      );
    }
    recalculateRoute(showValidationMessageIfIncomplete: false);
  }

  Future<void> addDestination() async {
    if (!state.canAddDestination) return;
    final newId = 'dest_${_idCounter++}';
    final updated = [
      ...state.destinations,
      WaypointEntry(id: newId, role: WaypointRole.destination),
    ];
    _activeRole = WaypointRole.destination;
    _activeDestIndex = updated.length - 1;
    state = state.copyWith(destinations: updated);
    await recalculateRoute(showValidationMessageIfIncomplete: false);
  }

  Future<void> removeDestination(int index) async {
    if (!state.canRemoveDestination) return;
    if (index < 0 || index >= state.destinations.length) return;

    final updated = [...state.destinations]..removeAt(index);
    if (_activeRole == WaypointRole.destination && _activeDestIndex != null) {
      if (_activeDestIndex == index) {
        _activeDestIndex = updated.isEmpty
            ? null
            : index.clamp(0, updated.length - 1);
      } else if (_activeDestIndex! > index) {
        _activeDestIndex = _activeDestIndex! - 1;
      }
    }
    state = state.copyWith(destinations: updated);
    await recalculateRoute(showValidationMessageIfIncomplete: false);
  }

  Future<void> reorderDestinations(int oldIndex, int newIndex) async {
    final list = [...state.destinations];
    if (oldIndex < 0 || oldIndex >= list.length) return;

    int targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    targetIndex = targetIndex.clamp(0, list.length - 1);
    if (targetIndex == oldIndex) return;

    final moved = list.removeAt(oldIndex);
    list.insert(targetIndex, moved);

    if (_activeRole == WaypointRole.destination && _activeDestIndex != null) {
      if (_activeDestIndex == oldIndex) {
        _activeDestIndex = targetIndex;
      } else if (oldIndex < _activeDestIndex! &&
          targetIndex >= _activeDestIndex!) {
        _activeDestIndex = _activeDestIndex! - 1;
      } else if (oldIndex > _activeDestIndex! &&
          targetIndex <= _activeDestIndex!) {
        _activeDestIndex = _activeDestIndex! + 1;
      }
    }

    state = state.copyWith(destinations: list);
    await recalculateRoute(showValidationMessageIfIncomplete: false);
  }

  void resetAll() {
    _idCounter = 2;
    _activeRole = WaypointRole.destination;
    _activeDestIndex = 0;
    _ref.read(searchQueryProvider.notifier).state = '';
    state = const MultiRouteState(
      origin: WaypointEntry(id: 'origin', role: WaypointRole.origin),
      destinations: [
        WaypointEntry(id: 'dest_1', role: WaypointRole.destination),
      ],
    );
    _ref.read(routeProvider.notifier).clearRoute();
  }

  Future<void> recalculateRoute({
    bool showValidationMessageIfIncomplete = true,
  }) async {
    if (!state.origin.hasValidLocation) {
      _ref.read(routeProvider.notifier).clearRoute();
      if (showValidationMessageIfIncomplete) {
        state = state.copyWith(
          clearPolyline: true,
          routeError: 'Pilih atau masukkan Lokasi Awal terlebih dahulu.',
        );
      } else {
        state = state.copyWith(clearPolyline: true, clearRouteError: true);
      }
      return;
    }

    final validEntries = <({String badge, String name, LatLng coords})>[
      (
        badge: 'A',
        name: state.origin.place?.shortName ?? 'Lokasi Awal',
        coords: state.origin.latLng!,
      ),
    ];

    for (int i = 0; i < state.destinations.length; i++) {
      final dest = state.destinations[i];
      if (dest.hasValidLocation) {
        validEntries.add((
          badge: '${i + 1}',
          name: dest.place?.shortName ?? 'Tujuan ${i + 1}',
          coords: dest.latLng!,
        ));
      }
    }

    if (validEntries.length < 2) {
      _ref.read(routeProvider.notifier).clearRoute();
      if (showValidationMessageIfIncomplete) {
        state = state.copyWith(
          clearPolyline: true,
          routeError: 'Minimal masukkan 1 tujuan perjalanan yang valid.',
        );
      } else {
        state = state.copyWith(clearPolyline: true, clearRouteError: true);
      }
      return;
    }

    state = state.copyWith(isCalculatingRoute: true, clearRouteError: true);

    try {
      final orderedCoords = validEntries.map((e) => e.coords).toList();

      final routeResult = await _ref
          .read(routeProvider.notifier)
          .fetchOrderedRoute(orderedCoords);

      final legSummaries = <RouteLegSummary>[];
      for (
        int i = 0;
        i < routeResult.legs.length && i + 1 < validEntries.length;
        i++
      ) {
        final from = validEntries[i];
        final to = validEntries[i + 1];
        final metric = routeResult.legs[i];

        legSummaries.add(
          RouteLegSummary(
            legIndex: i,
            fromBadge: from.badge,
            fromName: from.name,
            toBadge: to.badge,
            toName: to.name,
            distanceMeters: metric.distanceMeters,
            durationSeconds: metric.durationSeconds,
          ),
        );
      }

      state = state.copyWith(
        polylinePoints: routeResult.points,
        totalDistanceMeters: routeResult.distanceMeters,
        totalDurationSeconds: routeResult.durationSeconds,
        legs: legSummaries,
        isCalculatingRoute: false,
        clearRouteError: true,
      );
    } catch (_) {
      state = state.copyWith(
        isCalculatingRoute: false,
        routeError: 'Gagal menghitung rute perjalanan. Coba lagi.',
      );
    }
  }

  void _setLoading(WaypointRole role, int? destIndex, bool loading) {
    if (role == WaypointRole.origin) {
      state = state.copyWith(
        origin: state.origin.copyWith(isLoading: loading, clearError: true),
      );
    } else if (destIndex != null &&
        destIndex >= 0 &&
        destIndex < state.destinations.length) {
      final updated = [...state.destinations];
      updated[destIndex] = updated[destIndex].copyWith(
        isLoading: loading,
        clearError: true,
      );
      state = state.copyWith(destinations: updated);
    }
  }

  void _setError(WaypointRole role, int? destIndex, String message) {
    if (role == WaypointRole.origin) {
      state = state.copyWith(
        origin: state.origin.copyWith(isLoading: false, errorMessage: message),
      );
    } else if (destIndex != null &&
        destIndex >= 0 &&
        destIndex < state.destinations.length) {
      final updated = [...state.destinations];
      updated[destIndex] = updated[destIndex].copyWith(
        isLoading: false,
        errorMessage: message,
      );
      state = state.copyWith(destinations: updated);
    }
  }
}

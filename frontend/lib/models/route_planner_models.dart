import 'package:flutter/material.dart';
import 'package:frontend/models/place_models.dart';
import 'package:latlong2/latlong.dart';

enum WaypointRole { origin, destination }

class WaypointEntry {
  final String id;
  final WaypointRole role;
  final PlaceModel? place;
  final bool isLoading;
  final String? errorMessage;

  const WaypointEntry({
    required this.id,
    required this.role,
    this.place,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get hasValidLocation => place != null && !isLoading;

  LatLng? get latLng => place?.latLng;

  double? get latitude => place?.latLng.latitude;

  double? get longitude => place?.latLng.longitude;

  WaypointEntry copyWith({
    String? id,
    WaypointRole? role,
    PlaceModel? place,
    bool clearPlace = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WaypointEntry(
      id: id ?? this.id,
      role: role ?? this.role,
      place: clearPlace ? null : (place ?? this.place),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MultiRouteState {
  static const int maxDestinations = 5;
  static const int minDestinations = 1;

  final WaypointEntry origin;
  final List<WaypointEntry> destinations;
  final List<LatLng> polylinePoints;
  final bool isCalculatingRoute;
  final String? routeError;

  const MultiRouteState({
    required this.origin,
    required this.destinations,
    this.polylinePoints = const [],
    this.isCalculatingRoute = false,
    this.routeError,
  });

  bool get canAddDestination => destinations.length < maxDestinations;

  bool get canRemoveDestination => destinations.length > minDestinations;

  List<WaypointEntry> get orderedValidWaypoints {
    final list = <WaypointEntry>[];
    if (origin.hasValidLocation) list.add(origin);
    for (final dest in destinations) {
      if (dest.hasValidLocation) list.add(dest);
    }
    return list;
  }

  MultiRouteState copyWith({
    WaypointEntry? origin,
    List<WaypointEntry>? destinations,
    List<LatLng>? polylinePoints,
    bool? isCalculatingRoute,
    String? routeError,
    bool clearRouteError = false,
    bool clearPolyline = false,
  }) {
    return MultiRouteState(
      origin: origin ?? this.origin,
      destinations: destinations ?? this.destinations,
      polylinePoints: clearPolyline
          ? const []
          : (polylinePoints ?? this.polylinePoints),
      isCalculatingRoute: isCalculatingRoute ?? this.isCalculatingRoute,
      routeError: clearRouteError ? null : (routeError ?? this.routeError),
    );
  }
}

class MarkerStyleSpec {
  final String badgeText;
  final Color color;
  final Color textColor;

  const MarkerStyleSpec({
    required this.badgeText,
    required this.color,
    this.textColor = Colors.white,
  });

  static MarkerStyleSpec forOrigin() => const MarkerStyleSpec(
        badgeText: 'A',
        color: Color(0xFF00AA13),
      );

  static MarkerStyleSpec forDestination(int indexZeroBased) {
    final number = indexZeroBased + 1;
    switch (number) {
      case 1:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFDC2626),
        );
      case 2:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF2563EB),
        );
      case 3:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFEA580C),
        );
      case 4:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF7C3AED),
        );
      case 5:
      default:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFEAB308),
          textColor: const Color(0xFF111827),
        );
    }
  }
}
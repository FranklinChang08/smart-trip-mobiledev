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
  /// Batas maksimal Multi Destinasi umum = 5.
  /// (Khusus Hari Perjalanan / TripItineraryPage tetap ditangani lokal di MapScreen hingga 8 titik.)
  static const int maxDestinations = 5;
  static const int minDestinations = 1;

  final WaypointEntry origin;
  final List<WaypointEntry> destinations;
  final List<LatLng> polylinePoints;
  final double? totalDistanceMeters;
  final double? totalDurationSeconds;
  final List<RouteLegSummary> legs;
  final bool isCalculatingRoute;
  final String? routeError;

  const MultiRouteState({
    required this.origin,
    required this.destinations,
    this.polylinePoints = const [],
    this.totalDistanceMeters,
    this.totalDurationSeconds,
    this.legs = const [],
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

  String get formattedDistance {
    final meters = totalDistanceMeters;
    if (meters == null || meters <= 0) return '-';
    if (meters < 1000) return '${meters.round()} m';
    final km = meters / 1000.0;
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get formattedDuration {
    final seconds = totalDurationSeconds;
    if (seconds == null || seconds <= 0) return '-';
    final totalMinutes = (seconds / 60).round().clamp(1, 99999);
    if (totalMinutes < 60) return '$totalMinutes mnt';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '$hours jam' : '$hours jam $mins mnt';
  }

  MultiRouteState copyWith({
    WaypointEntry? origin,
    List<WaypointEntry>? destinations,
    List<LatLng>? polylinePoints,
    double? totalDistanceMeters,
    double? totalDurationSeconds,
    List<RouteLegSummary>? legs,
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
      totalDistanceMeters: clearPolyline
          ? null
          : (totalDistanceMeters ?? this.totalDistanceMeters),
      totalDurationSeconds: clearPolyline
          ? null
          : (totalDurationSeconds ?? this.totalDurationSeconds),
      legs: clearPolyline ? const [] : (legs ?? this.legs),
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

  static MarkerStyleSpec forOrigin() =>
      const MarkerStyleSpec(badgeText: 'A', color: Color(0xFF00AA13));

  static MarkerStyleSpec forFinish() => const MarkerStyleSpec(
    badgeText: 'F',
    color: Color(0xFF111827), // Hitam gelap ala bendera finish
    textColor: Colors.white,
  );

  static MarkerStyleSpec forDestination(int indexZeroBased) {
    final number = indexZeroBased + 1;
    switch (number) {
      case 1:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFDC2626), // Merah
        );
      case 2:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF2563EB), // Biru
        );
      case 3:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFEA580C), // Oranye
        );
      case 4:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF7C3AED), // Ungu
        );
      case 5:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFEAB308), // Kuning
          textColor: const Color(0xFF111827),
        );
      case 6:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF0D9488), // Teal
        );
      case 7:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFF4F46E5), // Indigo
        );
      case 8:
      default:
        return MarkerStyleSpec(
          badgeText: '$number',
          color: const Color(0xFFDB2777), // Pink
        );
    }
  }
}

class RouteLegSummary {
  final int legIndex;
  final String fromBadge;
  final String fromName;
  final String toBadge;
  final String toName;
  final double distanceMeters;
  final double durationSeconds;

  const RouteLegSummary({
    required this.legIndex,
    required this.fromBadge,
    required this.fromName,
    required this.toBadge,
    required this.toName,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  String get formattedDistance {
    if (distanceMeters <= 0) return '0 m';
    if (distanceMeters < 1000) return '${distanceMeters.round()} m';
    final km = distanceMeters / 1000.0;
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  String get formattedDuration {
    if (durationSeconds <= 0) return '1 mnt';
    final totalMinutes = (durationSeconds / 60).round().clamp(1, 99999);
    if (totalMinutes < 60) return '$totalMinutes mnt';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '$hours jam' : '$hours jam $mins mnt';
  }
}

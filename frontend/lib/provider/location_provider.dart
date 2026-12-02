import 'dart:async';


import 'package:flutter_riverpod/legacy.dart';
import 'package:frontend/models/location_state.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationNotifier extends StateNotifier<LocationState> {
  StreamSubscription<Position>? _sub;
  LocationNotifier() : super(const LocationState(isLoading: true)) {
    _init();
  }
  // entry point
  Future<void> _init() async {
    final permision = await _checkPermission();
    if (!permision) {
      state = state.copyWith(
        isLoading: false,
        error: 'Location Permisson Denied',
      );
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      state = state.copyWith(
        position: LatLng(pos.latitude, pos.longitude),
        heading: pos.heading,
        speed: pos.speed,
        isLoading: false,
      );
      _startStream();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void _startStream() {
    _sub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen((pos) {
          state = state.copyWith(
            position: LatLng(pos.latitude, pos.longitude),
            heading: pos.heading,
            speed: pos.speed,
          );
        });
  }

  //user permission

  Future<bool> _checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    // Only request if already denied/granted - never call request twice
    if (permission == LocationPermission.denied) {
      // check again if a request is already in progress by catching the exception
      try {
        permission = await Geolocator.requestPermission();
      } on PermissionRequestInProgressException {
        // Wait briefly anmd re-check the result of the in-progress request
        await Future.delayed(const Duration(milliseconds: 500));
        permission = await Geolocator.checkPermission();
      }
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  @override
  void dispose() {
    _sub?.cancel;
    super.dispose();
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, LocationState>(
  (ref) => LocationNotifier(),
);

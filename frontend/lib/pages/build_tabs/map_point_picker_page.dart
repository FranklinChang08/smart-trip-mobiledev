import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/models/place_models.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/provider/location_provider.dart';
import 'package:frontend/provider/map_controller_provider.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:latlong2/latlong.dart';

class MapLocationPickerPage extends ConsumerStatefulWidget {
  final WaypointRole targetRole;
  final int? targetDestIndex;
  final LatLng? initialPoint;

  const MapLocationPickerPage({
    super.key,
    required this.targetRole,
    this.targetDestIndex,
    this.initialPoint,
  });

  @override
  ConsumerState<MapLocationPickerPage> createState() =>
      _MapLocationPickerPageState();
}

class _MapLocationPickerPageState extends ConsumerState<MapLocationPickerPage> {
  static const Color _goGreen = Color(0xFF00AA13);
  static const LatLng _fallbackCenter = LatLng(1.0456, 104.0305);

  final MapController _pickerController = MapController();
  Timer? _reverseGeocodeDebounce;

  late LatLng _currentCenter;
  String? _resolvedTitle;
  String? _resolvedSubtitle;
  bool _isResolvingAddress = false;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    final userPos = ref.read(locationProvider).position;
    _currentCenter = widget.initialPoint ?? userPos ?? _fallbackCenter;
    _scheduleReverseGeocode(_currentCenter);
  }

  @override
  void dispose() {
    _reverseGeocodeDebounce?.cancel();
    _pickerController.dispose();
    super.dispose();
  }

  String get _targetSlotLabel {
    if (widget.targetRole == WaypointRole.origin) {
      return 'Lokasi Awal (A)';
    }
    return 'Tujuan ${(widget.targetDestIndex ?? 0) + 1}';
  }

  void _scheduleReverseGeocode(LatLng point) {
    _reverseGeocodeDebounce?.cancel();
    setState(() {
      _isResolvingAddress = true;
    });

    _reverseGeocodeDebounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _reverseGeocode(point);
    });
  }

  Future<void> _reverseGeocode(LatLng point) async {
    final dio = ref.read(dioProvider);
    try {
      final response = await dio.get(
        '/reverse',
        queryParameters: {
          'lat': point.latitude,
          'lon': point.longitude,
          'format': 'json',
          'addressdetails': 1,
        },
      );

      if (!mounted) return;
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final displayName = (data['display_name'] as String?)?.trim();
        final address = data['address'] as Map<String, dynamic>?;
        final shortName =
            (address?['amenity'] as String?) ??
            (address?['road'] as String?) ??
            (address?['suburb'] as String?) ??
            (address?['city'] as String?) ??
            (displayName?.split(',').first.trim()) ??
            _formatCoordString(point);

        setState(() {
          _resolvedTitle = shortName.isNotEmpty
              ? shortName
              : _formatCoordString(point);
          _resolvedSubtitle = displayName?.isNotEmpty == true
              ? displayName
              : _formatCoordString(point);
          _isResolvingAddress = false;
        });
        return;
      }
    } on DioException {
      // Fallback ke koordinat bila gagal
    }

    if (!mounted) return;
    setState(() {
      _resolvedTitle = _formatCoordString(point);
      _resolvedSubtitle =
          'Latitude: ${point.latitude.toStringAsFixed(6)}, Longitude:${point.longitude.toStringAsFixed(6)}';
      _isResolvingAddress = false;
    });
  }

  String _formatCoordString(LatLng point) {
    return '${point.latitude.toStringAsFixed(6)},${point.longitude.toStringAsFixed(6)}';
  }

  void _centerToUserLocation() {
    final pos = ref.read(locationProvider).position;
    if (pos == null || !_mapReady) return;
    setState(() => _currentCenter = pos);
    _pickerController.move(pos, AppConstants.defaultZoom);
    _scheduleReverseGeocode(pos);
  }

  void _confirmSelection() {
    final lat = _currentCenter.latitude;
    final lng = _currentCenter.longitude;
    final coordText = '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';

    final place = PlaceModel(
      shortName: _resolvedTitle ?? coordText,
      displayName: _resolvedSubtitle ?? 'Koordinat $coordText',
      latLng: LatLng(lat, lng),
      type: 'map_picker',
    );

    Navigator.of(context).pop<PlaceModel>(place);
  }

  @override
  Widget build(BuildContext context) {
    final isSatellite = ref.watch(isSatelliteProvider);
    final userPos = ref.watch(locationProvider).position;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih lewat peta',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            Text(
              'Untuk: $_targetSlotLabel',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _goGreen,
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _pickerController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: AppConstants.defaultZoom,
              onMapReady: () {
                _mapReady = true;
              },
              onPositionChanged: (camera, hasGesture) {
                final center = camera.center;
                if (center.latitude == _currentCenter.latitude &&
                    center.longitude == _currentCenter.longitude) {
                  return;
                }
                _currentCenter = center;
                if (hasGesture) {
                  _scheduleReverseGeocode(center);
                }
              },
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              TileLayer(
                maxZoom: 19,
                urlTemplate: isSatellite
                    ? AppConstants.satelliteTileUrl
                    : AppConstants.osmTileUrl,
                userAgentPackageName: 'com.example.osm_flutter_map',
              ),
            ],
          ),
          IgnorePointer(
            child: Center(
              child: Transform.translate(
                offset: const Offset(0, -18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        _targetSlotLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(Icons.location_pin, size: 42, color: _goGreen),
                  ],
                ),
              ),
            ),
          ),
          if (userPos != null)
            Positioned(
              right: 16,
              bottom: 215,
              child: Material(
                elevation: 4,
                shape: const CircleBorder(),
                color: Colors.white,
                child: IconButton(
                  tooltip: 'Ke lokasi saya',
                  icon: const Icon(Icons.my_location_rounded, color: _goGreen),
                  onPressed: _centerToUserLocation,
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(24),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _goGreen.withAlpha(20),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.place_rounded,
                            color: _goGreen,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isResolvingAddress
                                    ? 'Mencari nama lokasi...'
                                    : (_resolvedTitle ??
                                          _formatCoordString(_currentCenter)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _resolvedSubtitle ??
                                    _formatCoordString(_currentCenter),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F7F8),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Lat: ${_currentCenter.latitude.toStringAsFixed(6)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Lng: ${_currentCenter.longitude.toStringAsFixed(6)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _confirmSelection,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text(
                          'Konfirmasi Lokasi',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _goGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

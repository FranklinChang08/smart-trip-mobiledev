import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/components/widget/custom_marker.dart';
import 'package:frontend/components/widget/map_controls.dart';
import 'package:frontend/components/widget/search_bar_widget.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/models/route_state.dart';
import 'package:frontend/provider/location_provider.dart';
import 'package:frontend/provider/map_controller_provider.dart';
import 'package:frontend/provider/route_provider.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:latlong2/latlong.dart';


class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  // Defaul Location: Indonesia, Kepulauan Riau
  static const LatLng _defaultCenter = LatLng(1.0456, 104.0305);

  bool _mapReady = false;

  void _onMapReady() {
    setState(() => _mapReady = true);

    final pos = ref.read(locationProvider).position;

    if (pos != null) {
      ref
          .read(mapControllerProvider)
          .moveSmooth(pos, zoom: AppConstants.defaultZoom);
    }
  }

  void _handleNAviagionCamera(RouteState route) {
    if (!_mapReady) return;
    if (route.status == NavigationStatus.navigating &&
        route.animatedMarkerPos != null) {
      ref
          .read(mapControllerProvider)
          .moveSmooth(route.animatedMarkerPos!, zoom: AppConstants.defaultZoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);
    final isSatellite = ref.watch(isSatelliteProvider);
    final mapController = ref.watch(mapControllerProvider);

    final destination = ref.watch(selectedPlaceProvider);
    final route = ref.watch(routeProvider);

    ref.listen(locationProvider, (prev, next) {
      if (!_mapReady) return;

      if (prev?.position == null && next.position != null) {
        ref
            .read(mapControllerProvider)
            .moveSmooth(next.position!, zoom: AppConstants.defaultZoom);
      }
    });

    ref.listen(routeProvider, (_, next) => _handleNAviagionCamera(next));

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: location.position ?? _defaultCenter,
              initialZoom: AppConstants.defaultZoom,
              onMapReady: _onMapReady,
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
              // Route polyline
              if (route.routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    // Shadow
                    Polyline(
                      points: route.routePoints,
                      strokeWidth: 8,
                      color: Colors.black.withAlpha(20),
                    ), // Polyline
                    // Main route
                    Polyline(
                      points: route.routePoints,
                      strokeWidth: 5,
                      color: const Color(0xFF1565C0),
                      strokeCap: StrokeCap.round,
                      strokeJoin: StrokeJoin.round,
                    ), // Polyline
                    // Animated progress overlay
                    if (route.status == NavigationStatus.navigating &&
                        route.currentSegmentIndex > 0)
                      Polyline(
                        points: route.routePoints
                            .take(route.currentSegmentIndex)
                            .toList(),
                        strokeWidth: 5,
                        color: Colors.green,
                        strokeCap: StrokeCap.round,
                      ), // Polyline
                  ],
                ), // PolylineLayer
              // Markers layer

              MarkerLayer(
                markers: [
                  if (location.position != null)
                    Marker(
                      point: location.position!,
                      width: 50,
                      height: 50,
                      child: UserLocationMarker(heading: location.heading ?? 0),
                    ),
                  if (destination != null &&
                      route.status != NavigationStatus.navigating)
                    Marker(
                      point: destination.latLng,
                      width: 50,
                      height: 70,
                      child: const DestinationMarker(),
                    ),
                  if (route.animatedMarkerPos != null &&
                      route.status != NavigationStatus.navigating)
                    Marker(
                      point: route.animatedMarkerPos!,
                      width: 44,
                      height: 44,
                      child: NavigationMarker(
                        bearing: route.animatedMarkerBearing ?? 0,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: const SearchBarWidget(),
          ),
          Positioned(right: 16, bottom: 200, child: const MapControls()),
          if (location.error != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 80,
              left: 16,
              right: 16,
              child: Material(
                borderRadius: BorderRadius.circular(12),
                color: Colors.red,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_rounded, color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          location.error!,
                          style: const TextStyle(color: Colors.white),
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

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/components/widget/custom_marker.dart';
import 'package:frontend/components/widget/map_controls.dart';
import 'package:frontend/components/widget/search_bar_widget.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/models/route_state.dart';
import 'package:frontend/pages/build_tabs/multi_destination_planner_tabs.dart';
import 'package:frontend/provider/location_provider.dart';
import 'package:frontend/provider/map_controller_provider.dart';
import 'package:frontend/provider/multi_route_provider.dart';
import 'package:frontend/provider/route_provider.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:latlong2/latlong.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const LatLng _defaultCenter = LatLng(1.0456, 104.0305);

  bool _mapReady = false;
  bool _initialCentered = false;

  void _onMapReady() {
    setState(() => _mapReady = true);

    final pos = ref.read(locationProvider).position;
    if (pos != null && !_initialCentered) {
      _initialCentered = true;
      ref
          .read(mapControllerProvider)
          .moveSmooth(pos, zoom: AppConstants.defaultZoom);
    }
  }

  void _handleNavigationCamera(RouteState route) {
    if (!_mapReady) return;
    if (route.status == NavigationStatus.navigating &&
        route.animatedMarkerPos != null) {
      ref
          .read(mapControllerProvider)
          .moveSmooth(route.animatedMarkerPos!, zoom: AppConstants.defaultZoom);
    }
  }

  Future<void> _openMultiRoutePlanner() async {
    final shouldShowRoute = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const MultiDestinationPlannerPage()),
    );

    if (shouldShowRoute == true && mounted && _mapReady) {
      final multiState = ref.read(multiRouteProvider);
      final points = multiState.orderedValidWaypoints
          .map((w) => w.latLng!)
          .toList();
      if (points.length == 1) {
        ref
            .read(mapControllerProvider)
            .moveSmooth(points.first, zoom: AppConstants.defaultZoom);
      } else if (points.length > 1) {
        ref
            .read(mapControllerProvider)
            .fitCamera(
              CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(64),
              ),
            );
      }
    }
  }

  List<Marker> _buildMultiMarkers(MultiRouteState multiState) {
    final markers = <Marker>[];

    if (multiState.origin.hasValidLocation) {
      final style = MarkerStyleSpec.forOrigin();
      markers.add(
        Marker(
          point: multiState.origin.latLng!,
          width: 42,
          height: 42,
          child: _BadgePin(style: style),
        ),
      );
    }

    for (int i = 0; i < multiState.destinations.length; i++) {
      final dest = multiState.destinations[i];
      if (dest.hasValidLocation) {
        final style = MarkerStyleSpec.forDestination(i);
        markers.add(
          Marker(
            point: dest.latLng!,
            width: 42,
            height: 42,
            child: _BadgePin(style: style),
          ),
        );
      }
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);
    final isSatellite = ref.watch(isSatelliteProvider);
    final mapController = ref.watch(mapControllerProvider);
    final destination = ref.watch(selectedPlaceProvider);
    final route = ref.watch(routeProvider);
    final multiState = ref.watch(multiRouteProvider);

    ref.listen(locationProvider, (prev, next) {
      if (!_mapReady || _initialCentered) return;
      if (prev?.position == null && next.position != null) {
        _initialCentered = true;
        ref
            .read(mapControllerProvider)
            .moveSmooth(next.position!, zoom: AppConstants.defaultZoom);
      }
    });

    ref.listen(routeProvider, (_, next) => _handleNavigationCamera(next));

    final hasMultiRoute = multiState.polylinePoints.length >= 2;
    final activePolyline = hasMultiRoute
        ? multiState.polylinePoints
        : route.routePoints;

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
              if (activePolyline.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: activePolyline,
                      strokeWidth: 8,
                      color: Colors.black.withAlpha(20),
                    ),
                    Polyline(
                      points: activePolyline,
                      strokeWidth: 5,
                      color: const Color(0xFF00AA13),
                      strokeCap: StrokeCap.round,
                      strokeJoin: StrokeJoin.round,
                    ),
                    if (route.status == NavigationStatus.navigating &&
                        route.currentSegmentIndex > 0)
                      Polyline(
                        points: activePolyline
                            .take(route.currentSegmentIndex)
                            .toList(),
                        strokeWidth: 5,
                        color: const Color(0xFF1565C0),
                        strokeCap: StrokeCap.round,
                      ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (location.position != null)
                    Marker(
                      point: location.position!,
                      width: 50,
                      height: 50,
                      child: UserLocationMarker(heading: location.heading ?? 0),
                    ),
                  if (!hasMultiRoute &&
                      destination != null &&
                      route.status != NavigationStatus.navigating)
                    Marker(
                      point: destination.latLng,
                      width: 50,
                      height: 70,
                      child: const DestinationMarker(),
                    ),
                  ..._buildMultiMarkers(multiState),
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
          Positioned(
            left: 16,
            bottom: MediaQuery.of(context).padding.bottom + 20,
            child: Material(
              elevation: 4,
              shadowColor: Colors.black26,
              borderRadius: BorderRadius.circular(28),
              color: Colors.white,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: _openMultiRoutePlanner,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00AA13).withAlpha(24),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.alt_route_rounded,
                          size: 16,
                          color: Color(0xFF00AA13),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        hasMultiRoute
                            ? 'Multi Route (${multiState.destinations.where((d) => d.hasValidLocation).length} tujuan)'
                            : 'Multi Destination',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 84,
            child: const MapControls(),
          ),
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

class _BadgePin extends StatelessWidget {
  final MarkerStyleSpec style;

  const _BadgePin({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: style.color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(55),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        style.badgeText,
        style: TextStyle(
          color: style.textColor,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}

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

    final multiState = ref.read(multiRouteProvider);
    final routePoints = <LatLng>[
      ...multiState.polylinePoints,
      ...multiState.orderedValidWaypoints
          .map((w) => w.latLng)
          .whereType<LatLng>(),
    ];

    if (routePoints.length == 1) {
      _initialCentered = true;
      ref.read(mapControllerProvider).moveSmooth(routePoints.first, zoom: 15.5);
      return;
    } else if (routePoints.length > 1) {
      _initialCentered = true;
      ref
          .read(mapControllerProvider)
          .fitCamera(
            CameraFit.coordinates(
              coordinates: routePoints,
              padding: const EdgeInsets.fromLTRB(56, 110, 56, 250),
            ),
          );
      return;
    }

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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_mapReady) return;
        final multiState = ref.read(multiRouteProvider);
        final points = <LatLng>[
          ...multiState.polylinePoints,
          ...multiState.orderedValidWaypoints
              .map((w) => w.latLng)
              .whereType<LatLng>(),
        ];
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
                  padding: const EdgeInsets.fromLTRB(56, 110, 56, 250),
                ),
              );
        }
      });
    }
  }

  List<Marker> _buildMultiMarkers(MultiRouteState multiState) {
    final markers = <Marker>[];

    if (multiState.origin.hasValidLocation) {
      final style = MarkerStyleSpec.forOrigin();
      markers.add(
        Marker(
          key: ValueKey('marker_${multiState.origin.id}'),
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
            key: ValueKey('marker_${dest.id}_$i'),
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
    final validStopCount = multiState.destinations
        .where((d) => d.hasValidLocation)
        .length;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            key: const ValueKey('main_osm_flutter_map'),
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

          // Bilah Pencarian Atas + Tombol Back jika dibuka via Navigator.push
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                if (Navigator.of(context).canPop()) ...[
                  Material(
                    elevation: 3,
                    shape: const CircleBorder(),
                    color: Colors.white,
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.black87,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                const Expanded(child: SearchBarWidget()),
              ],
            ),
          ),

          // Kontrol Peta
          Positioned(
            right: 16,
            bottom: hasMultiRoute ? bottomPadding + 245 : bottomPadding + 84,
            child: const MapControls(),
          ),

          // Tombol Multi Destination
          if (!hasMultiRoute)
            Positioned(
              left: 16,
              bottom: bottomPadding + 20,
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
                        const Text(
                          'Multi Destination',
                          style: TextStyle(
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

          // Kartu Ringkasan Total & Rincian Per Segmen (Scrollable jika > 5 baris)
          if (hasMultiRoute)
            Positioned(
              left: 16,
              right: 16,
              bottom: bottomPadding + 16,
              child: _RouteSummaryBottomCard(
                distanceText: multiState.formattedDistance,
                durationText: multiState.formattedDuration,
                stopCount: validStopCount,
                legs: multiState.legs,
                onEditRoute: _openMultiRoutePlanner,
                onClearRoute: () =>
                    ref.read(multiRouteProvider.notifier).resetAll(),
              ),
            ),

          // Banner Error Lokasi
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

class _RouteSummaryBottomCard extends StatefulWidget {
  final String distanceText;
  final String durationText;
  final int stopCount;
  final List<RouteLegSummary> legs;
  final VoidCallback onEditRoute;
  final VoidCallback onClearRoute;

  const _RouteSummaryBottomCard({
    required this.distanceText,
    required this.durationText,
    required this.stopCount,
    required this.legs,
    required this.onEditRoute,
    required this.onClearRoute,
  });

  @override
  State<_RouteSummaryBottomCard> createState() =>
      _RouteSummaryBottomCardState();
}

class _RouteSummaryBottomCardState extends State<_RouteSummaryBottomCard> {
  static const int _maxVisibleRows = 5;
  static const double _singleRowHeight = 28.0;
  static const double _rowSpacing = 8.0;

  bool _isExpanded = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Color _badgeColor(String badge) {
    if (badge == 'A') return MarkerStyleSpec.forOrigin().color;
    final numIdx = (int.tryParse(badge) ?? 1) - 1;
    const palette = [
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFFEA580C),
      Color(0xFFDB2777),
      Color(0xFFEAB308),
      Color(0xFF0D9488),
      Color(0xFF4F46E5),
    ];
    return palette[numIdx.abs() % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final isScrollable = widget.legs.length > _maxVisibleRows;
    const double maxFiveRowsHeight =
        (_singleRowHeight * _maxVisibleRows) +
        (_rowSpacing * (_maxVisibleRows - 1));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(30),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _MetricBadge(
                      icon: Icons.schedule_rounded,
                      label: 'Total Waktu',
                      value: widget.durationText,
                      accentColor: const Color(0xFF00AA13),
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: const Color(0xFFE5E7EB),
                    ),
                    _MetricBadge(
                      icon: Icons.straighten_rounded,
                      label: '${widget.stopCount} Tujuan',
                      value: widget.distanceText,
                      accentColor: const Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
              if (widget.legs.isNotEmpty)
                IconButton(
                  tooltip: _isExpanded
                      ? 'Sembunyikan rincian segmen'
                      : 'Lihat rincian segmen',
                  onPressed: () => setState(() => _isExpanded = !_isExpanded),
                  icon: Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    color: Colors.black87,
                  ),
                ),
              IconButton(
                tooltip: 'Hapus rute',
                onPressed: widget.onClearRoute,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: Colors.black54,
                ),
              ),
              FilledButton(
                onPressed: widget.onEditRoute,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF00AA13),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Ubah',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (_isExpanded && widget.legs.isNotEmpty) ...[
            const Divider(height: 18, color: Color(0xFFEEEEEE)),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: maxFiveRowsHeight),
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: isScrollable,
                radius: const Radius.circular(8),
                child: ListView.separated(
                  controller: _scrollController,
                  shrinkWrap: true,
                  physics: isScrollable
                      ? const BouncingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.only(right: isScrollable ? 8 : 0),
                  itemCount: widget.legs.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: _rowSpacing),
                  itemBuilder: (context, index) {
                    final leg = widget.legs[index];
                    return SizedBox(
                      height: _singleRowHeight,
                      child: Row(
                        children: [
                          _MiniStopBadge(
                            text: leg.fromBadge,
                            color: _badgeColor(leg.fromBadge),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: Colors.black45,
                            ),
                          ),
                          _MiniStopBadge(
                            text: leg.toBadge,
                            color: _badgeColor(leg.toBadge),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${leg.fromName} → ${leg.toName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${leg.formattedDistance} • ${leg.formattedDuration}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            if (isScrollable)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.swipe_vertical_rounded,
                      size: 12,
                      color: Colors.grey.shade500,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Geser untuk melihat ${widget.legs.length} segmen rute',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  const _MetricBadge({
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: accentColor.withAlpha(22),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: accentColor),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniStopBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniStopBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    final isYellow = text == '5';
    return Container(
      constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          fontSize: text.length > 1 ? 9.5 : 10.5,
          fontWeight: FontWeight.w900,
          color: isYellow ? const Color(0xFF111827) : Colors.white,
        ),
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

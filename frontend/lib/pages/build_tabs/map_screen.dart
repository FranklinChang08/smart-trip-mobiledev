import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/components/widget/custom_marker.dart';
import 'package:frontend/components/widget/map_controls.dart';
import 'package:frontend/core/utils/app_contains.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/models/route_state.dart';
import 'package:frontend/pages/build_tabs/multi_destination_planner_tabs.dart';
import 'package:frontend/provider/location_provider.dart';
import 'package:frontend/provider/map_controller_provider.dart';
import 'package:frontend/provider/multi_route_provider.dart';
import 'package:frontend/provider/route_provider.dart';
import 'package:frontend/provider/search_provider.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class MapScreen extends ConsumerStatefulWidget {
  /// Mode 1: Navigasi tunggal dari Detail Destinasi
  final Map<String, dynamic>? targetDestination;
  final bool useCurrentLocationAsStart;

  /// Mode 2: Multi-destinasi khusus Hari Perjalanan (maks 8 tujuan)
  final List? initialWaypoints;
  final bool autoRouteMultiDestination;

  const MapScreen({
    super.key,
    this.targetDestination,
    this.useCurrentLocationAsStart = false,
    this.initialWaypoints,
    this.autoRouteMultiDestination = false,
  });

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const LatLng _defaultCenter = LatLng(1.0456, 104.0305);

  bool _mapReady = false;
  bool _initialCentered = false;

  // State lokal khusus rute yang dikirim dari Detail Destinasi / Hari Perjalanan
  bool _isLoadingItineraryRoute = false;
  List<LatLng> _itineraryPolyline = [];
  List _itineraryWaypoints = [];
  List<RouteLegSummary> _itineraryLegs = [];
  double _itineraryTotalDistance = 0;
  double _itineraryTotalDuration = 0;
  bool _didTriggerItineraryRoute = false;

  bool get _isItineraryMode =>
      widget.targetDestination != null ||
      (widget.initialWaypoints != null && widget.initialWaypoints!.isNotEmpty);

  /// Bersihkan semua bekas routing & pin (lokal + global provider)
  void _clearAllRoutes({bool clearItineraryState = true}) {
    if (clearItineraryState && mounted) {
      setState(() {
        _itineraryPolyline = [];
        _itineraryWaypoints = [];
        _itineraryLegs = [];
        _itineraryTotalDistance = 0;
        _itineraryTotalDuration = 0;
        _didTriggerItineraryRoute = false;
      });
    }

    ref.read(selectedPlaceProvider.notifier).state = null;
    ref.read(multiRouteProvider.notifier).resetAll();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (_isItineraryMode) {
        _clearAllRoutes(clearItineraryState: false);

        if (widget.autoRouteMultiDestination &&
            widget.initialWaypoints != null &&
            widget.initialWaypoints!.length >= 2) {
          _loadItineraryMultiRoute(widget.initialWaypoints!);
        }
      } else {
        _clearAllRoutes();
      }
    });
  }

  @override
  void dispose() {
    if (_isItineraryMode) {
      Future.microtask(() {
        try {
          ref.read(selectedPlaceProvider.notifier).state = null;
          ref.read(multiRouteProvider.notifier).resetAll();
        } catch (_) {
          // Abaikan jika container/ref sudah di-unmount
        }
      });
    }
    super.dispose();
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double seconds) {
    final totalMinutes = (seconds / 60).round().clamp(1, 1440);
    if (totalMinutes < 60) return '$totalMinutes mnt';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '$hours jam' : '$hours j $mins m';
  }

  /// Mode 1: Ambil lokasi GPS saat ini lalu hitung rute OSRM ke 1 destinasi
  Future<void> _loadSingleDestinationRoute(LatLng currentPos) async {
    final target = widget.targetDestination;
    if (target == null || _didTriggerItineraryRoute) return;

    final destLat = (target['latitude'] as num?)?.toDouble();
    final destLng = (target['longitude'] as num?)?.toDouble();
    if (destLat == null || destLng == null) return;

    _didTriggerItineraryRoute = true;
    final waypoints = [
      {
        'name': 'Lokasi Saat Ini',
        'latitude': currentPos.latitude,
        'longitude': currentPos.longitude,
        'role': 'start',
      },
      {
        'id': target['id'],
        'name': target['name'] ?? 'Tujuan',
        'latitude': destLat,
        'longitude': destLng,
        'role': 'stop',
      },
    ];

    await _loadItineraryMultiRoute(waypoints);
  }

  /// Hitung rute OSRM berurutan untuk daftar waypoints
  Future<void> _loadItineraryMultiRoute(List rawWaypoints) async {
    final validPoints = rawWaypoints.where((w) {
      return w['latitude'] is num && w['longitude'] is num;
    }).toList();

    if (validPoints.length < 2) return;

    setState(() {
      _isLoadingItineraryRoute = true;
      _itineraryWaypoints = validPoints;
    });

    try {
      final coordPath = validPoints
          .map((w) => '${w['longitude']},${w['latitude']}')
          .join(';');

      final uri = Uri.parse(
        '${AppConstants.osrmBaseUrl}/$coordPath?overview=full&geometries=geojson&steps=false',
      );

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['code'] == 'Ok' &&
            data['routes'] is List &&
            (data['routes'] as List).isNotEmpty) {
          final routeData = data['routes'][0];
          final coords = (routeData['geometry']['coordinates'] as List)
              .map<LatLng>(
                (c) =>
                    LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
              )
              .toList();

          final totalDist = (routeData['distance'] as num?)?.toDouble() ?? 0;
          final totalDur = (routeData['duration'] as num?)?.toDouble() ?? 0;
          final rawLegs = routeData['legs'] as List? ?? [];

          final parsedLegs = <RouteLegSummary>[];
          for (
            int i = 0;
            i < rawLegs.length && i + 1 < validPoints.length;
            i++
          ) {
            final leg = rawLegs[i];
            final fromWp = validPoints[i];
            final toWp = validPoints[i + 1];
            final isLastLeg = i + 1 == validPoints.length - 1;

            parsedLegs.add(
              RouteLegSummary(
                legIndex: i,
                fromBadge: i == 0 ? 'A' : '$i',
                toBadge: isLastLeg ? 'F' : '${i + 1}',
                fromName: (fromWp['name'] ?? 'Titik $i').toString(),
                toName: (toWp['name'] ?? 'Titik ${i + 1}').toString(),
                distanceMeters: (leg['distance'] as num?)?.toDouble() ?? 0,
                durationSeconds: (leg['duration'] as num?)?.toDouble() ?? 0,
              ),
            );
          }

          if (!mounted) return;
          setState(() {
            _itineraryPolyline = coords;
            _itineraryTotalDistance = totalDist;
            _itineraryTotalDuration = totalDur;
            _itineraryLegs = parsedLegs;
          });

          _fitCameraToPoints([
            ...coords,
            ...validPoints.map(
              (w) => LatLng(
                (w['latitude'] as num).toDouble(),
                (w['longitude'] as num).toDouble(),
              ),
            ),
          ]);
        }
      }
    } catch (e) {
      debugPrint('Gagal memuat rute itinerary di MapScreen: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengambil rute jalan dari OSRM.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingItineraryRoute = false);
      }
    }
  }

  void _fitCameraToPoints(List<LatLng> points) {
    if (!_mapReady || points.isEmpty) return;
    if (points.length == 1) {
      _initialCentered = true;
      ref.read(mapControllerProvider).moveSmooth(points.first, zoom: 15.5);
    } else {
      _initialCentered = true;
      final isWide = MediaQuery.of(context).size.width >= 600;
      ref
          .read(mapControllerProvider)
          .fitCamera(
            CameraFit.coordinates(
              coordinates: points,
              padding: isWide
                  ? const EdgeInsets.fromLTRB(80, 120, 80, 260)
                  : const EdgeInsets.fromLTRB(56, 120, 56, 250),
            ),
          );
    }
  }

  void _onMapReady() {
    setState(() => _mapReady = true);

    if (_itineraryPolyline.isNotEmpty) {
      _fitCameraToPoints(_itineraryPolyline);
      return;
    }

    final pos = ref.read(locationProvider).position;
    if (widget.targetDestination != null &&
        widget.useCurrentLocationAsStart &&
        pos != null &&
        !_didTriggerItineraryRoute) {
      _loadSingleDestinationRoute(pos);
      return;
    }

    final multiState = ref.read(multiRouteProvider);
    final routePoints = <LatLng>[
      ...multiState.polylinePoints,
      ...multiState.orderedValidWaypoints
          .map((w) => w.latLng)
          .whereType<LatLng>(),
    ];

    if (routePoints.isNotEmpty) {
      _fitCameraToPoints(routePoints);
      return;
    }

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
      setState(() {
        _itineraryPolyline = [];
        _itineraryWaypoints = [];
        _itineraryLegs = [];
        _itineraryTotalDistance = 0;
        _itineraryTotalDuration = 0;
        _didTriggerItineraryRoute = false;
      });
      ref.read(selectedPlaceProvider.notifier).state = null;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_mapReady) return;
        final multiState = ref.read(multiRouteProvider);
        final points = <LatLng>[
          ...multiState.polylinePoints,
          ...multiState.orderedValidWaypoints
              .map((w) => w.latLng)
              .whereType<LatLng>(),
        ];
        _fitCameraToPoints(points);
      });
    }
  }

  List<Marker> _buildItineraryMarkers() {
    final markers = <Marker>[];
    for (int i = 0; i < _itineraryWaypoints.length; i++) {
      final wp = _itineraryWaypoints[i];
      final lat = (wp['latitude'] as num).toDouble();
      final lng = (wp['longitude'] as num).toDouble();
      final isLast = i == _itineraryWaypoints.length - 1 && i > 0;

      final style = i == 0
          ? MarkerStyleSpec.forOrigin()
          : (isLast
                ? MarkerStyleSpec.forFinish()
                : MarkerStyleSpec.forDestination(i - 1));

      markers.add(
        Marker(
          key: ValueKey('itinerary_marker_$i'),
          point: LatLng(lat, lng),
          width: isLast ? 46 : 42,
          height: isLast ? 46 : 42,
          child: _BadgePin(style: style),
        ),
      );
    }
    return markers;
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
      if (widget.targetDestination != null &&
          widget.useCurrentLocationAsStart &&
          !_didTriggerItineraryRoute &&
          next.position != null) {
        _loadSingleDestinationRoute(next.position!);
        return;
      }

      if (!_mapReady || _initialCentered) return;
      if (prev?.position == null && next.position != null) {
        _initialCentered = true;
        ref
            .read(mapControllerProvider)
            .moveSmooth(next.position!, zoom: AppConstants.defaultZoom);
      }
    });

    ref.listen(routeProvider, (_, next) => _handleNavigationCamera(next));

    final hasItineraryRoute = _itineraryPolyline.length >= 2;
    final hasMultiRoute =
        hasItineraryRoute || multiState.polylinePoints.length >= 2;
    final activePolyline = hasItineraryRoute
        ? _itineraryPolyline
        : (multiState.polylinePoints.length >= 2
              ? multiState.polylinePoints
              : route.routePoints);
    final validStopCount = hasItineraryRoute
        ? (_itineraryWaypoints.length - 1).clamp(0, 99)
        : multiState.destinations.where((d) => d.hasValidLocation).length;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool isWide = constraints.maxWidth >= 600;
          final double sidePadding = isWide ? 24 : 16;

          return Stack(
            children: [
              // Peta Full-Screen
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
                          child: UserLocationMarker(
                            heading: location.heading ?? 0,
                          ),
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
                      if (hasItineraryRoute)
                        ..._buildItineraryMarkers()
                      else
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

              // Header Atas: Responsif (Full width di mobile, maxWidth 560 di tablet/desktop)
              Positioned(
                top: MediaQuery.of(context).padding.top + 12,
                left: sidePadding,
                right: sidePadding,
                child: Align(
                  alignment: isWide ? Alignment.topLeft : Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isWide ? 560 : double.infinity,
                    ),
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
                              onPressed: () {
                                _clearAllRoutes();
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Material(
                            elevation: 4,
                            shadowColor: Colors.black26,
                            borderRadius: BorderRadius.circular(18),
                            color: Colors.white,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: _openMultiRoutePlanner,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF00AA13)
                                            .withAlpha(24),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.alt_route_rounded,
                                        size: 20,
                                        color: Color(0xFF00AA13),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            hasItineraryRoute
                                                ? 'Rute Hari Perjalanan'
                                                : (hasMultiRoute
                                                      ? 'Rute Multi Destinasi'
                                                      : 'Atur Multi Destinasi'),
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF111827),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            hasMultiRoute
                                                ? '$validStopCount tujuan • Tap untuk ubah / buat rute baru'
                                                : 'Pilih titik awal & hingga 5 destinasi',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF00AA13),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        hasMultiRoute ? 'Ubah' : 'Atur',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Indikator loading saat menghitung rute
              if (_isLoadingItineraryRoute)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 82,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(25),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF00AA13),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Menyusun rute OpenStreetMap...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Kontrol Peta
              Positioned(
                right: sidePadding,
                bottom: hasMultiRoute && !isWide
                    ? bottomPadding + 245
                    : bottomPadding + (isWide ? 24 : 84),
                child: const MapControls(),
              ),

              // Kartu Ringkasan Total & Rincian Per Segmen
              if (hasMultiRoute)
                Positioned(
                  left: sidePadding,
                  right: sidePadding,
                  bottom: bottomPadding + (isWide ? 24 : 16),
                  child: Align(
                    alignment: isWide
                        ? Alignment.bottomLeft
                        : Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 560 : double.infinity,
                      ),
                      child: _RouteSummaryBottomCard(
                        distanceText: hasItineraryRoute
                            ? _formatDistance(_itineraryTotalDistance)
                            : multiState.formattedDistance,
                        durationText: hasItineraryRoute
                            ? _formatDuration(_itineraryTotalDuration)
                            : multiState.formattedDuration,
                        stopCount: validStopCount,
                        legs: hasItineraryRoute
                            ? _itineraryLegs
                            : multiState.legs,
                        onEditRoute: _openMultiRoutePlanner,
                        onClearRoute: () => _clearAllRoutes(),
                      ),
                    ),
                  ),
                ),

              // Banner Error Lokasi
              if (location.error != null)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 88,
                  left: sidePadding,
                  right: sidePadding,
                  child: Align(
                    alignment: isWide ? Alignment.topLeft : Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 560 : double.infinity,
                      ),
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
                              const Icon(
                                Icons.warning_rounded,
                                color: Colors.white,
                              ),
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
                  ),
                ),
            ],
          );
        },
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
    if (badge == 'F') return MarkerStyleSpec.forFinish().color;
    final numIdx = (int.tryParse(badge) ?? 1) - 1;
    return MarkerStyleSpec.forDestination(numIdx).color;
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
                    Flexible(
                      child: _MetricBadge(
                        icon: Icons.schedule_rounded,
                        label: 'Total Waktu',
                        value: widget.durationText,
                        accentColor: const Color(0xFF00AA13),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: const Color(0xFFE5E7EB),
                    ),
                    Flexible(
                      child: _MetricBadge(
                        icon: Icons.straighten_rounded,
                        label: '${widget.stopCount} Tujuan',
                        value: widget.distanceText,
                        accentColor: const Color(0xFF2563EB),
                      ),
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
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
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
      child: text == 'F'
          ? const Icon(Icons.flag_rounded, size: 12, color: Colors.white)
          : Text(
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
    final isFinish = style.badgeText == 'F';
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
      child: isFinish
          ? Icon(Icons.flag_rounded, color: style.textColor, size: 20)
          : Text(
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

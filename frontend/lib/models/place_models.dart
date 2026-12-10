import 'package:latlong2/latlong.dart';

class PlaceModel {
  final String displayName;
  final String shortName;
  final LatLng latLng;
  final String? type;
  final String? icon;

  const PlaceModel({
    required this.displayName,
    required this.shortName,
    required this.latLng,
    this.type,
    this.icon,
  });

  factory PlaceModel.fromJson(Map<String, dynamic> json) {
    final rawDisplay = (json['display_name'] ?? '').toString();
    final rawLat = json['lat'];
    final rawLon = json['lon'];

    final lat = rawLat is num
        ? rawLat.toDouble()
        : double.tryParse(rawLat?.toString() ?? '') ?? 0.0;
    final lon = rawLon is num
        ? rawLon.toDouble()
        : double.tryParse(rawLon?.toString() ?? '') ?? 0.0;

    return PlaceModel(
      displayName: rawDisplay,
      shortName: _extractShortName(rawDisplay),
      latLng: LatLng(lat, lon),
      type: 'osm',
      icon: json['icon'] as String?,
    );
  }

  /// Mapping data destinasi dari API Laravel SmartTrip (MySQL).
  factory PlaceModel.fromLaravelJson(Map<String, dynamic> json) {
    final rawLat = json['lat'] ?? json['latitude'];
    final rawLng = json['lon'] ?? json['longitude'];

    final lat = rawLat is num
        ? rawLat.toDouble()
        : double.tryParse(rawLat?.toString() ?? '') ?? 0.0;
    final lng = rawLng is num
        ? rawLng.toDouble()
        : double.tryParse(rawLng?.toString() ?? '') ?? 0.0;

    final rawName =
        (json['short_name'] ?? json['name'] ?? json['display_name'] ?? '')
            .toString()
            .trim();
    final rawDisplay =
        (json['display_name'] ?? json['address'] ?? rawName).toString().trim();

    final coordFallback =
        '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
    final resolvedDisplay = rawDisplay.isNotEmpty ? rawDisplay : coordFallback;
    final resolvedShort = rawName.isNotEmpty
        ? (rawName.contains(',') ? _extractShortName(rawName) : rawName)
        : _extractShortName(resolvedDisplay);

    final rawType = (json['type'] ?? '').toString().trim().toLowerCase();
    final resolvedType =
        (rawType.isEmpty || rawType == 'osm' || rawType == 'nominatim')
            ? 'smarttrip'
            : rawType;

    return PlaceModel(
      displayName: resolvedDisplay,
      shortName: resolvedShort,
      latLng: LatLng(lat, lng),
      type: resolvedType,
      icon: json['icon'] as String?,
    );
  }

  static String _extractShortName(String displayName) {
    final parts = displayName.split(',');
    return parts.length >= 2
        ? '${parts[0].trim()},${parts[1].trim()}'
        : parts[0].trim();
  }
}
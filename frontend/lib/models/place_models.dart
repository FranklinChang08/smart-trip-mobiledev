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

    // Nama tempat sesuai struktur RAW JSON masing-masing endpoint
    final rawName =
        (json['nama_wisata'] ??
                json['nama_restoran'] ??
                json['nama_penginapan'] ??
                json['name'] ??
                json['short_name'] ??
                '')
            .toString()
            .trim();

    // Alamat detail sesuai struktur RAW JSON masing-masing endpoint
    final rawAddress =
        (json['alamat_detail_wisata'] ??
                json['alamat_detail_restoran'] ??
                json['alamat_detail_penginapan'] ??
                json['alamat'] ??
                json['address'] ??
                json['display_name'] ??
                '')
            .toString()
            .trim();

    // Ambil nama kecamatan sebagai fallback jika alamat detail kosong
    final kecamatan = (json['kecamatan'] is Map)
        ? (json['kecamatan']['nama_kecamatan'] ?? '').toString().trim()
        : (json['nama_kecamatan'] ?? '').toString().trim();

    final resolvedShort = rawName.isNotEmpty
        ? rawName
        : (rawAddress.isNotEmpty ? _extractShortName(rawAddress) : 'Lokasi');

    final resolvedDisplay = rawAddress.isNotEmpty
        ? rawAddress
        : (kecamatan.isNotEmpty ? kecamatan : resolvedShort);

    final rawType = (json['type'] ?? '').toString().trim().toLowerCase();

    return PlaceModel(
      displayName: resolvedDisplay,
      shortName: resolvedShort,
      latLng: LatLng(lat, lng),
      type: rawType.isNotEmpty ? rawType : 'wisata',
      icon: json['icon'] as String?,
    );
  }

  static String _extractShortName(String displayName) {
    final parts = displayName.split(',');
    return parts.length >= 2
        ? '${parts[0].trim()}, ${parts[1].trim()}'
        : parts[0].trim();
  }
}

import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Single stop in an ordered route sequence (start, intermediate, or end).
class SavedRouteStop {
  final String name;
  final LatLng position;
  final int order;
  final bool isStart;
  final bool isEnd;

  const SavedRouteStop({
    required this.name,
    required this.position,
    required this.order,
    this.isStart = false,
    this.isEnd = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'order': order,
        'isStart': isStart,
        'isEnd': isEnd,
      };

  factory SavedRouteStop.fromJson(Map<String, dynamic> map) {
    final lat = (map['latitude'] as num?)?.toDouble() ?? 6.8906;
    final lng = (map['longitude'] as num?)?.toDouble() ?? 79.8890;
    final type = map['type']?.toString();
    return SavedRouteStop(
      name: map['name']?.toString() ?? '',
      position: LatLng(lat, lng),
      order: (map['order'] as num?)?.toInt() ?? 1,
      isStart: map['isStart'] as bool? ?? type == 'start',
      isEnd: map['isEnd'] as bool? ?? type == 'end',
    );
  }
}

/// Saved route data including resolved coordinates, ordered stops, and road polyline.
class SavedRouteData {
  final String startPlace;
  final String endPlace;
  final List<String> intermediateStops;
  final List<SavedRouteStop> orderedStops;
  final LatLng startPosition;
  final LatLng endPosition;
  final List<LatLng> roadPoints;
  final int savedAtMillis;

  const SavedRouteData({
    required this.startPlace,
    required this.endPlace,
    this.intermediateStops = const [],
    this.orderedStops = const [],
    required this.startPosition,
    required this.endPosition,
    required this.roadPoints,
    this.savedAtMillis = 0,
  });

  Map<String, dynamic> toJson() => {
        'startPlace': startPlace,
        'endPlace': endPlace,
        'intermediateStops': intermediateStops,
        'orderedStops': orderedStops.map((s) => s.toJson()).toList(),
        'startLat': startPosition.latitude,
        'startLng': startPosition.longitude,
        'endLat': endPosition.latitude,
        'endLng': endPosition.longitude,
        'roadPoints': roadPoints
            .map((p) => {'lat': p.latitude, 'lng': p.longitude})
            .toList(),
        'savedAtMillis': savedAtMillis,
      };

  static SavedRouteData? fromJson(Map<String, dynamic> map) {
    final startPlace = map['startPlace']?.toString().trim() ?? '';
    final endPlace = map['endPlace']?.toString().trim() ?? '';
    if (startPlace.isEmpty || endPlace.isEmpty) return null;

    final startLat = (map['startLat'] as num?)?.toDouble();
    final startLng = (map['startLng'] as num?)?.toDouble();
    final endLat = (map['endLat'] as num?)?.toDouble();
    final endLng = (map['endLng'] as num?)?.toDouble();
    if (startLat == null ||
        startLng == null ||
        endLat == null ||
        endLng == null) {
      return null;
    }

    final intermediates = <String>[];
    final rawIntermediates = map['intermediateStops'];
    if (rawIntermediates is List) {
      for (final item in rawIntermediates) {
        final text = item?.toString().trim() ?? '';
        if (text.isNotEmpty) intermediates.add(text);
      }
    }

    final orderedStops = <SavedRouteStop>[];
    final rawStops = map['orderedStops'] ?? map['stops'];
    if (rawStops is List) {
      for (final rawStop in rawStops) {
        if (rawStop is Map) {
          final stopMap = rawStop.map((k, v) => MapEntry(k.toString(), v));
          orderedStops.add(SavedRouteStop.fromJson(stopMap));
        }
      }
    }

    final roadPoints = <LatLng>[];
    final rawRoadPoints = map['roadPoints'];
    if (rawRoadPoints is List) {
      for (final rawPoint in rawRoadPoints) {
        if (rawPoint is Map) {
          final lat = (rawPoint['lat'] as num?)?.toDouble();
          final lng = (rawPoint['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            roadPoints.add(LatLng(lat, lng));
          }
        }
      }
    }

    return SavedRouteData(
      startPlace: startPlace,
      endPlace: endPlace,
      intermediateStops: intermediates,
      orderedStops: orderedStops,
      startPosition: LatLng(startLat, startLng),
      endPosition: LatLng(endLat, endLng),
      roadPoints: roadPoints,
      savedAtMillis:
          (map['savedAtMillis'] as num?)?.toInt() ??
          (map['updatedAt'] as num?)?.toInt() ??
          0,
    );
  }
}

/// Resolves, persists, and restores driver-entered Start, intermediate stops,
/// and End places without resetting or re-fetching until explicitly edited.
class RoutePlaceService {
  static final ValueNotifier<SavedRouteData?> savedRouteNotifier =
      ValueNotifier<SavedRouteData?>(null);

  static SavedRouteData? get currentSavedRoute => savedRouteNotifier.value;

  static const String _prefsKeyPrefix = 'saved_route_v1_';
  static Future<SavedRouteData?>? _inFlightLoad;

  static const Map<String, LatLng> _knownSriLankaPlaces = {
    'nawala': LatLng(6.8906, 79.8890),
    'nawala junction': LatLng(6.8906, 79.8890),
    'lake road': LatLng(6.8906, 79.8890),
    'nugegoda': LatLng(6.8649, 79.8997),
    'nugegoda junction': LatLng(6.8745, 79.8920),
    'open university': LatLng(6.8860, 79.8885),
    'kirulapone': LatLng(6.8722, 79.8850),
    'havelock town': LatLng(6.8770, 79.8780),
    'thimbirigasyaya': LatLng(6.8850, 79.8710),
    'royal college': LatLng(6.9044, 79.8622),
    'colombo central college': LatLng(6.9030, 79.8615),
    'colombo': LatLng(6.9271, 79.8612),
    'fort': LatLng(6.9344, 79.8428),
    'rajagiriya': LatLng(6.9087, 79.8965),
    'battaramulla': LatLng(6.8979, 79.9182),
    'kotte': LatLng(6.8883, 79.9088),
    'maharagama': LatLng(6.8480, 79.9265),
    'dehiwala': LatLng(6.8511, 79.8659),
    'mount lavinia': LatLng(6.8300, 79.8630),
    'wellawatte': LatLng(6.8732, 79.8606),
    'bambalapitiya': LatLng(6.8935, 79.8555),
    'kollupitiya': LatLng(6.9114, 79.8501),
    'borella': LatLng(6.9150, 79.8780),
    'maradana': LatLng(6.9293, 79.8659),
    'ananda college': LatLng(6.9298, 79.8705),
    'nalanda college': LatLng(6.9320, 79.8730),
    'visakha vidyalaya': LatLng(6.8942, 79.8576),
    'kandy': LatLng(7.2906, 80.6337),
    'gampaha': LatLng(7.0873, 79.9990),
    'kelaniya': LatLng(6.9553, 79.9220),
    'wattala': LatLng(6.9896, 79.8919),
    'kadawatha': LatLng(7.0017, 79.9522),
    'negombo': LatLng(7.2008, 79.8737),
    'galle': LatLng(6.0535, 80.2210),
    'malabe': LatLng(6.9061, 79.9696),
    'kaduwela': LatLng(6.9333, 79.9833),
    'homagama': LatLng(6.8440, 80.0024),
    'moratuwa': LatLng(6.7730, 79.8816),
    'panadura': LatLng(6.7132, 79.9026),
    'kurunegala': LatLng(7.4863, 80.3623),
  };

  /// Resolve a place name locally first, then via OpenStreetMap Nominatim.
  static Future<LatLng> resolvePlaceCoordinates(
    String placeName, {
    LatLng fallback = const LatLng(6.8906, 79.8890),
  }) async {
    final trimmed = placeName.trim();
    if (trimmed.isEmpty) return fallback;

    final lower = trimmed.toLowerCase();
    for (final entry in _knownSriLankaPlaces.entries) {
      if (lower == entry.key || lower.contains(entry.key)) {
        return entry.value;
      }
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': '$trimmed, Sri Lanka',
        'format': 'json',
        'limit': '1',
      });
      final response = await http
          .get(uri, headers: {'User-Agent': 'SafeRouteDriverApp/1.0'})
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List && decoded.isNotEmpty) {
          final first = decoded.first;
          if (first is Map) {
            final lat = double.tryParse(first['lat']?.toString() ?? '');
            final lon = double.tryParse(first['lon']?.toString() ?? '');
            if (lat != null && lon != null) {
              return LatLng(lat, lon);
            }
          }
        }
      }
    } catch (_) {
      // Fall back below
    }

    return fallback;
  }

  /// Fetch real road geometry between start and end coordinates using OSRM.
  static Future<List<LatLng>> fetchRoadRoute({
    required LatLng start,
    required LatLng end,
  }) {
    return fetchMultiStopRoadRoute([start, end]);
  }

  /// Fetch real road geometry passing through all ordered waypoints via OSRM.
  static Future<List<LatLng>> fetchMultiStopRoadRoute(
    List<LatLng> waypoints,
  ) async {
    if (waypoints.length < 2) return List<LatLng>.from(waypoints);

    final coordParam = waypoints
        .map((pt) => '${pt.longitude},${pt.latitude}')
        .join(';');
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$coordParam'
      '?overview=full&geometries=geojson',
    );

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final routes = data['routes'] as List?;
        if (routes != null && routes.isNotEmpty) {
          final geometry = routes.first['geometry'] as Map<String, dynamic>?;
          final coordinates = geometry?['coordinates'] as List?;
          if (coordinates != null && coordinates.isNotEmpty) {
            final points = <LatLng>[];
            for (final coord in coordinates) {
              if (coord is List && coord.length >= 2) {
                final lng = (coord[0] as num).toDouble();
                final lat = (coord[1] as num).toDouble();
                points.add(LatLng(lat, lng));
              }
            }
            if (points.length >= 2) return points;
          }
        }
      }
    } catch (_) {}

    return List<LatLng>.from(waypoints);
  }

  static Future<void> _writeLocalCache(
    String tripId,
    SavedRouteData data,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefsKeyPrefix$tripId',
        jsonEncode(data.toJson()),
      );
    } catch (_) {}
  }

  static Future<SavedRouteData?> _readLocalCache(String tripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefsKeyPrefix$tripId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SavedRouteData.fromJson(decoded);
      }
      if (decoded is Map) {
        return SavedRouteData.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {}
    return null;
  }

  /// Resolve start, intermediate stops, and end places, fetch full road path,
  /// persist locally + in Firebase RTDB, and notify UI listeners.
  static Future<SavedRouteData> saveRoute({
    required String tripId,
    required String startPlace,
    required String endPlace,
    List<String> intermediateStops = const [],
  }) async {
    final cleanStart = startPlace.trim();
    final cleanEnd = endPlace.trim();
    final cleanIntermediates = intermediateStops
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final startPos = await resolvePlaceCoordinates(
      cleanStart,
      fallback: const LatLng(6.8906, 79.8890),
    );
    final endPos = await resolvePlaceCoordinates(
      cleanEnd,
      fallback: const LatLng(6.9044, 79.8622),
    );

    final orderedStops = <SavedRouteStop>[
      SavedRouteStop(
        name: cleanStart,
        position: startPos,
        order: 1,
        isStart: true,
      ),
    ];

    for (var i = 0; i < cleanIntermediates.length; i++) {
      final stopName = cleanIntermediates[i];
      final stopPos = await resolvePlaceCoordinates(
        stopName,
        fallback: LatLng(
          startPos.latitude +
              ((endPos.latitude - startPos.latitude) *
                  ((i + 1) / (cleanIntermediates.length + 1))),
          startPos.longitude +
              ((endPos.longitude - startPos.longitude) *
                  ((i + 1) / (cleanIntermediates.length + 1))),
        ),
      );
      orderedStops.add(
        SavedRouteStop(
          name: stopName,
          position: stopPos,
          order: i + 2,
        ),
      );
    }

    orderedStops.add(
      SavedRouteStop(
        name: cleanEnd,
        position: endPos,
        order: cleanIntermediates.length + 2,
        isEnd: true,
      ),
    );

    final waypoints = orderedStops.map((s) => s.position).toList();
    final roadPoints = await fetchMultiStopRoadRoute(waypoints);
    final savedAt = DateTime.now().millisecondsSinceEpoch;

    final saved = SavedRouteData(
      startPlace: cleanStart,
      endPlace: cleanEnd,
      intermediateStops: cleanIntermediates,
      orderedStops: orderedStops,
      startPosition: startPos,
      endPosition: endPos,
      roadPoints: roadPoints,
      savedAtMillis: savedAt,
    );
    savedRouteNotifier.value = saved;
    await _writeLocalCache(tripId, saved);

    try {
      final stopMaps = orderedStops
          .map(
            (s) => {
              'order': s.order,
              'name': s.name,
              'latitude': s.position.latitude,
              'longitude': s.position.longitude,
              'type': s.isStart
                  ? 'start'
                  : s.isEnd
                      ? 'end'
                      : 'stop',
            },
          )
          .toList();

      await FirebaseDatabase.instance.ref('liveTrips/$tripId/routeInfo').set({
        'startPlace': cleanStart,
        'endPlace': cleanEnd,
        'intermediateStops': cleanIntermediates,
        'startLat': startPos.latitude,
        'startLng': startPos.longitude,
        'endLat': endPos.latitude,
        'endLng': endPos.longitude,
        'stops': stopMaps,
        'roadPoints': roadPoints
            .map((p) => {'lat': p.latitude, 'lng': p.longitude})
            .toList(),
        'updatedAt': savedAt,
      });
      await FirebaseDatabase.instance
          .ref('liveTrips/$tripId/stops')
          .set(stopMaps);
    } catch (_) {
      // Keep saved route locally even if temporarily offline
    }

    return saved;
  }

  /// Restore the last saved route read-only (in-memory -> local cache -> Firebase RTDB).
  /// Never overwrites or re-saves the stored route.
  static Future<SavedRouteData?> loadSavedRoute(String tripId) {
    final existing = savedRouteNotifier.value;
    if (existing != null) return Future.value(existing);

    return _inFlightLoad ??= _performLoadSavedRoute(tripId).whenComplete(() {
      _inFlightLoad = null;
    });
  }

  static Future<SavedRouteData?> _performLoadSavedRoute(String tripId) async {
    // 1. Local cache first (instant, works offline, never resets)
    final local = await _readLocalCache(tripId);
    if (local != null) {
      savedRouteNotifier.value = local;
      return local;
    }

    // 2. Fallback read-only from Firebase RTDB if local cache was empty
    try {
      final snapshot = await FirebaseDatabase.instance
          .ref('liveTrips/$tripId/routeInfo')
          .get();
      final value = snapshot.value;
      if (value is! Map) return null;

      final map = value.map((k, v) => MapEntry(k.toString(), v));
      var restored = SavedRouteData.fromJson(map);
      if (restored == null) return null;

      // Ensure orderedStops and roadPoints exist if an older save lacked them
      var stops = restored.orderedStops;
      if (stops.isEmpty) {
        stops = [
          SavedRouteStop(
            name: restored.startPlace,
            position: restored.startPosition,
            order: 1,
            isStart: true,
          ),
          SavedRouteStop(
            name: restored.endPlace,
            position: restored.endPosition,
            order: 2,
            isEnd: true,
          ),
        ];
      }

      var roadPoints = restored.roadPoints;
      if (roadPoints.length < 2) {
        roadPoints = await fetchMultiStopRoadRoute(
          stops.map((s) => s.position).toList(),
        );
      }

      restored = SavedRouteData(
        startPlace: restored.startPlace,
        endPlace: restored.endPlace,
        intermediateStops: restored.intermediateStops,
        orderedStops: stops,
        startPosition: restored.startPosition,
        endPosition: restored.endPosition,
        roadPoints: roadPoints,
        savedAtMillis: restored.savedAtMillis,
      );

      savedRouteNotifier.value = restored;
      await _writeLocalCache(tripId, restored);
      return restored;
    } catch (_) {
      return null;
    }
  }
}

import 'package:firebase_database/firebase_database.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/bus_location.dart';
import '../models/trip_event.dart';

class BusTrackingService {
  final FirebaseDatabase _database;

  BusTrackingService({FirebaseDatabase? database})
    : _database = database ?? FirebaseDatabase.instance;

  /// Listen to real-time location stream for a given trip
  Stream<BusLocation?> watchLocation(String tripId) {
    final ref = _database.ref('liveTrips/$tripId/location');

    return ref.onValue.map((event) {
      final value = event.snapshot.value;
      if (value == null) return null;
      if (value is! Map) {
        throw const FormatException('Live bus location is not an object.');
      }

      final location = BusLocation.fromMap(value);
      if (!location.isValid) {
        throw const FormatException(
          'Live bus location has invalid coordinates.',
        );
      }
      return location;
    });
  }

  /// Listen to the driver's live travelled route path for a given trip
  Stream<List<LatLng>> watchLivePath(String tripId) {
    final ref = _database.ref('liveTrips/$tripId/path');

    return ref.onValue.map((event) {
      final value = event.snapshot.value;
      if (value == null || value is! Map) return const <LatLng>[];

      final entries = <({int updatedAt, LatLng point})>[];
      for (final raw in value.values) {
        if (raw is! Map) continue;
        final lat = (raw['latitude'] as num?)?.toDouble();
        final lng = (raw['longitude'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;

        final updatedAt = (raw['updatedAt'] as num?)?.toInt() ?? 0;
        entries.add((updatedAt: updatedAt, point: LatLng(lat, lng)));
      }

      entries.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
      return entries.map((e) => e.point).toList();
    });
  }

  /// Listen to real-time trip events (started, near house, boarded, ended)
  Stream<List<TripEvent>> watchTripEvents(String tripId) {
    final ref = _database.ref('liveTrips/$tripId/events');

    return ref.onValue.map((event) {
      final value = event.snapshot.value;
      if (value == null) return const <TripEvent>[];

      final rawItems = <Map<String, dynamic>>[];
      if (value is Map) {
        for (final entry in value.entries) {
          final item = entry.value;
          if (item is Map) {
            final map = Map<String, dynamic>.from(
              item.map((k, v) => MapEntry(k.toString(), v)),
            );
            map.putIfAbsent('id', () => entry.key.toString());
            rawItems.add(map);
          }
        }
      } else if (value is List) {
        for (final item in value) {
          if (item is Map) {
            rawItems.add(
              Map<String, dynamic>.from(
                item.map((k, v) => MapEntry(k.toString(), v)),
              ),
            );
          }
        }
      }

      final events = rawItems.map(TripEvent.fromMap).toList()
        ..sort((left, right) {
          final leftTime = left.timestamp;
          final rightTime = right.timestamp;
          if (leftTime == null) return 1;
          if (rightTime == null) return -1;
          return rightTime.compareTo(leftTime);
        });
      return events;
    });
  }

  /// Listen to trip active status
  Stream<bool?> watchTripStatus(String tripId) {
    final ref = _database.ref('liveTrips/$tripId/active');
    return ref.onValue.map((event) {
      final val = event.snapshot.value;
      return val is bool ? val : null;
    });
  }
}

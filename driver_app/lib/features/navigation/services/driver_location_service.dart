import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../models/bus_location.dart';

class DriverLocationService {
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _simulationTimer;
  bool _isBroadcasting = false;
  double? _lastPathLat;
  double? _lastPathLng;

  bool get isBroadcasting => _isBroadcasting;

  static const double _minPathDistanceMeters = 5.0;

  // Fallback Route 08 Waypoints (Nawala -> Nugegoda -> Havelock -> Royal College)
  static const List<Map<String, double>> route08Waypoints = [
    {'lat': 6.8906, 'lng': 79.8890, 'heading': 180.0, 'speed': 7.5}, // Nawala Junction
    {'lat': 6.8860, 'lng': 79.8885, 'heading': 190.0, 'speed': 8.2}, // Open University Stop
    {'lat': 6.8812, 'lng': 79.8880, 'heading': 185.0, 'speed': 9.0}, // Nugegoda Flyover approach
    {'lat': 6.8745, 'lng': 79.8920, 'heading': 260.0, 'speed': 6.5}, // Pagoda Road Stop
    {'lat': 6.8722, 'lng': 79.8850, 'heading': 300.0, 'speed': 8.8}, // High Level Road Kirulapone
    {'lat': 6.8770, 'lng': 79.8780, 'heading': 330.0, 'speed': 9.5}, // Havelock Road
    {'lat': 6.8850, 'lng': 79.8710, 'heading': 345.0, 'speed': 8.5}, // Thimbirigasyaya
    {'lat': 6.8950, 'lng': 79.8660, 'heading': 350.0, 'speed': 7.8}, // Reid Avenue / Colombo 07
    {'lat': 6.9030, 'lng': 79.8615, 'heading': 355.0, 'speed': 5.0}, // Royal College Gate
  ];

  /// Verify device GPS is enabled and location permission is granted.
  /// Returns null when ready, or a human-readable error message.
  Future<String?> ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return 'GPS is turned off on your phone. Please enable Location services.';
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      return 'Location permission denied. Allow Location access to broadcast live GPS.';
    }

    if (permission == LocationPermission.deniedForever) {
      return 'Location permission permanently denied. Enable it in App Settings.';
    }

    return null;
  }

  LocationSettings _buildLocationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 3),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5,
    );
  }

  BusLocation _positionToBusLocation(Position position) {
    return BusLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      heading: position.heading >= 0 ? position.heading : null,
      speedMps: position.speed >= 0 ? position.speed : null,
      accuracyM: position.accuracy >= 0 ? position.accuracy : null,
      updatedAt: DateTime.now(),
    );
  }

  bool _shouldAppendToPath(double latitude, double longitude) {
    if (_lastPathLat == null || _lastPathLng == null) return true;
    final movedMeters = Geolocator.distanceBetween(
      _lastPathLat!,
      _lastPathLng!,
      latitude,
      longitude,
    );
    return movedMeters >= _minPathDistanceMeters;
  }

  /// Emit a trip lifecycle event to Firebase Realtime Database for parent notifications
  Future<void> emitTripEvent({
    required String tripId,
    required String type,
    required String title,
    required String description,
    String? studentName,
  }) async {
    try {
      final eventRef = _database.ref('liveTrips/$tripId/events').push();
      await eventRef.set({
        'id': eventRef.key ?? 'evt_${DateTime.now().millisecondsSinceEpoch}',
        'type': type,
        'title': title,
        'description': description,
        if (studentName != null && studentName.trim().isNotEmpty)
          'studentName': studentName.trim(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  /// Notify parent when bus arrives near the house / pickup stop
  Future<void> notifyNearHouse({
    required String tripId,
    required String stopName,
  }) {
    return emitTripEvent(
      tripId: tripId,
      type: 'BUS_ARRIVING_NEAR_HOUSE',
      title: 'Bus Arriving Near House',
      description: 'School bus has arrived near $stopName.',
    );
  }

  /// Notify parent when driver picks up a student
  Future<void> notifyStudentPickedUp({
    required String tripId,
    required String studentName,
    String? stopName,
  }) {
    final locationSuffix =
        stopName != null && stopName.trim().isNotEmpty ? ' at $stopName' : '';
    return emitTripEvent(
      tripId: tripId,
      type: 'CHILD_BOARDED',
      title: 'Student Picked Up',
      description: '$studentName has been picked up$locationSuffix.',
      studentName: studentName,
    );
  }

  /// Broadcast live location (and append to live path) in Realtime Database
  Future<void> broadcastLocation({
    required String tripId,
    required double latitude,
    required double longitude,
    double? heading,
    double? speedMps,
    double? accuracyM,
  }) async {
    final location = BusLocation(
      latitude: latitude,
      longitude: longitude,
      heading: heading,
      speedMps: speedMps,
      accuracyM: accuracyM ?? 5.0,
      updatedAt: DateTime.now(),
    );

    try {
      // 1. Update Firebase Realtime Database (listened to by parent app)
      await _database.ref('liveTrips/$tripId/location').set(location.toMap());
      await _database.ref('liveTrips/$tripId/active').set(true);

      // 2. Append point to live path when moved at least 5m (or first point)
      if (_shouldAppendToPath(latitude, longitude)) {
        _lastPathLat = latitude;
        _lastPathLng = longitude;
        await _database.ref('liveTrips/$tripId/path').push().set({
          'latitude': latitude,
          'longitude': longitude,
          'updatedAt': location.updatedAt.millisecondsSinceEpoch,
        });
      }

      // 3. Mirror to Firestore for historical journey & admin monitoring
      await _firestore.collection('trips').doc(tripId).set({
        'currentLocation': {
          'latitude': latitude,
          'longitude': longitude,
          'heading': heading ?? 0.0,
          'speed': speedMps ?? 0.0,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        'status': 'in_progress',
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Retain offline tolerance
    }
  }

  /// Start streaming real phone GPS coordinates to Firebase
  Future<void> startLocationBroadcast({
    required String tripId,
    String? driverName,
    String? startPlace,
    String? endPlace,
    Function(BusLocation)? onLocationUpdated,
    Function(String message)? onError,
    bool clearExistingPath = true,
  }) async {
    if (_isBroadcasting) return;

    final permissionError = await ensureLocationReady();
    if (permissionError != null) {
      onError?.call(permissionError);
      return;
    }

    _isBroadcasting = true;

    try {
      final hasRoutePlaces =
          (startPlace?.trim().isNotEmpty == true) ||
          (endPlace?.trim().isNotEmpty == true);
      if (hasRoutePlaces) {
        await _database.ref('liveTrips/$tripId/routeInfo').set({
          if (startPlace != null && startPlace.trim().isNotEmpty)
            'startPlace': startPlace.trim(),
          if (endPlace != null && endPlace.trim().isNotEmpty)
            'endPlace': endPlace.trim(),
          'updatedAt': DateTime.now().millisecondsSinceEpoch,
        });
      }

      if (clearExistingPath) {
        _lastPathLat = null;
        _lastPathLng = null;
        await _database.ref('liveTrips/$tripId/path').remove();
        final name =
            driverName != null && driverName.trim().isNotEmpty ? driverName.trim() : 'Driver';
        final routeSummary = (startPlace?.trim().isNotEmpty == true &&
                endPlace?.trim().isNotEmpty == true)
            ? ' (${startPlace!.trim()} → ${endPlace!.trim()})'
            : '';
        await emitTripEvent(
          tripId: tripId,
          type: 'TRIP_STARTED',
          title: 'Route Started',
          description: '$name started the school bus route$routeSummary.',
        );
      }
      await _database.ref('liveTrips/$tripId/active').set(true);
    } catch (_) {}

    // Emit an immediate initial fix if available so parent sees marker right away
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && _isBroadcasting) {
        final loc = _positionToBusLocation(lastKnown);
        await broadcastLocation(
          tripId: tripId,
          latitude: loc.latitude,
          longitude: loc.longitude,
          heading: loc.heading,
          speedMps: loc.speedMps,
          accuracyM: loc.accuracyM,
        );
        onLocationUpdated?.call(loc);
      }
    } catch (_) {}

    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        ),
      );
      if (_isBroadcasting) {
        final loc = _positionToBusLocation(current);
        await broadcastLocation(
          tripId: tripId,
          latitude: loc.latitude,
          longitude: loc.longitude,
          heading: loc.heading,
          speedMps: loc.speedMps,
          accuracyM: loc.accuracyM,
        );
        onLocationUpdated?.call(loc);
      }
    } catch (_) {
      // Position stream below will continue trying for a fresh GPS lock
    }

    await _positionSubscription?.cancel();
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: _buildLocationSettings(),
    ).listen(
      (position) {
        if (!_isBroadcasting) return;
        final loc = _positionToBusLocation(position);
        broadcastLocation(
          tripId: tripId,
          latitude: loc.latitude,
          longitude: loc.longitude,
          heading: loc.heading,
          speedMps: loc.speedMps,
          accuracyM: loc.accuracyM,
        );
        onLocationUpdated?.call(loc);
      },
      onError: (Object error) {
        _isBroadcasting = false;
        onError?.call('GPS stream error: $error');
      },
    );
  }

  /// Pause live GPS streaming without clearing the active trip path
  Future<void> pauseLocationBroadcast() async {
    _isBroadcasting = false;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _simulationTimer?.cancel();
    _simulationTimer = null;
  }

  /// Stop broadcasting when trip ends
  Future<void> stopLocationBroadcast(
    String tripId, {
    String? driverName,
    String? startPlace,
    String? endPlace,
  }) async {
    await pauseLocationBroadcast();
    _lastPathLat = null;
    _lastPathLng = null;

    try {
      await _database.ref('liveTrips/$tripId/active').set(false);
      final name =
          driverName != null && driverName.trim().isNotEmpty ? driverName.trim() : 'Driver';
      final routeSummary = (startPlace?.trim().isNotEmpty == true &&
              endPlace?.trim().isNotEmpty == true)
          ? ' (${startPlace!.trim()} → ${endPlace!.trim()})'
          : '';
      await emitTripEvent(
        tripId: tripId,
        type: 'TRIP_ENDED',
        title: 'Route Ended',
        description: '$name ended the school bus route$routeSummary safely.',
      );
      await _firestore.collection('trips').doc(tripId).set({
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  void dispose() {
    _isBroadcasting = false;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _simulationTimer?.cancel();
    _simulationTimer = null;
  }
}


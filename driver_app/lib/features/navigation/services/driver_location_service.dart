import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../models/bus_location.dart';

class DriverLocationService {
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Timer? _simulationTimer;
  StreamSubscription<Position>? _positionSubscription;
  int _waypointIndex = 0;
  bool _isBroadcasting = false;
  bool _isUsingRealGps = false;

  bool get isBroadcasting => _isBroadcasting;
  bool get isUsingRealGps => _isUsingRealGps;

  // Fallback Route Waypoints (Nawala -> Nugegoda -> Havelock -> Royal College)
  static const List<Map<String, double>> route08Waypoints = [
    {'lat': 6.8906, 'lng': 79.8890, 'heading': 180.0, 'speed': 7.5},
    {'lat': 6.8860, 'lng': 79.8885, 'heading': 190.0, 'speed': 8.2},
    {'lat': 6.8812, 'lng': 79.8880, 'heading': 185.0, 'speed': 9.0},
    {'lat': 6.8745, 'lng': 79.8920, 'heading': 260.0, 'speed': 6.5},
    {'lat': 6.8722, 'lng': 79.8850, 'heading': 300.0, 'speed': 8.8},
    {'lat': 6.8770, 'lng': 79.8780, 'heading': 330.0, 'speed': 9.5},
    {'lat': 6.8850, 'lng': 79.8710, 'heading': 345.0, 'speed': 8.5},
    {'lat': 6.8950, 'lng': 79.8660, 'heading': 350.0, 'speed': 7.8},
    {'lat': 6.9030, 'lng': 79.8615, 'heading': 355.0, 'speed': 5.0},
  ];

  /// Verify location service and runtime permissions
  Future<bool> ensureLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  /// Fetch current device GPS coordinate once (returns null if unavailable)
  Future<BusLocation?> getCurrentGpsLocation() async {
    try {
      final hasPermission = await ensureLocationPermission();
      if (!hasPermission) return null;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return BusLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
        heading: pos.heading >= 0 ? pos.heading : 0.0,
        speedMps: pos.speed >= 0 ? pos.speed : 0.0,
        accuracyM: pos.accuracy,
        updatedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Broadcast live location to Realtime Database & Firestore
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

    final driverUid = _auth.currentUser?.uid;

    try {
      // 1. Update Firebase Realtime Database (listened to by parent app)
      await _database.ref('liveTrips/$tripId').update({
        'location': location.toMap(),
        'active': true,
        'driverId': ?driverUid,
      });

      // 2. Mirror to Firestore for historical journey & admin monitoring
      await _firestore.collection('trips').doc(tripId).set({
        'driverId': ?driverUid,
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

  /// Start live GPS broadcasting (falls back to waypoint stream if GPS unavailable)
  Future<void> startLocationBroadcast({
    required String tripId,
    Function(BusLocation)? onLocationUpdated,
  }) async {
    if (_isBroadcasting) return;
    _isBroadcasting = true;

    final driverUid = _auth.currentUser?.uid;
    try {
      await _database.ref('liveTrips/$tripId').update({
        'active': true,
        'driverId': ?driverUid,
      });
    } catch (_) {}

    final hasGps = await ensureLocationPermission();
    if (!_isBroadcasting) return;

    if (hasGps) {
      _isUsingRealGps = true;

      // Push initial fix immediately
      final initialFix = await getCurrentGpsLocation();
      if (initialFix != null && _isBroadcasting) {
        await broadcastLocation(
          tripId: tripId,
          latitude: initialFix.latitude,
          longitude: initialFix.longitude,
          heading: initialFix.heading,
          speedMps: initialFix.speedMps,
          accuracyM: initialFix.accuracyM,
        );
        onLocationUpdated?.call(initialFix);
      }

      // Listen to continuous device GPS movements (every >=10m)
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(
        (pos) {
          if (!_isBroadcasting) return;
          final location = BusLocation(
            latitude: pos.latitude,
            longitude: pos.longitude,
            heading: pos.heading >= 0 ? pos.heading : 0.0,
            speedMps: pos.speed >= 0 ? pos.speed : 0.0,
            accuracyM: pos.accuracy,
            updatedAt: DateTime.now(),
          );
          broadcastLocation(
            tripId: tripId,
            latitude: location.latitude,
            longitude: location.longitude,
            heading: location.heading,
            speedMps: location.speedMps,
            accuracyM: location.accuracyM,
          );
          onLocationUpdated?.call(location);
        },
        onError: (_) {
          if (_isBroadcasting && _simulationTimer == null) {
            _isUsingRealGps = false;
            _startSimulatedFallback(tripId, onLocationUpdated);
          }
        },
      );
      return;
    }

    // Fallback when GPS permission is denied or device GPS is off
    _isUsingRealGps = false;
    _startSimulatedFallback(tripId, onLocationUpdated);
  }

  void _startSimulatedFallback(
    String tripId,
    Function(BusLocation)? onLocationUpdated,
  ) {
    _simulationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_isBroadcasting) return;

      final current = route08Waypoints[_waypointIndex];
      final location = BusLocation(
        latitude: current['lat']!,
        longitude: current['lng']!,
        heading: current['heading'],
        speedMps: current['speed'],
        accuracyM: 4.5,
        updatedAt: DateTime.now(),
      );

      broadcastLocation(
        tripId: tripId,
        latitude: location.latitude,
        longitude: location.longitude,
        heading: location.heading,
        speedMps: location.speedMps,
      );

      onLocationUpdated?.call(location);
      _waypointIndex = (_waypointIndex + 1) % route08Waypoints.length;
    });
  }

  /// Stop broadcasting when trip ends
  Future<void> stopLocationBroadcast(String tripId) async {
    _isBroadcasting = false;
    _isUsingRealGps = false;
    _simulationTimer?.cancel();
    _simulationTimer = null;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _waypointIndex = 0;

    try {
      await _database.ref('liveTrips/$tripId/active').set(false);
      await _firestore.collection('trips').doc(tripId).set({
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  void dispose() {
    _isBroadcasting = false;
    _simulationTimer?.cancel();
    _positionSubscription?.cancel();
  }
}

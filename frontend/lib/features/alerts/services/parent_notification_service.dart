import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../children/models/child_model.dart';
import '../../children/services/children_service.dart';
import '../../tracking/models/bus_location.dart';
import '../../tracking/models/trip_event.dart';
import '../../tracking/services/bus_tracking_service.dart';
import '../../tracking/services/route_generator_service.dart';
import '../../tracking/services/trip_id_for_child.dart';

/// Listens to live Firebase Realtime Database events and bus proximity for the
/// parent's linked children, and triggers Android/system + in-app notifications.
class ParentNotificationService {
  ParentNotificationService._();

  static final ParentNotificationService instance =
      ParentNotificationService._();

  static const String _channelId = 'saferoute_trip_alerts';
  static const String _channelName = 'SafeRoute Trip Alerts';
  static const String _channelDescription =
      'Notifications when the bus starts, nears your house, picks up your child, or ends the route.';
  static const double _nearHouseRadiusMeters = 300.0;
  static const double _resetProximityRadiusMeters = 600.0;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<TripEvent> _newEventController =
      StreamController<TripEvent>.broadcast();

  ChildrenService? _childrenService;
  BusTrackingService? _trackingService;

  StreamSubscription<List<ChildModel>>? _childrenSubscription;
  final Map<String, StreamSubscription<List<TripEvent>>> _eventSubscriptions =
      {};
  final Map<String, StreamSubscription<BusLocation?>> _locationSubscriptions =
      {};
  final Map<String, StreamSubscription<bool?>> _statusSubscriptions = {};

  final Map<String, Set<String>> _seenEventIdsByTrip = {};
  final Set<String> _initializedTrips = {};
  final Map<String, bool> _tripActiveByTrip = {};
  final Set<String> _nearHouseNotifiedChildIds = {};
  final Map<String, List<ChildModel>> _childrenByTrip = {};

  bool _isStarted = false;
  bool _notificationsInitialized = false;
  int _nextNotificationId = 1000;

  Stream<TripEvent> get onNewEvent => _newEventController.stream;

  Future<void> start() async {
    if (_isStarted) return;
    _isStarted = true;

    await _initializeLocalNotifications();

    _childrenService ??= ChildrenService();
    _trackingService ??= BusTrackingService();

    _childrenSubscription = _childrenService!.getChildrenStream().listen(
      _onChildrenUpdated,
      onError: (Object error) {
        debugPrint('[ParentNotificationService] Children stream error: $error');
      },
    );
  }

  Future<void> _initializeLocalNotifications() async {
    if (_notificationsInitialized || kIsWeb) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _notifications.initialize(initSettings);
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDescription,
            importance: Importance.high,
          ),
        );
      }
      _notificationsInitialized = true;
    } catch (error) {
      debugPrint('[ParentNotificationService] Notification init error: $error');
    }
  }

  void _onChildrenUpdated(List<ChildModel> children) {
    final grouped = <String, List<ChildModel>>{};
    for (final child in children) {
      final tripId = tripIdForChild(child);
      if (tripId == null || tripId.isEmpty) continue;
      grouped.putIfAbsent(tripId, () => []).add(child);
    }

    _childrenByTrip
      ..clear()
      ..addAll(grouped);

    final activeTripIds = grouped.keys.toSet();
    final existingTripIds = _eventSubscriptions.keys.toList();
    for (final tripId in existingTripIds) {
      if (!activeTripIds.contains(tripId)) {
        _unsubscribeFromTrip(tripId);
      }
    }

    for (final tripId in activeTripIds) {
      if (!_eventSubscriptions.containsKey(tripId)) {
        _subscribeToTrip(tripId);
      }
    }
  }

  void _subscribeToTrip(String tripId) {
    final tracking = _trackingService!;

    _statusSubscriptions[tripId] = tracking
        .watchTripStatus(tripId)
        .listen(
          (isActive) {
            if (isActive == null) return;
            final previous = _tripActiveByTrip[tripId];
            _tripActiveByTrip[tripId] = isActive;
            if (!isActive || (previous == false && isActive)) {
              _resetNearHouseForTrip(tripId);
            }
          },
          onError: (_) {},
        );

    _eventSubscriptions[tripId] = tracking
        .watchTripEvents(tripId)
        .listen(
          (events) => _handleTripEvents(tripId, events),
          onError: (Object error) {
            debugPrint(
              '[ParentNotificationService] Event stream error ($tripId): $error',
            );
          },
        );

    _locationSubscriptions[tripId] = tracking
        .watchLocation(tripId)
        .listen(
          (location) {
            if (location != null) {
              _checkHouseProximity(tripId, location);
            }
          },
          onError: (_) {},
        );
  }

  void _unsubscribeFromTrip(String tripId) {
    _eventSubscriptions.remove(tripId)?.cancel();
    _locationSubscriptions.remove(tripId)?.cancel();
    _statusSubscriptions.remove(tripId)?.cancel();
    _seenEventIdsByTrip.remove(tripId);
    _initializedTrips.remove(tripId);
    _tripActiveByTrip.remove(tripId);
    _resetNearHouseForTrip(tripId);
  }

  void _resetNearHouseForTrip(String tripId) {
    final children = _childrenByTrip[tripId] ?? const [];
    for (final child in children) {
      _nearHouseNotifiedChildIds.remove(child.id);
    }
  }

  void _handleTripEvents(String tripId, List<TripEvent> events) {
    final seen = _seenEventIdsByTrip.putIfAbsent(tripId, () => <String>{});
    final isInitialSnapshot = !_initializedTrips.contains(tripId);
    _initializedTrips.add(tripId);

    final now = DateTime.now();

    // Process oldest -> newest so notifications arrive in chronological order
    final chronological = events.reversed.toList();
    for (final event in chronological) {
      final eventKey = event.id.isNotEmpty
          ? event.id
          : '${event.type}_${event.timestamp?.millisecondsSinceEpoch ?? event.title}';
      if (!seen.add(eventKey)) continue;

      final isRecent =
          event.timestamp != null &&
          now.difference(event.timestamp!).inSeconds.abs() <= 60;

      if (isInitialSnapshot && !isRecent) {
        continue;
      }

      if (event.type == 'TRIP_STARTED' || event.type == 'TRIP_ENDED') {
        _resetNearHouseForTrip(tripId);
      }

      final notification = _formatEventNotification(tripId, event);
      _emitNotification(
        TripEvent(
          id: eventKey,
          type: event.type,
          title: notification.title,
          description: notification.body,
          timestamp: event.timestamp ?? now,
        ),
      );
    }
  }

  void _checkHouseProximity(String tripId, BusLocation location) {
    if (_tripActiveByTrip[tripId] == false) return;

    final age = DateTime.now().difference(location.updatedAt);
    if (age.inMinutes > 2) return;

    final busPos = LatLng(location.latitude, location.longitude);
    final children = _childrenByTrip[tripId] ?? const [];

    for (final child in children) {
      if (child.pickupLocation.trim().isEmpty) continue;
      final pickupPos = RouteGeneratorService.geocodePlace(
        child.pickupLocation,
      );
      final meters = distanceBetweenMeters(busPos, pickupPos);

      if (meters <= _nearHouseRadiusMeters) {
        if (_nearHouseNotifiedChildIds.add(child.id)) {
          _emitNotification(
            TripEvent(
              id: 'near_${child.id}_${DateTime.now().millisecondsSinceEpoch}',
              type: 'BUS_ARRIVING_NEAR_HOUSE',
              title: 'Bus Arriving Near House',
              description:
                  '${child.name}\'s school bus is ~${meters.round()}m from ${child.pickupLocation}.',
              timestamp: DateTime.now(),
            ),
          );
        }
      } else if (meters >= _resetProximityRadiusMeters) {
        _nearHouseNotifiedChildIds.remove(child.id);
      }
    }
  }

  ({String title, String body}) _formatEventNotification(
    String tripId,
    TripEvent event,
  ) {
    final children = _childrenByTrip[tripId] ?? const [];
    final childNames = children.map((c) => c.name).join(', ');
    final fallbackBody = event.description.trim();

    switch (event.type) {
      case 'TRIP_STARTED':
        return (
          title: event.title.isNotEmpty ? event.title : 'Bus Route Started',
          body: fallbackBody.isNotEmpty
              ? fallbackBody
              : 'The school bus route for ${childNames.isNotEmpty ? childNames : tripId} has started.',
        );
      case 'BUS_ARRIVING_NEAR_HOUSE':
        return (
          title: event.title.isNotEmpty
              ? event.title
              : 'Bus Arriving Near House',
          body: fallbackBody.isNotEmpty
              ? fallbackBody
              : 'The school bus is arriving near your pickup stop.',
        );
      case 'CHILD_BOARDED':
        return (
          title: event.title.isNotEmpty ? event.title : 'Student Picked Up',
          body: fallbackBody.isNotEmpty
              ? fallbackBody
              : 'Student has boarded the school bus safely.',
        );
      case 'TRIP_ENDED':
        return (
          title: event.title.isNotEmpty ? event.title : 'Route Ended',
          body: fallbackBody.isNotEmpty
              ? fallbackBody
              : 'The school bus route has ended safely.',
        );
      default:
        return (
          title: event.title.isNotEmpty ? event.title : 'SafeRoute Update',
          body: fallbackBody.isNotEmpty
              ? fallbackBody
              : 'New update on your child\'s school bus.',
        );
    }
  }

  Future<void> _emitNotification(TripEvent event) async {
    _newEventController.add(event);

    if (!_notificationsInitialized || kIsWeb) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: DarwinNotificationDetails(),
    );

    try {
      await _notifications.show(
        _nextNotificationId++,
        event.title,
        event.description,
        details,
        payload: event.type,
      );
    } catch (error) {
      debugPrint('[ParentNotificationService] Failed to show notification: $error');
    }
  }

  /// Haversine distance in meters between two LatLng coordinates.
  static double distanceBetweenMeters(LatLng a, LatLng b) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _degreesToRadians(b.latitude - a.latitude);
    final dLon = _degreesToRadians(b.longitude - a.longitude);
    final lat1 = _degreesToRadians(a.latitude);
    final lat2 = _degreesToRadians(b.latitude);

    final h =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return earthRadiusMeters * c;
  }

  static double _degreesToRadians(double degrees) => degrees * (math.pi / 180.0);

  Future<void> stop() async {
    _isStarted = false;
    await _childrenSubscription?.cancel();
    _childrenSubscription = null;

    final tripIds = _eventSubscriptions.keys.toList();
    for (final tripId in tripIds) {
      _unsubscribeFromTrip(tripId);
    }
    _childrenByTrip.clear();
  }
}

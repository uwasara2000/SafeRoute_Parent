import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:parent_app/features/alerts/services/parent_notification_service.dart';
import 'package:parent_app/features/tracking/models/trip_event.dart';

void main() {
  group('ParentNotificationService distanceBetweenMeters', () {
    test('returns 0 for identical coordinates', () {
      const point = LatLng(6.8906, 79.8890);
      expect(
        ParentNotificationService.distanceBetweenMeters(point, point),
        closeTo(0.0, 0.01),
      );
    });

    test('computes realistic short distance within Colombo', () {
      const nawala = LatLng(6.8906, 79.8890);
      const nearby = LatLng(6.8920, 79.8890); // ~155m north
      final meters = ParentNotificationService.distanceBetweenMeters(
        nawala,
        nearby,
      );
      expect(meters, greaterThan(100.0));
      expect(meters, lessThan(250.0));
    });
  });

  group('TripEvent.fromMap', () {
    test('parses numeric millisecond timestamps for all lifecycle events', () {
      const types = [
        'TRIP_STARTED',
        'BUS_ARRIVING_NEAR_HOUSE',
        'CHILD_BOARDED',
        'TRIP_ENDED',
      ];

      for (final type in types) {
        final event = TripEvent.fromMap({
          'id': 'evt_$type',
          'type': type,
          'title': 'Title $type',
          'description': 'Body $type',
          'timestamp': 1766540000000,
        });

        expect(event.id, 'evt_$type');
        expect(event.type, type);
        expect(event.title, 'Title $type');
        expect(event.description, 'Body $type');
        expect(event.timestamp, isNotNull);
      }
    });
  });
}

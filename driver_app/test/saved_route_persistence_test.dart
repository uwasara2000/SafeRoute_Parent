import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:driver_app/features/navigation/services/route_place_service.dart';

void main() {
  test('SavedRouteData serializes and restores ordered stops and road path', () {
    const original = SavedRouteData(
      startPlace: 'Nawala Junction',
      endPlace: 'Royal College, Colombo 07',
      intermediateStops: ['Kirulapone', 'Havelock Town'],
      orderedStops: [
        SavedRouteStop(
          name: 'Nawala Junction',
          position: LatLng(6.8906, 79.8890),
          order: 1,
          isStart: true,
        ),
        SavedRouteStop(
          name: 'Kirulapone',
          position: LatLng(6.8722, 79.8850),
          order: 2,
        ),
        SavedRouteStop(
          name: 'Havelock Town',
          position: LatLng(6.8770, 79.8780),
          order: 3,
        ),
        SavedRouteStop(
          name: 'Royal College, Colombo 07',
          position: LatLng(6.9044, 79.8622),
          order: 4,
          isEnd: true,
        ),
      ],
      startPosition: LatLng(6.8906, 79.8890),
      endPosition: LatLng(6.9044, 79.8622),
      roadPoints: [
        LatLng(6.8906, 79.8890),
        LatLng(6.8722, 79.8850),
        LatLng(6.9044, 79.8622),
      ],
      savedAtMillis: 1766540000000,
    );

    final restored = SavedRouteData.fromJson(original.toJson());
    expect(restored, isNotNull);
    expect(restored!.startPlace, 'Nawala Junction');
    expect(restored.endPlace, 'Royal College, Colombo 07');
    expect(restored.intermediateStops, ['Kirulapone', 'Havelock Town']);
    expect(restored.orderedStops.length, 4);
    expect(restored.orderedStops[1].order, 2);
    expect(restored.orderedStops[1].name, 'Kirulapone');
    expect(restored.roadPoints.length, 3);
    expect(restored.savedAtMillis, 1766540000000);
  });
}

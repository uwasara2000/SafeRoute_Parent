import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../services/route_place_service.dart';

/// Displays the saved route's start/end markers and road polyline on Google Maps,
/// automatically fitting the camera to show the entire path.
class SavedRouteMapPreview extends StatefulWidget {
  final SavedRouteData route;
  final double height;

  const SavedRouteMapPreview({
    super.key,
    required this.route,
    this.height = 200,
  });

  @override
  State<SavedRouteMapPreview> createState() => _SavedRouteMapPreviewState();
}

class _SavedRouteMapPreviewState extends State<SavedRouteMapPreview> {
  GoogleMapController? _mapController;

  @override
  void didUpdateWidget(covariant SavedRouteMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.savedAtMillis != widget.route.savedAtMillis ||
        oldWidget.route.startPlace != widget.route.startPlace ||
        oldWidget.route.endPlace != widget.route.endPlace ||
        oldWidget.route.orderedStops.length !=
            widget.route.orderedStops.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitBounds());
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _fitBounds() {
    final controller = _mapController;
    if (controller == null) return;

    final allPoints = <LatLng>[
      widget.route.startPosition,
      widget.route.endPosition,
      ...widget.route.orderedStops.map((s) => s.position),
      ...widget.route.roadPoints,
    ];

    var minLat = allPoints.first.latitude;
    var maxLat = allPoints.first.latitude;
    var minLng = allPoints.first.longitude;
    var maxLng = allPoints.first.longitude;

    for (final pt in allPoints) {
      minLat = math.min(minLat, pt.latitude);
      maxLat = math.max(maxLat, pt.latitude);
      minLng = math.min(minLng, pt.longitude);
      maxLng = math.max(maxLng, pt.longitude);
    }

    final latPad = math.max((maxLat - minLat) * 0.2, 0.005);
    final lngPad = math.max((maxLng - minLng) * 0.2, 0.005);

    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat - latPad, minLng - lngPad),
          northeast: LatLng(maxLat + latPad, maxLng + lngPad),
        ),
        36,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final stops = route.orderedStops.isNotEmpty
        ? route.orderedStops
        : [
            SavedRouteStop(
              name: route.startPlace,
              position: route.startPosition,
              order: 1,
              isStart: true,
            ),
            SavedRouteStop(
              name: route.endPlace,
              position: route.endPosition,
              order: 2,
              isEnd: true,
            ),
          ];

    final markers = <Marker>{
      for (final stop in stops)
        Marker(
          markerId: MarkerId('saved_stop_${stop.order}_${stop.name}'),
          position: stop.position,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            stop.isStart
                ? BitmapDescriptor.hueGreen
                : stop.isEnd
                    ? BitmapDescriptor.hueRed
                    : BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(
            title: '${stop.order}. ${stop.name}',
            snippet: stop.isStart
                ? 'Start Place'
                : stop.isEnd
                    ? 'End Place'
                    : 'Stop #${stop.order}',
          ),
        ),
    };

    final polylines = <Polyline>{
      if (route.roadPoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('saved_route_path'),
          points: route.roadPoints,
          color: const Color(0xFF2563EB),
          width: 5,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
    };

    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: route.startPosition,
                zoom: 12.5,
              ),
              markers: markers,
              polylines: polylines,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              mapToolbarEnabled: false,
              gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
              onMapCreated: (controller) {
                _mapController = controller;
                WidgetsBinding.instance.addPostFrameCallback((_) => _fitBounds());
              },
            ),
            Positioned(
              top: 10,
              left: 10,
              right: 52,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${route.startPlace} → ${route.endPlace} (${stops.length} stops)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

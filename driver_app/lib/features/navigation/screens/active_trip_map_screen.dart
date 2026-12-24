import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../services/driver_location_service.dart';
import '../services/route_place_service.dart';
import '../../incidents/screens/report_delay_screen.dart';
import '../../roster/screens/driver_students_screen.dart';

class ActiveTripMapScreen extends StatefulWidget {
  final String tripId;
  final String shift;
  final String driverName;
  final String startPlace;
  final String endPlace;

  const ActiveTripMapScreen({
    super.key,
    required this.tripId,
    required this.shift,
    required this.driverName,
    this.startPlace = 'Nawala Junction',
    this.endPlace = 'Royal College, Colombo 07',
  });

  @override
  State<ActiveTripMapScreen> createState() => _ActiveTripMapScreenState();
}

class _ActiveTripMapScreenState extends State<ActiveTripMapScreen> {
  final DriverLocationService _locationService = DriverLocationService();
  GoogleMapController? _mapController;

  bool _isBroadcasting = true;
  bool _hasGpsLock = false;
  LatLng _currentPosition = const LatLng(6.8906, 79.8890); // Nawala Junction
  double _currentSpeedKmH = 0.0;
  int _currentStopIndex = 0;
  final List<LatLng> _liveTrailPoints = [];
  final Set<int> _notifiedNearStopIndices = {};
  static const double _nearStopThresholdMeters = 250.0;

  late List<Map<String, dynamic>> _stops;
  List<LatLng> _plannedRoutePoints = const [];

  late Set<Polyline> _polylines;
  late Set<Marker> _markers;

  @override
  void initState() {
    super.initState();
    _stops = [
      {'name': widget.startPlace, 'lat': 6.8906, 'lng': 79.8890, 'students': 4},
      {'name': widget.endPlace, 'lat': 6.9044, 'lng': 79.8622, 'students': 0},
    ];
    _plannedRoutePoints = DriverLocationService.route08Waypoints
        .map((wp) => LatLng(wp['lat']!, wp['lng']!))
        .toList();
    _initRouteData();
    _resolveEnteredRouteEndpoints();
    _startLiveBroadcast(clearExistingPath: true);
  }

  Future<void> _resolveEnteredRouteEndpoints() async {
    final cached =
        RoutePlaceService.currentSavedRoute ??
        await RoutePlaceService.loadSavedRoute(widget.tripId);
    final matchesCached = cached != null &&
        cached.startPlace.toLowerCase() == widget.startPlace.trim().toLowerCase() &&
        cached.endPlace.toLowerCase() == widget.endPlace.trim().toLowerCase();

    final startPos = matchesCached
        ? cached.startPosition
        : await RoutePlaceService.resolvePlaceCoordinates(
            widget.startPlace,
            fallback: const LatLng(6.8906, 79.8890),
          );
    final endPos = matchesCached
        ? cached.endPosition
        : await RoutePlaceService.resolvePlaceCoordinates(
            widget.endPlace,
            fallback: const LatLng(6.9044, 79.8622),
          );
    final roadPoints = matchesCached
        ? cached.roadPoints
        : await RoutePlaceService.fetchRoadRoute(
            start: startPos,
            end: endPos,
          );
    if (!mounted) return;

    final resolvedStops = (matchesCached && cached.orderedStops.isNotEmpty)
        ? cached.orderedStops
            .map(
              (s) => {
                'name': s.name,
                'lat': s.position.latitude,
                'lng': s.position.longitude,
                'students': s.isEnd ? 0 : 4,
              },
            )
            .toList()
        : [
            {
              'name': widget.startPlace,
              'lat': startPos.latitude,
              'lng': startPos.longitude,
              'students': 4,
            },
            {
              'name': widget.endPlace,
              'lat': endPos.latitude,
              'lng': endPos.longitude,
              'students': 0,
            },
          ];

    setState(() {
      _stops = resolvedStops;
      _plannedRoutePoints = roadPoints;
      if (!_hasGpsLock) {
        _currentPosition = startPos;
      }
      _polylines = _buildPolylines();
      _markers = _buildMarkers();
    });

    if (!_hasGpsLock) {
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(startPos, 13.5));
    }
  }

  @override
  void dispose() {
    _locationService.dispose();
    super.dispose();
  }

  void _initRouteData() {
    _polylines = _buildPolylines();
    _markers = _buildMarkers();
  }

  Set<Polyline> _buildPolylines() {
    return {
      if (_plannedRoutePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('route_08_path'),
          points: _plannedRoutePoints,
          color: const Color(0xFF0D6B5D).withValues(alpha: 0.45),
          width: 4,
        ),
      if (_liveTrailPoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('live_travelled_path'),
          points: List<LatLng>.from(_liveTrailPoints),
          color: const Color(0xFF0284C7),
          width: 6,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
    };
  }

  Set<Marker> _buildMarkers() {
    final newMarkers = <Marker>{};

    // 1. Bus Marker
    newMarkers.add(
      Marker(
        markerId: const MarkerId('driver_bus'),
        position: _currentPosition,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
        infoWindow: InfoWindow(
          title: 'Fleet #NB-4821',
          snippet: _hasGpsLock ? 'Live Phone GPS • Broadcasting' : 'Waiting for GPS fix...',
        ),
      ),
    );

    // 2. Stop Markers
    for (int i = 0; i < _stops.length; i++) {
      final stop = _stops[i];
      final isNext = i == _currentStopIndex;
      newMarkers.add(
        Marker(
          markerId: MarkerId('stop_$i'),
          position: LatLng(stop['lat'] as double, stop['lng'] as double),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            isNext ? BitmapDescriptor.hueOrange : BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(
            title: stop['name'] as String,
            snippet: '${stop['students']} students',
          ),
        ),
      );
    }

    return newMarkers;
  }

  void _refreshMapOverlays() {
    setState(() {
      _polylines = _buildPolylines();
      _markers = _buildMarkers();
    });
  }

  Future<void> _startLiveBroadcast({required bool clearExistingPath}) async {
    await _locationService.startLocationBroadcast(
      tripId: widget.tripId,
      driverName: widget.driverName,
      startPlace: widget.startPlace,
      endPlace: widget.endPlace,
      clearExistingPath: clearExistingPath,
      onLocationUpdated: (busLoc) {
        if (!mounted) return;
        final nextPos = LatLng(busLoc.latitude, busLoc.longitude);
        final firstFix = !_hasGpsLock;

        setState(() {
          _hasGpsLock = true;
          _isBroadcasting = true;
          _currentPosition = nextPos;
          _currentSpeedKmH = ((busLoc.speedMps ?? 0.0) * 3.6).roundToDouble();
          if (_liveTrailPoints.isEmpty || _liveTrailPoints.last != nextPos) {
            _liveTrailPoints.add(nextPos);
          }
          _polylines = _buildPolylines();
          _markers = _buildMarkers();
        });

        _checkNearStopProximity(nextPos);

        _mapController?.animateCamera(
          firstFix
              ? CameraUpdate.newLatLngZoom(nextPos, 16.0)
              : CameraUpdate.newLatLng(nextPos),
        );
      },
      onError: (message) {
        if (!mounted) return;
        setState(() => _isBroadcasting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      },
    );
  }

  Future<void> _toggleBroadcast() async {
    if (_isBroadcasting) {
      await _locationService.pauseLocationBroadcast();
      if (!mounted) return;
      setState(() => _isBroadcasting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('GPS broadcast paused.')),
      );
    } else {
      setState(() => _isBroadcasting = true);
      await _startLiveBroadcast(clearExistingPath: false);
      if (!mounted || !_locationService.isBroadcasting) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Live GPS broadcasting to parent app.')),
      );
    }
  }

  void _checkNearStopProximity(LatLng busPos) {
    // Check pickup stops (all except final school destination)
    for (int i = 0; i < _stops.length - 1; i++) {
      if (_notifiedNearStopIndices.contains(i)) continue;
      final stop = _stops[i];
      final distance = Geolocator.distanceBetween(
        busPos.latitude,
        busPos.longitude,
        stop['lat'] as double,
        stop['lng'] as double,
      );
      if (distance <= _nearStopThresholdMeters) {
        _notifiedNearStopIndices.add(i);
        _locationService.notifyNearHouse(
          tripId: widget.tripId,
          stopName: stop['name'] as String,
        );
      }
    }
  }

  Future<void> _notifyNearCurrentStop() async {
    final stopName = _stops[_currentStopIndex]['name'] as String;
    _notifiedNearStopIndices.add(_currentStopIndex);
    await _locationService.notifyNearHouse(
      tripId: widget.tripId,
      stopName: stopName,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sent "Arrived near $stopName" notification to parents.'),
        backgroundColor: const Color(0xFFD97706),
      ),
    );
  }

  Future<void> _advanceToNextStop() async {
    final arrivedStopName = _stops[_currentStopIndex]['name'] as String;
    if (_notifiedNearStopIndices.add(_currentStopIndex)) {
      await _locationService.notifyNearHouse(
        tripId: widget.tripId,
        stopName: arrivedStopName,
      );
    }
    if (!mounted) return;

    if (_currentStopIndex < _stops.length - 1) {
      _currentStopIndex++;
      _refreshMapOverlays();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Arrived at $arrivedStopName • Next: ${_stops[_currentStopIndex]['name']}'),
          backgroundColor: AppColors.primaryTeal,
        ),
      );
    } else {
      _completeTrip();
    }
  }

  void _completeTrip() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Trip?'),
        content: Text(
          'All students have arrived at ${widget.endPlace}. Finish trip and close live GPS broadcast?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _locationService.stopLocationBroadcast(
                widget.tripId,
                driverName: widget.driverName,
                startPlace: widget.startPlace,
                endPlace: widget.endPlace,
              );
              if (mounted) {
                Navigator.pop(context, false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryTeal,
              foregroundColor: Colors.white,
            ),
            child: const Text('End Trip'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentStop = _stops[_currentStopIndex];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context, _isBroadcasting),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.startPlace} → ${widget.endPlace}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.shift} Shift • NB-4821',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isBroadcasting ? Icons.wifi_tethering_rounded : Icons.portable_wifi_off_rounded,
              color: _isBroadcasting ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            ),
            onPressed: _toggleBroadcast,
            tooltip: _isBroadcasting ? 'Broadcasting live' : 'Broadcast paused',
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. Google Map View
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentPosition,
              zoom: 15.0,
            ),
            onMapCreated: (ctrl) => _mapController = ctrl,
            polylines: _polylines,
            markers: _markers,
            myLocationEnabled: _hasGpsLock,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),

          // Map Recenter & Zoom Controls
          Positioned(
            right: 16,
            bottom: 225,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'driver_recenter_btn',
                  backgroundColor: Colors.white,
                  onPressed: () {
                    _mapController?.animateCamera(
                      CameraUpdate.newLatLngZoom(_currentPosition, 16.0),
                    );
                  },
                  child: const Icon(Icons.my_location_rounded, color: AppColors.primaryTeal),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'driver_zoom_in_btn',
                  backgroundColor: Colors.white,
                  onPressed: () => _mapController?.animateCamera(CameraUpdate.zoomIn()),
                  child: const Icon(Icons.add, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'driver_zoom_out_btn',
                  backgroundColor: Colors.white,
                  onPressed: () => _mapController?.animateCamera(CameraUpdate.zoomOut()),
                  child: const Icon(Icons.remove, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),

          // 2. Broadcast Status Floating Bar
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _isBroadcasting ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isBroadcasting
                          ? 'BROADCASTING LIVE • PARENTS CAN SEE VEHICLE'
                          : 'BROADCAST PAUSED',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _isBroadcasting ? const Color(0xFF0D6B5D) : const Color(0xFFEF4444),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${_currentSpeedKmH.toInt()} km/h',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Bottom Navigation & Control Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Next Stop Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CURRENT TARGET STOP',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                              color: Color(0xFF0D6B5D),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currentStop['name'] as String,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD3EBE5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_currentStopIndex + 1} of ${_stops.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryTeal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Quick Notification Actions Row (Near House, Pick Student, Delay)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _notifyNearCurrentStop,
                          icon: const Icon(Icons.home_rounded, size: 17),
                          label: const Text('Near House'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFD97706),
                            side: const BorderSide(color: Color(0xFFFDE68A)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DriverStudentsScreen(
                                  driverName: widget.driverName,
                                  tripId: widget.tripId,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.how_to_reg_rounded, size: 17),
                          label: const Text('Pick Student'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryTeal,
                            side: const BorderSide(color: Color(0xFFA7F3D0)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ReportDelayScreen(
                                tripId: widget.tripId,
                                routeName: 'Route 08',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.timer_outlined, size: 17),
                        label: const Text('Delay'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF64748B),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Primary Trip Action Button (Arrived at Stop / Complete Trip)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _advanceToNextStop,
                      icon: Icon(
                        _currentStopIndex < _stops.length - 1
                            ? Icons.check_circle_outline_rounded
                            : Icons.flag_rounded,
                        size: 20,
                      ),
                      label: Text(
                        _currentStopIndex < _stops.length - 1
                            ? 'Arrived at Stop'
                            : 'Complete Trip',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryTeal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

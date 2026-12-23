import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../services/driver_location_service.dart';

class RouteStopsScreen extends StatefulWidget {
  final String routeName;
  final String vehicleNumber;
  final String driverName;

  const RouteStopsScreen({
    super.key,
    this.routeName = 'Route 07 • Lake Road',
    this.vehicleNumber = 'NB-4578',
    this.driverName = 'Dilan',
  });

  @override
  State<RouteStopsScreen> createState() => _RouteStopsScreenState();
}

class _RouteStopsScreenState extends State<RouteStopsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  GoogleMapController? _mapController;

  static const List<Map<String, dynamic>> _routeStops = [
    {'name': 'Nawala Road stop', 'lat': 6.8906, 'lng': 79.8890, 'students': 4},
    {'name': 'Open University stop', 'lat': 6.8860, 'lng': 79.8885, 'students': 6},
    {'name': 'Nugegoda Junction stop', 'lat': 6.8745, 'lng': 79.8920, 'students': 3},
    {'name': 'Kirulapone stop', 'lat': 6.8722, 'lng': 79.8850, 'students': 4},
    {'name': 'Havelock Town stop', 'lat': 6.8770, 'lng': 79.8780, 'students': 3},
    {'name': 'Thimbirigasyaya stop', 'lat': 6.8850, 'lng': 79.8710, 'students': 4},
    {'name': 'Colombo Central College', 'lat': 6.9030, 'lng': 79.8615, 'students': 0},
  ];

  late final Set<Marker> _stopMarkers;
  late final Set<Polyline> _routePolylines;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _animController.forward();
    _initMapOverlays();
  }

  void _initMapOverlays() {
    final routePoints = DriverLocationService.route08Waypoints
        .map((wp) => LatLng(wp['lat']!, wp['lng']!))
        .toList();

    _routePolylines = {
      Polyline(
        polylineId: const PolylineId('route_preview_polyline'),
        points: routePoints,
        color: const Color(0xFF2563EB),
        width: 5,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        jointType: JointType.round,
      ),
    };

    _stopMarkers = {
      for (int i = 0; i < _routeStops.length; i++)
        Marker(
          markerId: MarkerId('preview_stop_$i'),
          position: LatLng(
            _routeStops[i]['lat'] as double,
            _routeStops[i]['lng'] as double,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            i == 0
                ? BitmapDescriptor.hueGreen
                : i == _routeStops.length - 1
                    ? BitmapDescriptor.hueRed
                    : BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(
            title: _routeStops[i]['name'] as String,
            snippet: '${_routeStops[i]['students']} students',
          ),
        ),
    };
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
            _buildAppBar(),

            // Scrollable Content
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Map Preview Card
                        _buildMapCard(),

                        const SizedBox(height: 16),

                        // Next Stop Dark Navy Card
                        _buildNextStopCard(),

                        const SizedBox(height: 24),

                        // Section Title: Stop sequence
                        const Text(
                          'Stop sequence',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.2,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Vertical Stop Timeline
                        _buildStopTimeline(),

                        const SizedBox(height: 24),

                        // Bottom Note
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: Color(0xFF94A3B8),
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Route changes require operator approval.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF94A3B8),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Top App Bar
  // ---------------------------------------------------------------------------
  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            onTap: () => Navigator.pop(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const Text(
            'Route & stops',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'ON TIME',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: Color(0xFF15803D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Map Preview Card (Real Google Map)
  // ---------------------------------------------------------------------------
  Widget _buildMapCard() {
    return Container(
      height: 230,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFE4ECE5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(6.8860, 79.8820),
                zoom: 13.0,
              ),
              markers: _stopMarkers,
              polylines: _routePolylines,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              mapToolbarEnabled: false,
              onMapCreated: (controller) => _mapController = controller,
            ),

            // Top Left Floating Pill: Route • stops
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${widget.routeName.split('•').first.trim()} · ${_routeStops.length} stops',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Next Stop Dark Navy Card
  // ---------------------------------------------------------------------------
  Widget _buildNextStopCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFF0F223D),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F223D).withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.my_location_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'NEXT STOP · 1.2 KM',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                    color: Color(0xFF93C5FD),
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Lake Road',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Arriving 7:28 AM · 4 students',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Stop Sequence Timeline
  // ---------------------------------------------------------------------------
  Widget _buildStopTimeline() {
    final stops = [
      _StopTimelineItem(
        title: 'Depot',
        subtitle: 'Departed · 7:12 AM',
        isCompleted: true,
        isNext: false,
        stopNumber: 0,
      ),
      _StopTimelineItem(
        title: 'Lake Road',
        subtitle: '7:28 AM · 4 students',
        isCompleted: false,
        isNext: true,
        stopNumber: 1,
      ),
      _StopTimelineItem(
        title: 'Temple Junction',
        subtitle: '7:36 AM · 6 students',
        isCompleted: false,
        isNext: false,
        stopNumber: 2,
      ),
      _StopTimelineItem(
        title: 'Park Avenue',
        subtitle: '7:48 AM · 5 students',
        isCompleted: false,
        isNext: false,
        stopNumber: 3,
      ),
      _StopTimelineItem(
        title: 'Colombo Central College',
        subtitle: 'Estimated 8:05 AM',
        isCompleted: false,
        isNext: false,
        stopNumber: 4,
        isLast: true,
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: List.generate(stops.length, (index) {
          final stop = stops[index];
          return _buildTimelineRow(stop, isLast: index == stops.length - 1);
        }),
      ),
    );
  }

  Widget _buildTimelineRow(_StopTimelineItem item, {required bool isLast}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Indicator & vertical connecting line
          Column(
            children: [
              _buildIndicator(item),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: item.isCompleted
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 14),

          // Stop Info Details
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 4 : 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Pill NEXT badge for active stop
                  if (item.isNext)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'NEXT',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                          color: Colors.white,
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

  Widget _buildIndicator(_StopTimelineItem item) {
    if (item.isCompleted) {
      return Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: Color(0xFFE2E8F0),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.check_rounded,
          size: 16,
          color: Color(0xFF64748B),
        ),
      );
    } else if (item.isNext) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2563EB).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '${item.stopNumber}',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    } else {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        ),
        alignment: Alignment.center,
        child: Text(
          '${item.stopNumber}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF64748B),
          ),
        ),
      );
    }
  }
}

class _StopTimelineItem {
  final String title;
  final String subtitle;
  final bool isCompleted;
  final bool isNext;
  final int stopNumber;
  final bool isLast;

  _StopTimelineItem({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.isNext,
    required this.stopNumber,
    this.isLast = false,
  });
}


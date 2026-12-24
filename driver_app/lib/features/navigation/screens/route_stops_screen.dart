import 'package:flutter/material.dart';
import '../services/route_place_service.dart';
import '../widgets/saved_route_map_preview.dart';

class RouteStopsScreen extends StatefulWidget {
  final String? routeName;
  final String vehicleNumber;
  final String driverName;
  final String? startPlace;
  final String? endPlace;

  const RouteStopsScreen({
    super.key,
    this.routeName,
    this.vehicleNumber = 'NB-4578',
    this.driverName = 'Dilan',
    this.startPlace,
    this.endPlace,
  });

  @override
  State<RouteStopsScreen> createState() => _RouteStopsScreenState();
}

class _RouteStopsScreenState extends State<RouteStopsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  late final String _effectiveStartPlace;
  late final String _effectiveEndPlace;
  SavedRouteData? _resolvedRoute;

  @override
  void initState() {
    super.initState();
    final saved = RoutePlaceService.currentSavedRoute;
    _effectiveStartPlace = saved?.startPlace ??
        (widget.startPlace?.trim().isNotEmpty == true
            ? widget.startPlace!.trim()
            : 'Nawala Junction');
    _effectiveEndPlace = saved?.endPlace ??
        (widget.endPlace?.trim().isNotEmpty == true
            ? widget.endPlace!.trim()
            : 'Royal College, Colombo 07');

    _resolvedRoute = saved;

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
    if (_resolvedRoute == null) {
      _resolveRoutePreview();
    }
  }

  Future<void> _resolveRoutePreview() async {
    // 1. Try read-only restore from local cache / Firebase first (never overwrite)
    final loaded = await RoutePlaceService.loadSavedRoute('route_08');
    if (loaded != null) {
      if (!mounted) return;
      setState(() {
        _resolvedRoute = loaded;
      });
      return;
    }

    // 2. Only if no saved route exists anywhere yet, build a local preview without overwriting Firebase
    final startPos = await RoutePlaceService.resolvePlaceCoordinates(
      _effectiveStartPlace,
    );
    final endPos = await RoutePlaceService.resolvePlaceCoordinates(
      _effectiveEndPlace,
    );
    final roadPoints = await RoutePlaceService.fetchRoadRoute(
      start: startPos,
      end: endPos,
    );
    if (!mounted) return;
    setState(() {
      _resolvedRoute = SavedRouteData(
        startPlace: _effectiveStartPlace,
        endPlace: _effectiveEndPlace,
        orderedStops: [
          SavedRouteStop(
            name: _effectiveStartPlace,
            position: startPos,
            order: 1,
            isStart: true,
          ),
          SavedRouteStop(
            name: _effectiveEndPlace,
            position: endPos,
            order: 2,
            isEnd: true,
          ),
        ],
        startPosition: startPos,
        endPosition: endPos,
        roadPoints: roadPoints,
      );
    });
  }

  @override
  void dispose() {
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
  // Map Preview Card (Real Google Map fitted to saved route)
  // ---------------------------------------------------------------------------
  Widget _buildMapCard() {
    final route = _resolvedRoute;
    if (route == null) {
      return Container(
        height: 230,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF2563EB)),
            SizedBox(height: 10),
            Text(
              'Loading route on Google Maps...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      );
    }

    return SavedRouteMapPreview(
      route: route,
      height: 240,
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
              children: [
                const Text(
                  'START PLACE • ACTIVE ROUTE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                    color: Color(0xFF93C5FD),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _resolvedRoute?.startPlace ?? _effectiveStartPlace,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  'Destination: ${_resolvedRoute?.endPlace ?? _effectiveEndPlace}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF94A3B8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
    final orderedStops = _resolvedRoute?.orderedStops;
    final stops = (orderedStops != null && orderedStops.isNotEmpty)
        ? orderedStops
            .map(
              (s) => _StopTimelineItem(
                title: s.name,
                subtitle: s.isStart
                    ? 'Start point · Scheduled departure'
                    : s.isEnd
                        ? 'End point · Final destination'
                        : 'Stop #${s.order} · Scheduled pickup',
                isCompleted: false,
                isNext: s.isStart,
                stopNumber: s.order,
                isLast: s.isEnd,
              ),
            )
            .toList()
        : [
            _StopTimelineItem(
              title: _effectiveStartPlace,
              subtitle: 'Start point · Scheduled 7:10 AM',
              isCompleted: false,
              isNext: true,
              stopNumber: 1,
            ),
            _StopTimelineItem(
              title: _effectiveEndPlace,
              subtitle: 'End point · Estimated 8:05 AM',
              isCompleted: false,
              isNext: false,
              stopNumber: 2,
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


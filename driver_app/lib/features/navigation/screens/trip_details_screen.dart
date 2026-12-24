import 'package:flutter/material.dart';
import '../services/route_place_service.dart';
import '../widgets/saved_route_map_preview.dart';
import 'active_trip_map_screen.dart';
import 'route_stops_screen.dart';

class TripDetailsScreen extends StatefulWidget {
  final String tripId;
  final String routeName;
  final String vehicleNumber;
  final String driverName;
  final String? startPlace;
  final String? endPlace;

  const TripDetailsScreen({
    super.key,
    this.tripId = 'route_08',
    this.routeName = 'Route 08 • Nawala Junction',
    this.vehicleNumber = 'NB-4578',
    this.driverName = 'Dilan',
    this.startPlace,
    this.endPlace,
  });

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  late final TextEditingController _startPlaceController;
  late final TextEditingController _endPlaceController;
  final TextEditingController _newStopController = TextEditingController();
  final List<String> _intermediateStops = [];
  bool _isSavingRoute = false;
  bool _hasUnsavedStopEdits = false;
  int _completedChecks = 0;

  @override
  void initState() {
    super.initState();
    final saved = RoutePlaceService.currentSavedRoute;
    _startPlaceController = TextEditingController(
      text: saved?.startPlace ?? widget.startPlace ?? 'Nawala Junction',
    );
    _endPlaceController = TextEditingController(
      text: saved?.endPlace ?? widget.endPlace ?? 'Royal College, Colombo 07',
    );
    if (saved != null) {
      _intermediateStops.addAll(saved.intermediateStops);
    } else {
      _loadSavedStops();
    }
  }

  Future<void> _loadSavedStops() async {
    final loaded = await RoutePlaceService.loadSavedRoute(widget.tripId);
    if (!mounted || loaded == null) return;
    setState(() {
      _startPlaceController.text = loaded.startPlace;
      _endPlaceController.text = loaded.endPlace;
      _intermediateStops
        ..clear()
        ..addAll(loaded.intermediateStops);
      _hasUnsavedStopEdits = false;
    });
  }

  void _addIntermediateStop() {
    final stopName = _newStopController.text.trim();
    if (stopName.isEmpty) return;
    setState(() {
      _intermediateStops.add(stopName);
      _newStopController.clear();
      _hasUnsavedStopEdits = true;
    });
  }

  Future<void> _editStopAt(int orderedIndex) async {
    final total = _intermediateStops.length + 2;
    final isStart = orderedIndex == 0;
    final isEnd = orderedIndex == total - 1;
    final currentName = isStart
        ? _startPlaceController.text
        : isEnd
            ? _endPlaceController.text
            : _intermediateStops[orderedIndex - 1];

    final editCtrl = TextEditingController(text: currentName);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isStart
              ? 'Edit Start Place'
              : isEnd
                  ? 'Edit End Place'
                  : 'Edit Stop #${orderedIndex + 1}',
        ),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Stop / Place name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = editCtrl.text.trim();
              if (val.isNotEmpty) {
                Navigator.pop(ctx, val);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    editCtrl.dispose();

    if (updated == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startPlaceController.text = updated;
      } else if (isEnd) {
        _endPlaceController.text = updated;
      } else {
        _intermediateStops[orderedIndex - 1] = updated;
      }
      _hasUnsavedStopEdits = true;
    });
  }

  void _moveIntermediateStop(int intermediateIndex, int delta) {
    final nextIndex = intermediateIndex + delta;
    if (nextIndex < 0 || nextIndex >= _intermediateStops.length) return;
    setState(() {
      final item = _intermediateStops.removeAt(intermediateIndex);
      _intermediateStops.insert(nextIndex, item);
      _hasUnsavedStopEdits = true;
    });
  }

  void _removeIntermediateStop(int intermediateIndex) {
    setState(() {
      _intermediateStops.removeAt(intermediateIndex);
      _hasUnsavedStopEdits = true;
    });
  }

  Future<void> _saveRoute() async {
    final start = _startPlaceController.text.trim();
    final end = _endPlaceController.text.trim();
    if (start.isEmpty || end.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both Start place and End place.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSavingRoute = true);
    try {
      final saved = await RoutePlaceService.saveRoute(
        tripId: widget.tripId,
        startPlace: start,
        endPlace: end,
        intermediateStops: _intermediateStops,
      );
      if (!mounted) return;
      setState(() => _hasUnsavedStopEdits = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${saved.orderedStops.length} stops: $start → $end',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingRoute = false);
      }
    }
  }

  @override
  void dispose() {
    _startPlaceController.dispose();
    _endPlaceController.dispose();
    _newStopController.dispose();
    super.dispose();
  }

  String get _resolvedStartPlace => _startPlaceController.text.trim().isNotEmpty
      ? _startPlaceController.text.trim()
      : (RoutePlaceService.currentSavedRoute?.startPlace ??
          widget.startPlace ??
          'Nawala Junction');

  String get _resolvedEndPlace => _endPlaceController.text.trim().isNotEmpty
      ? _endPlaceController.text.trim()
      : (RoutePlaceService.currentSavedRoute?.endPlace ??
          widget.endPlace ??
          'Royal College, Colombo 07');
  final List<Map<String, dynamic>> _checklist = [
    {'title': 'Tire pressure & tread inspection', 'checked': false},
    {'title': 'Brake response & emergency handbrake', 'checked': false},
    {'title': 'First aid kit & fire extinguisher present', 'checked': false},
    {'title': 'Emergency exit door unlatched & clear', 'checked': false},
    {'title': 'Fuel level adequate for entire route', 'checked': false},
    {'title': 'Student seatbelts & harnesses verified', 'checked': false},
    {'title': 'GPS telematics tracker active & locked', 'checked': false},
    {'title': 'Headlights, indicators & stop arm functioning', 'checked': false},
  ];

  void _openChecklistModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final allChecked = _checklist.every((c) => c['checked'] == true);
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pre-trip Safety Checklist',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Required before vehicle departure',
                            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            for (var c in _checklist) {
                              c['checked'] = true;
                            }
                          });
                          setState(() {
                            _completedChecks = _checklist.length;
                          });
                        },
                        child: const Text(
                          'Check all',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      itemCount: _checklist.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF8FAFC)),
                      itemBuilder: (context, index) {
                        final item = _checklist[index];
                        final isDone = item['checked'] as bool;
                        return CheckboxListTile(
                          value: isDone,
                          contentPadding: EdgeInsets.zero,
                          activeColor: const Color(0xFF2563EB),
                          title: Text(
                            item['title'] as String,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isDone ? FontWeight.w600 : FontWeight.w500,
                              color: isDone ? const Color(0xFF0F172A) : const Color(0xFF475569),
                            ),
                          ),
                          onChanged: (val) {
                            setModalState(() {
                              item['checked'] = val ?? false;
                            });
                            setState(() {
                              _completedChecks = _checklist.where((c) => c['checked'] == true).length;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: allChecked ? const Color(0xFF2563EB) : const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'Save Checklist ($_completedChecks/8 Complete)',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _startTrip() {
    if (_completedChecks < 8) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Complete Checklist First'),
          content: const Text(
            'All 8 pre-trip safety items must be verified before departing with students.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openChecklistModal();
              },
              child: const Text('Open Checklist'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  for (var c in _checklist) {
                    c['checked'] = true;
                  }
                  _completedChecks = 8;
                });
                Navigator.pop(ctx);
                _launchNavigation();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              child: const Text('Verify All & Start'),
            ),
          ],
        ),
      );
    } else {
      _launchNavigation();
    }
  }

  void _launchNavigation() {
    if (_startPlaceController.text.trim().isEmpty ||
        _endPlaceController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both Start place and End place.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveTripMapScreen(
          tripId: widget.tripId,
          shift: 'Morning',
          driverName: widget.driverName,
          startPlace: _resolvedStartPlace,
          endPlace: _resolvedEndPlace,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReadyToStart = _completedChecks == 8;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF0F172A),
            size: 19,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Trip details',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 18, top: 12, bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: const Text(
              'READY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: Color(0xFF2563EB),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Route Hero Card (Dark Navy)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0F223D),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F223D).withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Vertical Route Indicator A -> B
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2563EB),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'A',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        width: 2,
                        height: 26,
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.5),
                      ),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22C55E),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'B',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),

                  // Route Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MORNING PICKUP',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _resolvedStartPlace,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.3,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'To $_resolvedEndPlace',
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
            ),
            const SizedBox(height: 14),

            // 1b. Start, Intermediate Stops & End Place Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ROUTE LOCATIONS & STOPS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.7,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _startPlaceController,
                    onChanged: (_) => setState(() => _hasUnsavedStopEdits = true),
                    decoration: InputDecoration(
                      labelText: 'Start place',
                      hintText: 'e.g. Nawala Junction',
                      prefixIcon: const Icon(
                        Icons.trip_origin_rounded,
                        color: Color(0xFF2563EB),
                        size: 20,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Add Intermediate Stop Row
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newStopController,
                          onSubmitted: (_) => _addIntermediateStop(),
                          decoration: InputDecoration(
                            labelText: 'Add stop',
                            hintText: 'e.g. Temple Junction',
                            prefixIcon: const Icon(
                              Icons.add_location_alt_outlined,
                              color: Color(0xFF0D6B5D),
                              size: 20,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _addIntermediateStop,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'Add',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D6B5D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _endPlaceController,
                    onChanged: (_) => setState(() => _hasUnsavedStopEdits = true),
                    decoration: InputDecoration(
                      labelText: 'End place',
                      hintText: 'e.g. Royal College, Colombo 07',
                      prefixIcon: const Icon(
                        Icons.flag_rounded,
                        color: Color(0xFF22C55E),
                        size: 20,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _isSavingRoute ? null : _saveRoute,
                      icon: _isSavingRoute
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: Text(
                        _isSavingRoute
                            ? 'Saving all stops...'
                            : 'Save All Stops (${_intermediateStops.length + 2})',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  // Google Map Preview (auto-updates when Save is pressed)
                  ValueListenableBuilder<SavedRouteData?>(
                    valueListenable: RoutePlaceService.savedRouteNotifier,
                    builder: (context, savedRoute, _) {
                      if (savedRoute == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: SavedRouteMapPreview(
                          route: savedRoute,
                          height: 215,
                        ),
                      );
                    },
                  ),

                  // Ordered Stop Sequence directly under the map (editable & reorderable)
                  const SizedBox(height: 16),
                  _buildOrderedStopsUnderMap(),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Metrics Card (Departure, Arrival, Students)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildMetricColumn(label: 'DEPARTURE', value: '7:10 AM'),
                  Container(height: 34, width: 1, color: const Color(0xFFF1F5F9)),
                  _buildMetricColumn(label: 'EST. ARRIVAL', value: '8:05 AM'),
                  Container(height: 34, width: 1, color: const Color(0xFFF1F5F9)),
                  _buildMetricColumn(label: 'STUDENTS', value: '24'),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Assignment Section
            const Text(
              'Assignment',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.2,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Vehicle Item
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.directions_bus_outlined,
                            color: Color(0xFF2563EB),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'VEHICLE',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.6,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'NB-4578 • Ashok Leyland',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

                  // Attendant Item
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.person_outline_rounded,
                            color: Color(0xFF2563EB),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ATTENDANT',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.6,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Shalini Jayasinghe',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 4. Before departure Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Before departure',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.2,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  '$_completedChecks/8 complete',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Pre-trip safety checklist Card
            InkWell(
              onTap: _openChecklistModal,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.shield_outlined,
                        color: Color(0xFFD97706),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pre-trip safety checklist',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Required to start this trip',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: Color(0xFF94A3B8),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // View route & stops Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RouteStopsScreen(
                        routeName: widget.routeName,
                        vehicleNumber: widget.vehicleNumber,
                        driverName: widget.driverName,
                        startPlace: _resolvedStartPlace,
                        endPlace: _resolvedEndPlace,
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.map_outlined,
                  size: 20,
                  color: Color(0xFF0F172A),
                ),
                label: const Text(
                  'View route & stops',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Start trip Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _startTrip,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isReadyToStart
                      ? const Color(0xFF2563EB)
                      : const Color(0xFFCBD5E1),
                  foregroundColor: Colors.white,
                  elevation: isReadyToStart ? 2 : 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Start trip',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Footer safety disclaimer
            const Center(
              child: Text(
                'Complete all safety checks to enable trip start',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderedStopsUnderMap() {
    final allStopNames = <String>[
      _resolvedStartPlace,
      ..._intermediateStops,
      _resolvedEndPlace,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'STOP ORDER (${allStopNames.length} STOPS)',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.7,
                color: Color(0xFF64748B),
              ),
            ),
            if (_hasUnsavedStopEdits)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Tap Save All Stops to update map',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: allStopNames.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final isStart = index == 0;
            final isEnd = index == allStopNames.length - 1;
            final intermediateIdx = index - 1;
            final badgeColor = isStart
                ? const Color(0xFF10B981)
                : isEnd
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF2563EB);
            final roleLabel = isStart
                ? 'START'
                : isEnd
                    ? 'END'
                    : 'STOP ${index + 1}';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          roleLabel,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.6,
                            color: badgeColor,
                          ),
                        ),
                        Text(
                          allStopNames[index],
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!isStart && !isEnd) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Move up',
                      onPressed: intermediateIdx > 0
                          ? () => _moveIntermediateStop(intermediateIdx, -1)
                          : null,
                      icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Move down',
                      onPressed:
                          intermediateIdx < _intermediateStops.length - 1
                              ? () => _moveIntermediateStop(intermediateIdx, 1)
                              : null,
                      icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                    ),
                  ],
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Edit stop',
                    onPressed: () => _editStopAt(index),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 17,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  if (!isStart && !isEnd)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove stop',
                      onPressed: () => _removeIntermediateStop(intermediateIdx),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 17,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricColumn({required String label, required String value}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.2,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}


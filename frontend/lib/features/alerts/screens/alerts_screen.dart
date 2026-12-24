import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/parent_bottom_navigation.dart';
import '../../children/models/child_model.dart';
import '../../children/services/children_service.dart';
import '../../history/screens/journey_history_screen.dart';
import '../../home/screens/home_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../tracking/models/trip_event.dart';
import '../../tracking/screens/live_tracking_screen.dart';
import '../../tracking/services/bus_tracking_service.dart';
import '../../tracking/services/tracking_api_service.dart';
import '../../tracking/services/trip_id_for_child.dart';

class AlertsScreen extends StatefulWidget {
  final ChildModel? initialChild;

  const AlertsScreen({super.key, this.initialChild});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final ChildrenService _childrenService = ChildrenService();
  final BusTrackingService _trackingService = BusTrackingService();
  final TrackingApiService _apiService = TrackingApiService();

  StreamSubscription<List<ChildModel>>? _childrenSubscription;
  StreamSubscription<List<TripEvent>>? _eventsSubscription;
  List<ChildModel> _children = [];
  List<TripEvent> _rtdbEvents = [];
  List<TripEvent> _apiEvents = [];
  List<TripEvent> _events = [];
  ChildModel? _selectedChild;
  String? _childrenError;
  String? _error;
  String? _requestedTripKey;
  int _eventRequestGeneration = 0;
  bool _isChildrenLoading = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedChild = widget.initialChild;
    _subscribeToChildren();
  }

  void _subscribeToChildren() {
    _childrenSubscription = _childrenService.getChildrenStream().listen(
      _onChildrenChanged,
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _childrenError = 'Unable to load your linked children.';
          _isChildrenLoading = false;
          _isLoading = false;
        });
      },
    );
  }

  Future<void> _retryChildrenLoad() async {
    await _childrenSubscription?.cancel();
    if (!mounted) return;
    setState(() {
      _childrenError = null;
      _isChildrenLoading = true;
    });
    _subscribeToChildren();
  }

  void _onChildrenChanged(List<ChildModel> children) {
    if (!mounted) return;
    ChildModel? selected;
    if (children.isNotEmpty) {
      final selectedId = _selectedChild?.id;
      selected = children.firstWhere(
        (child) => child.id == selectedId,
        orElse: () => children.first,
      );
    }

    setState(() {
      _children = children;
      _selectedChild = selected;
      _isChildrenLoading = false;
      _childrenError = null;
      if (children.isEmpty) {
        _eventsSubscription?.cancel();
        _rtdbEvents = [];
        _apiEvents = [];
        _events = [];
        _requestedTripKey = null;
        _eventRequestGeneration++;
        _isLoading = false;
      }
    });

    final selectedTripKey = selected == null
        ? null
        : '${selected.id}:${tripIdForChild(selected)}';
    if (selected != null && _requestedTripKey != selectedTripKey) {
      _loadEvents(selected);
    }
  }

  Future<void> _loadEvents(ChildModel child) async {
    final requestGeneration = ++_eventRequestGeneration;
    final tripId = tripIdForChild(child);
    _requestedTripKey = '${child.id}:$tripId';
    await _eventsSubscription?.cancel();
    _eventsSubscription = null;

    if (tripId == null) {
      setState(() {
        _rtdbEvents = [];
        _apiEvents = [];
        _events = [];
        _error = 'Alerts are not available for this child’s route yet.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _rtdbEvents = [];
      _apiEvents = [];
    });

    // 1. Stream real-time trip events from Firebase Realtime Database
    _eventsSubscription = _trackingService
        .watchTripEvents(tripId)
        .listen(
          (events) {
            if (!mounted || requestGeneration != _eventRequestGeneration) {
              return;
            }
            setState(() {
              _rtdbEvents = events;
              _events = _mergeEvents(_rtdbEvents, _apiEvents);
              _isLoading = false;
              _error = null;
            });
          },
          onError: (_) {
            if (!mounted || requestGeneration != _eventRequestGeneration) {
              return;
            }
            if (_events.isEmpty) {
              setState(() => _isLoading = false);
            }
          },
        );

    // 2. Optionally merge backend events if backend is reachable
    try {
      final events = await _apiService.fetchEvents(tripId);
      if (!mounted || requestGeneration != _eventRequestGeneration) return;
      setState(() {
        _apiEvents = events;
        _events = _mergeEvents(_rtdbEvents, _apiEvents);
        _isLoading = false;
        _error = null;
      });
    } on TrackingApiException catch (error) {
      if (!mounted || requestGeneration != _eventRequestGeneration) return;
      setState(() {
        if (_rtdbEvents.isEmpty) {
          _error = null; // Allow empty live Firebase state without error screen
        }
        _isLoading = false;
      });
      debugPrint('[AlertsScreen] Backend alerts fallback skipped: ${error.message}');
    } catch (_) {
      if (!mounted || requestGeneration != _eventRequestGeneration) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<TripEvent> _mergeEvents(
    List<TripEvent> primary,
    List<TripEvent> secondary,
  ) {
    final seen = <String>{};
    final merged = <TripEvent>[];
    for (final event in [...primary, ...secondary]) {
      final key = event.id.isNotEmpty
          ? event.id
          : '${event.type}_${event.title}_${event.timestamp?.millisecondsSinceEpoch}';
      if (seen.add(key)) {
        merged.add(event);
      }
    }
    merged.sort((left, right) {
      final leftTime = left.timestamp;
      final rightTime = right.timestamp;
      if (leftTime == null) return 1;
      if (rightTime == null) return -1;
      return rightTime.compareTo(leftTime);
    });
    return merged;
  }

  IconData _iconForEventType(String type) {
    switch (type) {
      case 'TRIP_STARTED':
        return Icons.directions_bus_rounded;
      case 'BUS_ARRIVING_NEAR_HOUSE':
        return Icons.home_rounded;
      case 'CHILD_BOARDED':
        return Icons.how_to_reg_rounded;
      case 'TRIP_ENDED':
        return Icons.flag_rounded;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _colorForEventType(String type) {
    switch (type) {
      case 'TRIP_STARTED':
        return const Color(0xFF2563EB);
      case 'BUS_ARRIVING_NEAR_HOUSE':
        return const Color(0xFFD97706);
      case 'CHILD_BOARDED':
        return const Color(0xFF10B981);
      case 'TRIP_ENDED':
        return const Color(0xFF0D6B5D);
      default:
        return const Color(0xFF475569);
    }
  }

  String _formatTime(DateTime? timestamp) {
    if (timestamp == null) return 'Time unavailable';
    final local = timestamp.toLocal().toString();
    return local.length >= 16 ? local.substring(0, 16) : local;
  }

  void _navigateToTab(int index) {
    if (index == 3) return;
    if (index == 0) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    final child = _selectedChild;
    final Widget destination = switch (index) {
      1 => LiveTrackingScreen(initialChild: child),
      2 => JourneyHistoryScreen(initialChild: child?.name),
      4 => const ProfileScreen(),
      _ => HomeScreen(),
    };
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => destination));
  }

  @override
  void dispose() {
    _childrenSubscription?.cancel();
    _eventsSubscription?.cancel();
    _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF9),
      appBar: AppBar(
        title: const Text('Alerts'),
        backgroundColor: Colors.white,
      ),
      body: Column(
        children: [
          if (_children.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: DropdownButtonFormField<ChildModel>(
                value: _selectedChild,
                decoration: const InputDecoration(
                  labelText: 'Child',
                  filled: true,
                  border: OutlineInputBorder(),
                ),
                items: _children
                    .map(
                      (child) => DropdownMenuItem(
                        value: child,
                        child: Text('${child.name} · ${child.route}'),
                      ),
                    )
                    .toList(),
                onChanged: (child) {
                  if (child == null) return;
                  setState(() => _selectedChild = child);
                  _loadEvents(child);
                },
              ),
            ),
          Expanded(
            child: _isChildrenLoading
                ? const Center(child: CircularProgressIndicator())
                : _children.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _childrenError ??
                                'Link a child to see their trip alerts.',
                            textAlign: TextAlign.center,
                          ),
                          if (_childrenError != null) ...[
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _retryChildrenLoad,
                              child: const Text('Retry'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _selectedChild == null
                                ? null
                                : () => _loadEvents(_selectedChild!),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _events.isEmpty
                ? const Center(
                    child: Text('No trip updates are available yet.'),
                  )
                : RefreshIndicator(
                    onRefresh: () => _loadEvents(_selectedChild!),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _events.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final event = _events[index];
                        final badgeColor = _colorForEventType(event.type);
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: badgeColor.withValues(alpha: 0.14),
                              child: Icon(
                                _iconForEventType(event.type),
                                color: badgeColor,
                              ),
                            ),
                            title: Text(
                              event.title,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              [
                                if (event.description.isNotEmpty)
                                  event.description,
                                _formatTime(event.timestamp),
                              ].join('\n'),
                            ),
                            isThreeLine: event.description.isNotEmpty,
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: ParentBottomNavigation(
        currentIndex: 3,
        onTap: _navigateToTab,
      ),
    );
  }
}

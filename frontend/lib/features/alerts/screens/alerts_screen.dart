import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../children/models/child_model.dart';
import '../../children/services/children_service.dart';
import '../../history/screens/journey_history_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../tracking/screens/live_tracking_screen.dart';
import '../models/alert_model.dart';

class AlertsScreen extends StatefulWidget {
  final String? initialChild;

  const AlertsScreen({super.key, this.initialChild});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final ChildrenService _childrenService = ChildrenService();
  String _selectedTab = 'All';
  late String _selectedChild;

  List<String> _childOptions = ['All Children'];
  List<ChildModel> _children = [];
  List<AlertModel> _alerts = [];
  final Set<String> _dismissedIds = {};
  final Set<String> _localReadIds = {};
  StreamSubscription<List<ChildModel>>? _childrenSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _alertsSub;

  @override
  void initState() {
    super.initState();
    _selectedChild = widget.initialChild ?? 'All Children';
    _alerts = _getSampleAlerts();
    _subscribeToLiveData();
  }

  @override
  void dispose() {
    _childrenSub?.cancel();
    _alertsSub?.cancel();
    super.dispose();
  }

  void _subscribeToLiveData() {
    _childrenSub = _childrenService.getChildrenStream().listen((children) {
      if (!mounted) return;
      setState(() {
        _children = children;
        final names = children.map((c) => c.name).toSet().toList();
        _childOptions = ['All Children', ...names];
        if (!_childOptions.contains(_selectedChild)) {
          _selectedChild = 'All Children';
        }
      });
    });

    _alertsSub = FirebaseFirestore.instance
        .collection('alerts')
        .orderBy('timestamp', descending: true)
        .limit(40)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final childNames = _children.map((c) => c.name.toLowerCase()).toSet();
      final childTripIds = _children.map((c) {
        final m = RegExp(r'(\d{1,2})').firstMatch(c.route.toLowerCase());
        return m != null ? 'route_${m.group(1)!.padLeft(2, '0')}' : 'route_07';
      }).toSet();

      final liveAlerts = <AlertModel>[];
      for (final doc in snapshot.docs) {
        if (_dismissedIds.contains(doc.id)) continue;
        final data = doc.data();
        final alertParentId = (data['parentId'] as String? ?? '').trim();
        final alertChildName = (data['childName'] as String? ?? '').trim();
        final alertTripId = (data['tripId'] as String? ?? '').trim();
        final type = (data['type'] as String? ?? 'general').toLowerCase();

        // Filter: show alerts belonging to this parent, matching one of their children,
        // or route-wide delays/emergencies on their child's route (or any if no children linked yet)
        final belongsToParent = alertParentId.isNotEmpty && alertParentId == uid;
        final matchesChildName = alertChildName.isNotEmpty &&
            childNames.contains(alertChildName.toLowerCase());
        final isRouteWideEvent = (type == 'delay' || type == 'emergency') &&
            (childTripIds.isEmpty || childTripIds.contains(alertTripId));

        if (!belongsToParent && !matchesChildName && !isRouteWideEvent) {
          continue;
        }

        final ts = data['timestamp'];
        final dt = ts is Timestamp ? ts.toDate().toLocal() : DateTime.now();
        final isRead = (data['isRead'] as bool? ?? false) || _localReadIds.contains(doc.id);

        liveAlerts.add(
          AlertModel(
            id: doc.id,
            childName: alertChildName.isNotEmpty
                ? alertChildName
                : (_children.isNotEmpty ? _children.first.name : 'Route Update'),
            title: data['title'] as String? ?? 'Route Update',
            description: data['description'] as String? ?? '',
            timestamp: dt,
            timeFormatted: _formatTimestamp(dt),
            severity: _mapSeverity(data['priority'] as String?, type),
            route: data['route'] as String? ?? 'Route 07',
            vehicleNumber: data['vehicleNumber'] as String?,
            tripId: alertTripId.isNotEmpty ? alertTripId : null,
            isRead: isRead,
            category: (type == 'delay' || type == 'emergency')
                ? 'Delays & Safety'
                : 'Boarding & Drops',
          ),
        );
      }

      setState(() {
        _alerts = liveAlerts.isNotEmpty ? liveAlerts : _getSampleAlerts();
      });
    }, onError: (_) {});
  }

  AlertSeverity _mapSeverity(String? priority, String type) {
    if (type == 'emergency' || priority == 'critical') return AlertSeverity.critical;
    if (type == 'delay' || priority == 'warning' || priority == 'medium') {
      return AlertSeverity.warning;
    }
    if (type == 'dropoff' || priority == 'success') return AlertSeverity.success;
    return AlertSeverity.info;
  }

  String _formatTimestamp(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final ap = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ap';
  }

  List<AlertModel> _getSampleAlerts() {
    return [
      AlertModel(
        id: 'alt_01',
        childName: 'Amaya Silva',
        title: 'Trip Delay Alert (+10 mins)',
        description: 'Route 08 is experiencing heavy congestion near Havelock Town. Expected arrival at school delayed by ~10 minutes.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
        timeFormatted: '7:42 AM',
        severity: AlertSeverity.warning,
        route: 'Route 08',
        vehicleNumber: 'NB-4821',
        tripId: 'trip_001',
        category: 'Delays & Safety',
      ),
      AlertModel(
        id: 'alt_02',
        childName: 'Amaya Silva',
        title: 'Boarded Safely',
        description: 'Amaya boarded bus NB-4821 at Nawala Road stop. Driver verified attendance.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 39)),
        timeFormatted: '7:21 AM',
        severity: AlertSeverity.info,
        route: 'Route 08',
        vehicleNumber: 'NB-4821',
        tripId: 'trip_001',
        category: 'Boarding & Drops',
      ),
      AlertModel(
        id: 'alt_03',
        childName: 'Amaya Silva',
        title: 'Approaching Pickup Stop',
        description: 'School bus is 2 stops away (~4 mins) from your morning pickup location.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 55)),
        timeFormatted: '7:05 AM',
        severity: AlertSeverity.info,
        route: 'Route 08',
        vehicleNumber: 'NB-4821',
        tripId: 'trip_001',
        category: 'Boarding & Drops',
      ),
      AlertModel(
        id: 'alt_04',
        childName: 'Amaya Silva',
        title: 'Morning Journey Cancelled',
        description: 'Fri 14 June morning trip was cancelled by the school operator due to bad weather advisory.',
        timestamp: DateTime.now().subtract(const Duration(days: 2)),
        timeFormatted: 'Fri, 14 June',
        severity: AlertSeverity.critical,
        route: 'Route 08',
        vehicleNumber: 'NB-4821',
        tripId: 'trip_002',
        category: 'Delays & Safety',
      ),
      AlertModel(
        id: 'alt_05',
        childName: 'Kavindu Perera',
        title: 'Safely Dropped Off',
        description: 'Kavindu arrived safely and was dropped off at Central Academy main gate.',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        timeFormatted: 'Yesterday, 7:55 AM',
        severity: AlertSeverity.success,
        route: 'Route 12',
        vehicleNumber: 'WP-7729',
        category: 'Boarding & Drops',
      ),
    ];
  }

  void _markAllAsRead() {
    setState(() {
      for (final a in _alerts) {
        _localReadIds.add(a.id);
      }
      _alerts = _alerts.map((a) => a.copyWith(isRead: true)).toList();
    });
    for (final a in _alerts) {
      if (!a.id.startsWith('alt_')) {
        FirebaseFirestore.instance.collection('alerts').doc(a.id).update({'isRead': true}).catchError((_) {});
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All alerts marked as read'),
        duration: Duration(seconds: 2),
        backgroundColor: Color(0xFF0D6B5D),
      ),
    );
  }

  void _dismissAlert(String id) {
    setState(() {
      _dismissedIds.add(id);
      _alerts.removeWhere((a) => a.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredAlerts = _alerts.where((alert) {
      if (_selectedChild != 'All Children' && alert.childName != _selectedChild) {
        return false;
      }
      if (_selectedTab == 'All') return true;
      if (_selectedTab == 'Delays & Safety') {
        return alert.category == 'Delays & Safety';
      }
      if (_selectedTab == 'Boarding & Drops') {
        return alert.category == 'Boarding & Drops';
      }
      return true;
    }).toList();

    final unreadCount = _alerts.where((a) => !a.isRead).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Color(0xFF1E293B)),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        title: const Text(
          'Alerts & Notifications',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'Mark read',
                style: TextStyle(
                  color: Color(0xFF0D6B5D),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Child Selection Dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _childOptions.contains(_selectedChild) ? _selectedChild : _childOptions.first,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF64748B)),
                  items: _childOptions.map((child) {
                    return DropdownMenuItem(
                      value: child,
                      child: Row(
                        children: [
                          Icon(
                            Icons.child_care_rounded,
                            size: 20,
                            color: child == 'All Children' ? const Color(0xFF64748B) : const Color(0xFF0D6B5D),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            child,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedChild = val;
                      });
                    }
                  },
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 2. Filter Tabs
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: ['All', 'Delays & Safety', 'Boarding & Drops'].map((tab) {
                  final isSelected = _selectedTab == tab;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedTab = tab;
                        });
                      },
                      child: Container(
                        alignment: Alignment.center,
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : [],
                        ),
                        child: Text(
                          tab,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 14),

            // 3. Alerts List
            Expanded(
              child: filteredAlerts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_off_outlined, size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            'No alerts found',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Everything is running smoothly on route.',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredAlerts.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final alert = filteredAlerts[index];
                        return _buildAlertCard(alert);
                      },
                    ),
            ),
          ],
        ),
      ),

      // 4. Bottom Navigation Bar
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 3, // Alerts tab active
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0D9488),
        unselectedItemColor: const Color(0xFF94A3B8),
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            activeIcon: Icon(Icons.map),
            label: 'Track',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.access_time_rounded),
            activeIcon: Icon(Icons.access_time_filled_rounded),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications_none_rounded),
            activeIcon: Icon(Icons.notifications_rounded),
            label: 'Alerts',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).pop();
          } else if (index == 1) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => const LiveTrackingScreen(),
              ),
            );
          } else if (index == 2) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => JourneyHistoryScreen(
                  initialChild: _selectedChild == 'All Children' ? 'Amaya Silva' : _selectedChild,
                ),
              ),
            );
          } else if (index == 4) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          }
        },
      ),
    );
  }

  Widget _buildAlertCard(AlertModel alert) {
    return Dismissible(
      key: Key(alert.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 24),
      ),
      onDismissed: (_) => _dismissAlert(alert.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: alert.isRead ? const Color(0xFFE2E8F0) : const Color(0xFF0D9488).withValues(alpha: 0.4),
            width: alert.isRead ? 1 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Category badge, child tag & timestamp
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: alert.badgeBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(alert.iconData, size: 14, color: alert.badgeTextColor),
                      const SizedBox(width: 4),
                      Text(
                        alert.category,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: alert.badgeTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    alert.childName,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  alert.timeFormatted,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Title & message
            Text(
              alert.title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: alert.isRead ? FontWeight.w600 : FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              alert.description,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF475569),
                height: 1.35,
              ),
            ),

            const SizedBox(height: 12),

            // Bottom actions row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.alt_route_rounded, size: 15, color: Color(0xFF0D9488)),
                    const SizedBox(width: 4),
                    Text(
                      '${alert.route} • ${alert.vehicleNumber ?? "NB-4821"}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0D9488),
                      ),
                    ),
                  ],
                ),

                Row(
                  children: [
                    // Quick Action: Map or History
                    InkWell(
                      onTap: () {
                        if (alert.category == 'Delays & Safety') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LiveTrackingScreen(),
                            ),
                          );
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => JourneyHistoryScreen(initialChild: alert.childName),
                            ),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2F4F0),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              alert.category == 'Delays & Safety' ? Icons.map_outlined : Icons.timeline_rounded,
                              size: 13,
                              color: const Color(0xFF0D6B5D),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              alert.category == 'Delays & Safety' ? 'View Map' : 'View Journey',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0D6B5D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


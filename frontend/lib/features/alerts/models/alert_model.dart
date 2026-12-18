import 'package:flutter/material.dart';

enum AlertSeverity {
  critical, // Red (Cancellations, emergencies, safety hazards)
  warning,  // Amber (Delays, route changes)
  info,     // Blue/Teal (Boarding, drops, driver updates)
  success,  // Green (Safe drop-off)
}

class AlertModel {
  final String id;
  final String childName;
  final String title;
  final String description;
  final DateTime timestamp;
  final String timeFormatted;
  final AlertSeverity severity;
  final String route;
  final String? vehicleNumber;
  final String? tripId;
  final bool isRead;
  final String category; // 'Safety', 'Delay', 'Boarding', 'General'

  const AlertModel({
    required this.id,
    required this.childName,
    required this.title,
    required this.description,
    required this.timestamp,
    required this.timeFormatted,
    required this.severity,
    required this.route,
    this.vehicleNumber,
    this.tripId,
    this.isRead = false,
    required this.category,
  });

  AlertModel copyWith({
    String? id,
    String? childName,
    String? title,
    String? description,
    DateTime? timestamp,
    String? timeFormatted,
    AlertSeverity? severity,
    String? route,
    String? vehicleNumber,
    String? tripId,
    bool? isRead,
    String? category,
  }) {
    return AlertModel(
      id: id ?? this.id,
      childName: childName ?? this.childName,
      title: title ?? this.title,
      description: description ?? this.description,
      timestamp: timestamp ?? this.timestamp,
      timeFormatted: timeFormatted ?? this.timeFormatted,
      severity: severity ?? this.severity,
      route: route ?? this.route,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      tripId: tripId ?? this.tripId,
      isRead: isRead ?? this.isRead,
      category: category ?? this.category,
    );
  }

  Color get badgeBgColor {
    switch (severity) {
      case AlertSeverity.critical:
        return const Color(0xFFFEE2E2);
      case AlertSeverity.warning:
        return const Color(0xFFFEF3C7);
      case AlertSeverity.info:
        return const Color(0xFFE0F2FE);
      case AlertSeverity.success:
        return const Color(0xFFD1FAE5);
    }
  }

  Color get badgeTextColor {
    switch (severity) {
      case AlertSeverity.critical:
        return const Color(0xFFDC2626);
      case AlertSeverity.warning:
        return const Color(0xFFD97706);
      case AlertSeverity.info:
        return const Color(0xFF0284C7);
      case AlertSeverity.success:
        return const Color(0xFF059669);
    }
  }

  IconData get iconData {
    switch (severity) {
      case AlertSeverity.critical:
        return Icons.warning_rounded;
      case AlertSeverity.warning:
        return Icons.access_time_filled_rounded;
      case AlertSeverity.info:
        return Icons.directions_bus_rounded;
      case AlertSeverity.success:
        return Icons.check_circle_rounded;
    }
  }
}


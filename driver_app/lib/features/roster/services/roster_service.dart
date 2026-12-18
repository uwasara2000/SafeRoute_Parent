import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/student_roster_item.dart';

class RosterService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Fallback Roster when no Firestore children documents exist yet
  List<StudentRosterItem> getInitialRoster() {
    return [
      StudentRosterItem(
        id: 'std_01',
        name: 'Amaya Silva',
        grade: 'Grade 5-B',
        stopName: 'Nawala Road stop',
        parentName: 'Dinuka Silva',
        parentContact: '+94 77 123 4567',
        status: 'waiting',
      ),
      StudentRosterItem(
        id: 'std_02',
        name: 'Dineth Silva',
        grade: 'Grade 2-A',
        stopName: 'Nawala Road stop',
        parentName: 'Dinuka Silva',
        parentContact: '+94 77 123 4567',
        status: 'waiting',
      ),
      StudentRosterItem(
        id: 'std_03',
        name: 'Kavindu Perera',
        grade: 'Grade 6-C',
        stopName: 'Open University stop',
        parentName: 'Sunil Perera',
        parentContact: '+94 71 987 6543',
        status: 'waiting',
      ),
      StudentRosterItem(
        id: 'std_04',
        name: 'Senuri Fernando',
        grade: 'Grade 4-D',
        stopName: 'Nugegoda Junction stop',
        parentName: 'Ayesha Fernando',
        parentContact: '+94 76 555 1212',
        status: 'waiting',
      ),
      StudentRosterItem(
        id: 'std_05',
        name: 'Tharindu Jayasuriya',
        grade: 'Grade 7-A',
        stopName: 'Kirulapone stop',
        parentName: 'Rohan Jayasuriya',
        parentContact: '+94 72 345 6789',
        status: 'waiting',
      ),
    ];
  }

  String _mapFirestoreChildStatus(String? raw) {
    final s = (raw ?? '').trim().toUpperCase();
    if (s == 'ON BOARD' || s == 'BOARDED') return 'boarded';
    if (s == 'ARRIVED AT SCHOOL' || s == 'DROPPED OFF' || s == 'DROPPED_OFF') {
      return 'dropped_off';
    }
    if (s == 'ABSENT') return 'absent';
    return 'waiting';
  }

  /// Real-time combined stream of Firestore `children` + `absences`
  Stream<List<StudentRosterItem>> watchRouteRoster({String routeNumber = '07'}) {
    final controller = StreamController<List<StudentRosterItem>>();
    QuerySnapshot<Map<String, dynamic>>? latestChildren;
    QuerySnapshot<Map<String, dynamic>>? latestAbsences;

    void emitCombined() {
      if (controller.isClosed) return;

      final reportedById = <String, String>{};
      final reportedByName = <String, String>{};
      if (latestAbsences != null) {
        for (final doc in latestAbsences!.docs) {
          final data = doc.data();
          final childId = (data['childId'] as String? ?? '').trim();
          final childName = (data['childName'] as String? ?? '').trim().toLowerCase();
          final reason = data['reason'] as String? ?? 'Parent reported absence';
          if (childId.isNotEmpty) reportedById[childId] = reason;
          if (childName.isNotEmpty) reportedByName[childName] = reason;
        }
      }

      final docs = latestChildren?.docs ?? const [];
      // Filter to driver's route first; if none match that route yet, show all registered children
      final matchingDocs = docs.where((d) {
        final route = (d.data()['route'] as String? ?? '').toLowerCase();
        return route.contains(routeNumber.toLowerCase());
      }).toList();

      final sourceDocs = matchingDocs.isNotEmpty ? matchingDocs : docs;

      if (sourceDocs.isNotEmpty) {
        final items = sourceDocs.map((doc) {
          final data = doc.data();
          final name = (data['name'] as String? ?? 'Student').trim();
          final nameKey = name.toLowerCase();
          final absenceReason = reportedById[doc.id] ?? reportedByName[nameKey];
          final rawStatus = _mapFirestoreChildStatus(data['status'] as String?);
          final isAbsent = rawStatus == 'absent' || absenceReason != null;

          return StudentRosterItem(
            id: doc.id,
            name: name,
            grade: data['grade'] as String? ?? 'Grade',
            stopName: data['pickupLocation'] as String? ?? 'Assigned Stop',
            parentName: data['authorizedGuardians'] as String? ?? 'Parent',
            parentContact: data['emergencyContact'] as String? ?? '+94 77 555 0199',
            status: isAbsent ? 'absent' : rawStatus,
            absenceReported: isAbsent,
            absenceReason: absenceReason,
            parentId: data['parentId'] as String? ?? '',
            route: data['route'] as String? ?? 'Route $routeNumber',
            vehicleNumber: data['vehicleNumber'] as String? ?? 'NB-4578',
            isFirestoreRecord: true,
          );
        }).toList();

        controller.add(items);
      } else {
        // Fallback sample roster synced with any reported absences
        final fallback = getInitialRoster().map((student) {
          final key = student.name.trim().toLowerCase();
          if (reportedByName.containsKey(key)) {
            return StudentRosterItem(
              id: student.id,
              name: student.name,
              grade: student.grade,
              stopName: student.stopName,
              parentName: student.parentName,
              parentContact: student.parentContact,
              status: 'absent',
              absenceReported: true,
              absenceReason: reportedByName[key],
            );
          }
          return student;
        }).toList();
        controller.add(fallback);
      }
    }

    final subChildren = _firestore.collection('children').snapshots().listen(
      (snap) {
        latestChildren = snap;
        emitCombined();
      },
      onError: (_) {
        emitCombined();
      },
    );

    final subAbsences = _firestore.collection('absences').snapshots().listen(
      (snap) {
        latestAbsences = snap;
        emitCombined();
      },
      onError: (_) {
        emitCombined();
      },
    );

    controller.onCancel = () async {
      await subChildren.cancel();
      await subAbsences.cancel();
    };

    return controller.stream;
  }

  /// Check absences reported by parents in Firestore (one-shot)
  Future<List<StudentRosterItem>> syncAbsences(List<StudentRosterItem> roster) async {
    try {
      final snapshot = await _firestore.collection('absences').get();
      final reportedNames = <String, String>{};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final childName = data['childName'] as String?;
        final reason = data['reason'] as String? ?? 'Parent reported absence';
        if (childName != null && childName.trim().isNotEmpty) {
          reportedNames[childName.trim().toLowerCase()] = reason;
        }
      }

      return roster.map((student) {
        final key = student.name.trim().toLowerCase();
        if (reportedNames.containsKey(key)) {
          return StudentRosterItem(
            id: student.id,
            name: student.name,
            grade: student.grade,
            stopName: student.stopName,
            parentName: student.parentName,
            parentContact: student.parentContact,
            status: 'absent',
            absenceReported: true,
            absenceReason: reportedNames[key],
            parentId: student.parentId,
            route: student.route,
            vehicleNumber: student.vehicleNumber,
            isFirestoreRecord: student.isFirestoreRecord,
          );
        }
        return student;
      }).toList();
    } catch (_) {
      return roster;
    }
  }

  /// Record boarding / dropoff event in Firestore, update child doc, & notify parent
  Future<void> updateStudentStatus({
    required String tripId,
    required StudentRosterItem student,
    required String newStatus,
  }) async {
    try {
      student.status = newStatus;
      final driverUid = _auth.currentUser?.uid ?? '';
      final isBoarded = newStatus == 'boarded';
      final isDropped = newStatus == 'dropped_off';

      // 1. Add boarding audit record
      await _firestore.collection('boardingEvents').add({
        'tripId': tripId,
        'driverId': driverUid,
        'studentId': student.id,
        'studentName': student.name,
        'parentId': student.parentId,
        'stopName': student.stopName,
        'status': newStatus,
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 2. Update the real `children/{childId}` document so Parent App updates live
      if (student.isFirestoreRecord && student.id.isNotEmpty) {
        final parentFacingStatus = isBoarded
            ? 'ON BOARD'
            : isDropped
                ? 'ARRIVED AT SCHOOL'
                : 'EXPECTED';
        final locationSummary = isBoarded
            ? 'Boarded ${student.vehicleNumber} at ${student.stopName} · updated now'
            : isDropped
                ? 'Dropped off safely · updated now'
                : 'Waiting at ${student.stopName}';

        await _firestore.collection('children').doc(student.id).set({
          'status': parentFacingStatus,
          'lastKnownLocation': locationSummary,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      // 3. Notify Parent via shared `alerts` collection
      if (isBoarded || isDropped) {
        await _firestore.collection('alerts').add({
          'type': isBoarded ? 'boarding' : 'dropoff',
          'audience': 'parent',
          'parentId': student.parentId,
          'childId': student.id,
          'childName': student.name,
          'title': isBoarded ? 'Boarded Safely' : 'Safely Dropped Off',
          'description': isBoarded
              ? '${student.name} boarded bus ${student.vehicleNumber} at ${student.stopName}. Driver verified attendance.'
              : '${student.name} arrived safely and was dropped off at school.',
          'route': student.route,
          'vehicleNumber': student.vehicleNumber,
          'tripId': tripId,
          'priority': isBoarded ? 'info' : 'success',
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {}
  }

  /// Mark all boarded students as safely dropped off at end of trip
  Future<void> completeBusReconciliation({
    required String tripId,
    required List<StudentRosterItem> roster,
    required String driverName,
  }) async {
    try {
      for (final student in roster) {
        if (student.status == 'boarded') {
          await updateStudentStatus(
            tripId: tripId,
            student: student,
            newStatus: 'dropped_off',
          );
        }
      }
      await _firestore.collection('trips').doc(tripId).set({
        'reconciled': true,
        'reconciledBy': driverName,
        'reconciledAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}

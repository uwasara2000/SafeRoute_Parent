class StudentRosterItem {
  final String id;
  final String name;
  final String grade;
  final String stopName;
  final String parentName;
  final String parentContact;
  String status; // 'waiting', 'boarded', 'dropped_off', 'absent'
  final bool absenceReported;
  final String? absenceReason;
  final String parentId;
  final String route;
  final String vehicleNumber;
  final bool isFirestoreRecord;

  StudentRosterItem({
    required this.id,
    required this.name,
    required this.grade,
    required this.stopName,
    required this.parentName,
    required this.parentContact,
    this.status = 'waiting',
    this.absenceReported = false,
    this.absenceReason,
    this.parentId = '',
    this.route = 'Route 07',
    this.vehicleNumber = 'NB-4578',
    this.isFirestoreRecord = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'grade': grade,
    'stopName': stopName,
    'parentName': parentName,
    'parentContact': parentContact,
    'status': status,
    'absenceReported': absenceReported,
    'absenceReason': absenceReason,
    'parentId': parentId,
    'route': route,
    'vehicleNumber': vehicleNumber,
  };

  factory StudentRosterItem.fromMap(Map<String, dynamic> map) => StudentRosterItem(
    id: map['id'] ?? '',
    name: map['name'] ?? '',
    grade: map['grade'] ?? '',
    stopName: map['stopName'] ?? '',
    parentName: map['parentName'] ?? '',
    parentContact: map['parentContact'] ?? '',
    status: map['status'] ?? 'waiting',
    absenceReported: map['absenceReported'] ?? false,
    absenceReason: map['absenceReason'],
    parentId: map['parentId'] ?? '',
    route: map['route'] ?? 'Route 07',
    vehicleNumber: map['vehicleNumber'] ?? 'NB-4578',
    isFirestoreRecord: map['isFirestoreRecord'] ?? false,
  );
}

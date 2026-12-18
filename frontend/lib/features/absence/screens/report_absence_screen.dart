import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../children/models/child_model.dart';

class ReportAbsenceScreen extends StatefulWidget {
  final ChildModel? initialChild;

  const ReportAbsenceScreen({super.key, this.initialChild});

  @override
  State<ReportAbsenceScreen> createState() => _ReportAbsenceScreenState();
}

class _ReportAbsenceScreenState extends State<ReportAbsenceScreen> {
  late String _childName;
  DateTime? _selectedDate;
  String _selectedJourney = 'Both morning and afternoon';
  String _selectedReason = 'Select a reason';
  final TextEditingController _notesController = TextEditingController();

  final List<String> _journeyOptions = [
    'Both morning and afternoon',
    'Morning only (pickup)',
    'Afternoon only (drop-off)',
  ];

  final List<String> _reasonOptions = [
    'Select a reason',
    'Illness / Medical appointment',
    'Family event',
    'Personal leave',
    'School holiday / Not attending',
    'Other reason',
  ];

  @override
  void initState() {
    super.initState();
    _childName = widget.initialChild?.name ?? 'Amaya Silva';
    _selectedDate = DateTime.now();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 60)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0D6B5D),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  String get _formattedDate {
    if (_selectedDate == null) return 'mm/dd/yyyy';
    final month = _selectedDate!.month.toString().padLeft(2, '0');
    final day = _selectedDate!.day.toString().padLeft(2, '0');
    final year = _selectedDate!.year.toString();
    return '$month/$day/$year';
  }

  void _submitAbsence() {
    if (_selectedReason == 'Select a reason') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a reason for absence'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    // Show Confirmation Bottom Sheet
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2F4F0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.check_circle_outline, color: Color(0xFF0D6B5D), size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Confirm Absence Notice',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Absence for $_childName on $_formattedDate will be reported to City School Transport and Driver.',
              style: const TextStyle(fontSize: 14, color: Color(0xFF475569), height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Journey:', _selectedJourney),
                  const SizedBox(height: 6),
                  _buildSummaryRow('Reason:', _selectedReason),
                  if (_notesController.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildSummaryRow('Note:', _notesController.text.trim()),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D6B5D),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx); // Close sheet

                  final child = widget.initialChild;
                  final route = child?.route ?? 'Route 07';
                  final routeMatch = RegExp(r'(\d{1,2})').firstMatch(route.toLowerCase());
                  final tripId = routeMatch != null
                      ? 'route_${routeMatch.group(1)!.padLeft(2, '0')}'
                      : 'route_07';

                  try {
                    final db = FirebaseFirestore.instance;
                    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

                    await db.collection('absences').add({
                      'parentId': uid,
                      'childId': child?.id ?? '',
                      'childName': _childName,
                      'route': route,
                      'vehicleNumber': child?.vehicleNumber ?? 'NB-4578',
                      'date': _formattedDate,
                      'journey': _selectedJourney,
                      'reason': _selectedReason,
                      'note': _notesController.text.trim(),
                      'status': 'reported',
                      'createdAt': FieldValue.serverTimestamp(),
                    });

                    if (child != null && child.id.isNotEmpty) {
                      await db.collection('children').doc(child.id).set({
                        'status': 'ABSENT',
                        'lastKnownLocation': 'Absence reported ($_selectedJourney)',
                        'updatedAt': FieldValue.serverTimestamp(),
                      }, SetOptions(merge: true));
                    }

                    await db.collection('alerts').add({
                      'type': 'absence',
                      'audience': 'driver',
                      'parentId': uid,
                      'childId': child?.id ?? '',
                      'childName': _childName,
                      'title': 'Absence reported',
                      'description':
                          '$_childName will be absent for $_selectedJourney ($_formattedDate). Reason: $_selectedReason',
                      'route': route,
                      'vehicleNumber': child?.vehicleNumber ?? 'NB-4578',
                      'tripId': tripId,
                      'priority': 'info',
                      'isRead': false,
                      'timestamp': FieldValue.serverTimestamp(),
                    });
                  } catch (e) {
                    debugPrint('[ReportAbsenceScreen] Error reporting absence: $e');
                  }

                  if (!mounted) return;
                  navigator.pop(); // Close screen
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Absence reported for $_childName on $_formattedDate'),
                      backgroundColor: const Color(0xFF0D6B5D),
                    ),
                  );
                },
                child: const Text('Confirm and Notify Operator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 70,
          child: Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A), size: 22),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Report Absence',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Info Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2F4F0),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Color(0xFF0D6B5D),
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Before 6:30 AM',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0D6B5D),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Submit before the operator cutoff to update today\'s trip.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF336E65),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. Child Field
              _buildFieldLabel('Child'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  _childName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 3. Date Field
              _buildFieldLabel('Date'),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formattedDate,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: _selectedDate != null ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                        ),
                      ),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: Color(0xFF0F172A),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 4. Journey Field Dropdown
              _buildFieldLabel('Journey'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedJourney,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF64748B)),
                    items: _journeyOptions.map((journey) {
                      return DropdownMenuItem(
                        value: journey,
                        child: Text(
                          journey,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedJourney = val;
                        });
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 5. Reason Field Dropdown
              _buildFieldLabel('Reason'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedReason,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF64748B)),
                    items: _reasonOptions.map((reason) {
                      return DropdownMenuItem(
                        value: reason,
                        child: Text(
                          reason,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: reason == 'Select a reason' ? const Color(0xFF64748B) : const Color(0xFF0F172A),
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedReason = val;
                        });
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 6. Optional notes Field
              _buildFieldLabel('Optional notes'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: TextField(
                  controller: _notesController,
                  maxLines: 4,
                  style: const TextStyle(fontSize: 14.5, color: Color(0xFF0F172A)),
                  decoration: const InputDecoration(
                    hintText: 'Add a short note',
                    hintStyle: TextStyle(fontSize: 14.5, color: Color(0xFF94A3B8)),
                    contentPadding: EdgeInsets.all(14),
                    border: InputBorder.none,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // 7. Review Absence Primary Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D6B5D),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _submitAbsence,
                  child: const Text(
                    'Review Absence',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 8. Cancel Text Button
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D6B5D),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: Color(0xFF0F172A),
      ),
    );
  }
}


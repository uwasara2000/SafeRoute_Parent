import 'package:flutter/material.dart';
import '../../children/models/child_model.dart';

class TransportOperatorScreen extends StatelessWidget {
  final ChildModel? initialChild;

  const TransportOperatorScreen({super.key, this.initialChild});

  @override
  Widget build(BuildContext context) {
    final operatorName = initialChild?.transportOperator.isNotEmpty == true
        ? initialChild!.transportOperator
        : 'City School Transport';
    final route = initialChild?.route.isNotEmpty == true ? initialChild!.route : 'Route 08';
    final vehicle = initialChild?.vehicleNumber.isNotEmpty == true
        ? '${initialChild!.vehicleNumber} · School bus'
        : 'NB-4821 · School bus';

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
          'Transport Operator',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // 1. Operator Avatar Logo
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2F4F0),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.directions_bus_outlined,
                            color: Color(0xFF0D6B5D),
                            size: 32,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. Operator Title & Subtitle
                      Text(
                        operatorName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Authorized school transport provider',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF64748B),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // 3. Information Card with 5 Sections
                      Container(
                        width: double.infinity,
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
                          children: [
                            _buildInfoRow(
                              label: 'Contact number',
                              value: '+94 11 234 5678',
                            ),
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            _buildInfoRow(
                              label: 'Service hours',
                              value: 'Weekdays · 5:30 AM–5:00 PM',
                            ),
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            _buildInfoRow(
                              label: 'Assigned route',
                              value: route,
                            ),
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            _buildInfoRow(
                              label: 'Assigned vehicle',
                              value: vehicle,
                            ),
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            _buildInfoRow(
                              label: 'Driver',
                              value: 'Pradeep Kumara',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Action Buttons at Bottom
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Contact Operator Primary Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D6B5D),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.phone_outlined, size: 20),
                      label: const Text(
                        'Contact Operator',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Dialing City School Transport: +94 11 234 5678'),
                            backgroundColor: Color(0xFF0D6B5D),
                            duration: Duration(seconds: 3),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Report an Issue Secondary Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0D6B5D),
                        side: const BorderSide(color: Color(0xFFD1E5E1), width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        _showReportIssueBottomSheet(context);
                      },
                      child: const Text(
                        'Report an Issue',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow({required String label, required String value}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  void _showReportIssueBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.report_problem_outlined, color: Color(0xFFDC2626), size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Report Transport Issue',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Select an issue to notify dispatch and operator manager:',
              style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            _buildIssueOption(ctx, context, 'Bus delay / missed pickup'),
            _buildIssueOption(ctx, context, 'Driver safety / speed complaint'),
            _buildIssueOption(ctx, context, 'Lost item inside bus'),
            _buildIssueOption(ctx, context, 'Change permanent stop request'),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildIssueOption(BuildContext modalCtx, BuildContext pageCtx, String issue) {
    return InkWell(
      onTap: () {
        Navigator.pop(modalCtx);
        ScaffoldMessenger.of(pageCtx).showSnackBar(
          SnackBar(
            content: Text('Report submitted: "$issue"'),
            backgroundColor: const Color(0xFF0D6B5D),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(issue, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../alerts/screens/alerts_screen.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../children/screens/my_children_screen.dart';
import '../../history/screens/journey_history_screen.dart';
import '../../tracking/screens/live_tracking_screen.dart';
import 'language_settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String? parentName;

  const ProfileScreen({super.key, this.parentName});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late String _displayName;
  late String _email;
  String _phone = '+94 77 555 0199';
  String _homeAddress = 'Nawala Road, Nugegoda';
  String _emergencyContact = '+94 77 555 0199 (Primary)';
  String _selectedLanguage = 'English';
  bool _pushNotifications = true;
  bool _smsAlerts = true;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    _displayName =
        widget.parentName ??
        (user?.displayName != null && user!.displayName!.isNotEmpty
            ? user.displayName!
            : 'Chaduki Amashi');
    _email = user?.email ?? 'parent@gmail.com';

    _loadProfileFromFirestore();
  }

  Future<void> _loadProfileFromFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        final data = doc.data();
        if (data != null) {
          setState(() {
            if (data['fullName'] != null &&
                (data['fullName'] as String).trim().isNotEmpty) {
              _displayName = (data['fullName'] as String).trim();
            }
            if (data['phoneNumber'] != null &&
                (data['phoneNumber'] as String).trim().isNotEmpty) {
              _phone = (data['phoneNumber'] as String).trim();
            }
            if (data['homeAddress'] != null &&
                (data['homeAddress'] as String).trim().isNotEmpty) {
              _homeAddress = (data['homeAddress'] as String).trim();
            }
            if (data['emergencyContact'] != null &&
                (data['emergencyContact'] as String).trim().isNotEmpty) {
              _emergencyContact = (data['emergencyContact'] as String).trim();
            }
            if (data['preferredLanguage'] != null &&
                (data['preferredLanguage'] as String).trim().isNotEmpty) {
              _selectedLanguage = (data['preferredLanguage'] as String).trim();
            }
            if (data['pushNotifications'] != null) {
              _pushNotifications = data['pushNotifications'] as bool;
            }
            if (data['smsAlerts'] != null) {
              _smsAlerts = data['smsAlerts'] as bool;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('[ProfileScreen] Note loading profile: $e');
    }
  }

  Future<void> _saveProfileToFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await user.updateDisplayName(_displayName);
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'fullName': _displayName,
        'phoneNumber': _phone,
        'homeAddress': _homeAddress,
        'emergencyContact': _emergencyContact,
        'preferredLanguage': _selectedLanguage,
        'pushNotifications': _pushNotifications,
        'smsAlerts': _smsAlerts,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint(
        '[ProfileScreen] Profile successfully saved to Cloud Firestore for user: ${user.uid}',
      );
    } catch (e) {
      debugPrint('[ProfileScreen] Note saving profile to Firestore: $e');
    }
  }

  String get _initials {
    final parts = _displayName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return _displayName.isNotEmpty
        ? _displayName.substring(0, 1).toUpperCase()
        : 'CA';
  }

  void _showEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _displayName);
    final phoneCtrl = TextEditingController(text: _phone);
    final addressCtrl = TextEditingController(text: _homeAddress);
    final emergencyCtrl = TextEditingController(text: _emergencyContact);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Edit Profile Details',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Full Name
              _buildModalInput(
                controller: nameCtrl,
                label: 'Full Name',
                icon: Icons.person_outline,
                hint: 'e.g. Chaduki Amashi',
              ),
              const SizedBox(height: 14),

              // Phone Number
              _buildModalInput(
                controller: phoneCtrl,
                label: 'Contact Number',
                icon: Icons.phone_outlined,
                hint: 'e.g. +94 77 555 0199',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),

              // Home Address
              _buildModalInput(
                controller: addressCtrl,
                label: 'Home Address',
                icon: Icons.home_outlined,
                hint: 'e.g. Nawala Road, Nugegoda',
              ),
              const SizedBox(height: 14),

              // Emergency Contact
              _buildModalInput(
                controller: emergencyCtrl,
                label: 'Emergency Contact',
                icon: Icons.contact_emergency_outlined,
                hint: 'e.g. +94 77 555 0199 (Primary)',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 24),

              // Save button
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
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;

                    setState(() {
                      _displayName = nameCtrl.text.trim();
                      _phone = phoneCtrl.text.trim().isNotEmpty
                          ? phoneCtrl.text.trim()
                          : _phone;
                      _homeAddress = addressCtrl.text.trim().isNotEmpty
                          ? addressCtrl.text.trim()
                          : _homeAddress;
                      _emergencyContact = emergencyCtrl.text.trim().isNotEmpty
                          ? emergencyCtrl.text.trim()
                          : _emergencyContact;
                    });

                    Navigator.pop(ctx);

                    // Persist to Firebase
                    await _saveProfileToFirestore();

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Profile details updated and saved successfully!',
                          ),
                          backgroundColor: Color(0xFF0D6B5D),
                        ),
                      );
                    }
                  },
                  child: const Text(
                    'Save Details',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModalInput({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: const TextStyle(
              fontSize: 14.5,
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFF0D6B5D), size: 20),
              hintText: hint,
              hintStyle: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF94A3B8),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Confirm Sign Out',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to log out of Track My Kid?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseAuth.instance.signOut();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              size: 20,
              color: Color(0xFF1E293B),
            ),
            onPressed: () => Navigator.of(context).pop(_displayName),
          ),
          title: const Text(
            'Profile & Settings',
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: _showEditProfileDialog,
              icon: const Icon(
                Icons.edit_outlined,
                color: Color(0xFF0D6B5D),
                size: 18,
              ),
              label: const Text(
                'Edit',
                style: TextStyle(
                  color: Color(0xFF0D6B5D),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Column(
            children: [
              // 1. Profile Header Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD3EBE5),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _initials,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D6B5D),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _email,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: 13,
                                  color: Color(0xFF059669),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Verified Parent Account',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Personal Information Section (Tappable with Edit Icons)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionHeader('PERSONAL INFORMATION'),
                  GestureDetector(
                    onTap: _showEditProfileDialog,
                    child: const Text(
                      'Tap to edit',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0D6B5D),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildTappableInfoTile(
                      icon: Icons.phone_outlined,
                      label: 'Phone Number',
                      value: _phone,
                      onTap: _showEditProfileDialog,
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildTappableInfoTile(
                      icon: Icons.home_outlined,
                      label: 'Home Address',
                      value: _homeAddress,
                      onTap: _showEditProfileDialog,
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildTappableInfoTile(
                      icon: Icons.contact_emergency_outlined,
                      label: 'Emergency Contact',
                      value: _emergencyContact,
                      onTap: _showEditProfileDialog,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 3. Settings & Preferences
              _buildSectionHeader('PREFERENCES & LOCALIZATION'),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    // Language Settings
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2F4F0),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.language_rounded,
                          color: Color(0xFF0D6B5D),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'Language Settings',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        _selectedLanguage,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: Color(0xFF94A3B8),
                      ),
                      onTap: () async {
                        final newLang = await Navigator.of(context)
                            .push<String>(
                              MaterialPageRoute(
                                builder: (_) => LanguageSettingsScreen(
                                  currentLanguage: _selectedLanguage,
                                  onLanguageChanged: (lang) {
                                    setState(() {
                                      _selectedLanguage = lang;
                                    });
                                  },
                                ),
                              ),
                            );
                        if (newLang != null) {
                          setState(() {
                            _selectedLanguage = newLang;
                          });
                          await _saveProfileToFirestore();
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    // Push Notifications Switch
                    SwitchListTile(
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2F4F0),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: Color(0xFF0D6B5D),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'Push Notifications',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Boarding, delays & drop-offs',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      value: _pushNotifications,
                      activeThumbColor: const Color(0xFF0D9488),
                      onChanged: (val) {
                        setState(() {
                          _pushNotifications = val;
                        });
                        _saveProfileToFirestore();
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    // SMS Alerts Switch
                    SwitchListTile(
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2F4F0),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.sms_outlined,
                          color: Color(0xFF0D6B5D),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'SMS Critical Alerts',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Receive backup SMS on delays',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      value: _smsAlerts,
                      activeThumbColor: const Color(0xFF0D9488),
                      onChanged: (val) {
                        setState(() {
                          _smsAlerts = val;
                        });
                        _saveProfileToFirestore();
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 4. Children Management Shortcut
              _buildSectionHeader('CONNECTED CHILDREN'),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2F4F0),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.escalator_warning_rounded,
                      color: Color(0xFF0D6B5D),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Manage Children Profiles',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Add, edit school details & stops',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: Color(0xFF94A3B8),
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const MyChildrenScreen(),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 24),

              // 5. Sign Out Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  label: const Text(
                    'Sign Out of Account',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  onPressed: _confirmLogout,
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),

        // 6. Bottom Navigation Bar with Profile (Tab 4) active
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: 4, // Profile tab active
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
              Navigator.of(context).pop(_displayName);
            } else if (index == 1) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const LiveTrackingScreen()),
              );
            } else if (index == 2) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const JourneyHistoryScreen()),
              );
            } else if (index == 3) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const AlertsScreen()),
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: Color(0xFF94A3B8),
          ),
        ),
      ),
    );
  }

  Widget _buildTappableInfoTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: const Color(0xFF64748B), size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}

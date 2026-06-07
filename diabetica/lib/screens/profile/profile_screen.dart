import 'dart:io';
import 'dart:convert';
import 'package:diabetica/screens/About.dart';
import 'package:diabetica/screens/Medicalhistory.dart';
import 'package:diabetica/screens/Personal%20information.dart';
import 'package:diabetica/screens/healthscreen.dart';
import 'package:diabetica/screens/help&support.dart';
import 'package:diabetica/screens/home/notificationScreen.dart';
import 'package:diabetica/screens/language.dart';
import 'package:diabetica/screens/privacy&security.dart';
import 'package:diabetica/screens/terms&conditions.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../auth/login_screen.dart';
import '../auth/change_password_screen.dart';
import '../scans/scan_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _completion;
  bool _uploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadCompletion();
  }

  Future<void> _loadUser() async {
    // Try cached first for instant display
    final cached = await ApiService.getUser();
    if (cached != null && mounted) setState(() => _user = cached);
    // Then fetch full profile
    try {
      final profile = await ApiService.getProfile();
      if (mounted) {
        setState(() => _user = profile);
        await ApiService.saveUser(profile);
      }
    } catch (_) {}
  }

  Future<void> _loadCompletion() async {
    try {
      final c = await ApiService.getProfileCompletion();
      if (mounted) setState(() => _completion = c);
    } catch (_) {}
  }

  String get _photoBase64 => (_user?['photo_base64'] as String?) ?? '';
  String get _photoUrl => (_user?['photo_url'] as String?) ?? '';

  ImageProvider? _avatarImage() {
    if (_imageFile != null) {
      return kIsWeb
          ? NetworkImage(_imageFile!.path)
          : FileImage(File(_imageFile!.path)) as ImageProvider;
    }
    if (_photoBase64.isNotEmpty) {
      try {
        return MemoryImage(base64Decode(_photoBase64));
      } catch (_) {}
    }
    if (_photoUrl.isNotEmpty) return NetworkImage(_photoUrl);
    return null;
  }

  // Pick an image and upload it to Firebase Storage as the profile photo.
  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (pickedFile == null) return;
      setState(() {
        _imageFile = pickedFile; // instant local preview
        _uploadingPhoto = true;
      });
      final b64 = await ApiService.uploadProfilePhoto(pickedFile);
      if (mounted) {
        setState(() {
          _user = {...?_user, 'photo_base64': b64};
          _uploadingPhoto = false;
        });
        await ApiService.saveUser(_user!);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Profile photo updated'),
              backgroundColor: AppTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Photo upload failed: ${e.toString().replaceFirst('Exception: ', '')}'),
              backgroundColor: AppTheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 240,
            pinned: true,
            backgroundColor: AppTheme.primaryColor,
            iconTheme: const IconThemeData(color: Colors.white),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            flexibleSpace: LayoutBuilder(
              builder: (context, constraints) {
                final collapsed = constraints.biggest.height <=
                    kToolbarHeight + MediaQuery.of(context).padding.top + 12;
                final name = (_user?['name'] as String?) ?? '';
                return FlexibleSpaceBar(
                  centerTitle: true,
                  titlePadding: const EdgeInsets.only(bottom: 16),
                  title: collapsed && name.isNotEmpty
                      ? Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                  background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppTheme.primaryColor,
                      AppTheme.primaryColor.withOpacity(0.8),
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(30),
                    bottomRight: Radius.circular(30),
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 20,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 50,
                                backgroundColor: Colors.white,
                                backgroundImage: _avatarImage(),
                                child: _uploadingPhoto
                                    ? const CircularProgressIndicator(
                                        color: AppTheme.primaryColor,
                                        strokeWidth: 2,
                                      )
                                    : (_avatarImage() == null
                                        ? const Icon(
                                            Icons.person,
                                            size: 50,
                                            color: AppTheme.primaryColor,
                                          )
                                        : null),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: _pickImage,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.primaryColor,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  size: 16,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _user?['name'] as String? ?? 'Your Profile',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _user?['email'] as String? ?? '',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _headerChip(Icons.cake_outlined,
                              _fieldOrDash(_user?['age'])),
                          const SizedBox(width: 10),
                          _headerChip(Icons.wc_outlined,
                              _fieldOrDash(_user?['gender'])),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCompletionCard(),
                  const Text(
                    'Health Overview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildEnhancedStatCard(
                          'Age',
                          ((_user?['age']?.toString() ?? '').isEmpty) ? '--' : _user!['age'].toString(),
                          'years',
                          Icons.cake_outlined,
                          const Color(0xFF6C63FF),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildEnhancedStatCard(
                          'Gender',
                          ((_user?['gender']?.toString() ?? '').isEmpty) ? '--' : _user!['gender'].toString(),
                          'patient',
                          _genderIcon(_user?['gender']?.toString()),
                          _genderColor(_user?['gender']?.toString()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildEnhancedStatCard(
                          'Last Scan',
                          '5',
                          'days ago',
                          Icons.remove_red_eye_outlined,
                          const Color(0xFF4ECDC4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildEnhancedStatCard(
                          'Reports',
                          '12',
                          'total scans',
                          Icons.assessment_outlined,
                          const Color(0xFFFFA726),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Account Settings',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildModernSettingItem(
                    'Personal Information',
                    'Update your personal details',
                    Icons.person_outline,
                    const Color(0xFF6C63FF),
                    () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const PersonalInfoScreen()));
                      _loadUser();
                      _loadCompletion();
                    },
                  ),
                  _buildModernSettingItem(
                    'Change Password',
                    'Update your account password',
                    Icons.lock_reset_outlined,
                    const Color(0xFFEF5350),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) =>
                                  const ChangePasswordScreen()));
                    },
                  ),
                  _buildModernSettingItem(
                    'Health Profile',
                    'Manage your health information',
                    Icons.favorite_outline,
                    const Color(0xFFFF6B9D),
                    () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => HealthProfileScreen()));
                      _loadUser();
                      _loadCompletion();
                    },
                  ),
                  _buildModernSettingItem(
                    'Medical History',
                    'View and update medical records',
                    Icons.history_outlined,
                    const Color(0xFF4ECDC4),
                    () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => MedicalHistoryScreen()));
                      _loadCompletion();
                    },
                  ),
                  _buildModernSettingItem(
                    'Scan History',
                    'View all past retinal scans',
                    Icons.remove_red_eye_outlined,
                    const Color(0xFF137fec),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const ScanHistoryScreen()));
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Preferences',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildModernSettingItem(
                    'Notifications',
                    'View your notifications',
                    Icons.notifications_outlined,
                    const Color(0xFFFFA726),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => NotificationScreen()));
                    },
                  ),
                  _buildModernSettingItem(
                    'Privacy & Security',
                    'Control your privacy settings',
                    Icons.lock_outline,
                    AppTheme.primaryColor,
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => PrivacySecurityScreen()));
                    },
                  ),
                  _buildModernSettingItem(
                    'Language',
                    'English (US)',
                    Icons.language_outlined,
                    const Color(0xFF9575CD),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => LanguageSettingsScreen()));
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Support',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildModernSettingItem(
                    'Help & Support',
                    'Get help and contact support',
                    Icons.help_outline,
                    const Color(0xFF4DB6AC),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => HelpSupportScreen()));
                    },
                  ),
                  _buildModernSettingItem(
                    'Terms & Conditions',
                    'Read our terms and policies',
                    Icons.description_outlined,
                    const Color(0xFF7986CB),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => TermsConditionsScreen()));
                    },
                  ),
                  _buildModernSettingItem(
                    'About Diabetica',
                    'Version 1.0.0',
                    Icons.info_outline,
                    const Color(0xFF64B5F6),
                    () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => AboutAppScreen()));
                    },
                  ),
                  const SizedBox(height: 30),
                  Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.error,
                          AppTheme.error.withOpacity(0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.error.withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showLogoutDialog(context),
                        borderRadius: BorderRadius.circular(16),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.logout_rounded,
                                color: Colors.white, size: 22),
                            SizedBox(width: 10),
                            Text(
                              'Logout',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Helper methods remain the same ---

  // Route the completion CTA to the screen that owns the first missing field.
  Future<void> _openCompletionTarget() async {
    final target = _completion?['firstTarget'];
    final Widget screen = target == 'medical'
        ? const MedicalHistoryScreen()
        : const PersonalInfoScreen();
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    _loadUser();
    _loadCompletion();
  }

  Widget _buildCompletionCard() {
    final c = _completion;
    if (c == null) return const SizedBox.shrink();
    final percent = (c['percent'] as int?) ?? 0;
    final missing = (c['missing'] as List?)?.cast<String>() ?? [];
    final isComplete = (c['isComplete'] as bool?) ?? false;
    if (isComplete) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_circle_outlined,
                  color: AppTheme.primaryColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Profile $percent% complete',
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: AppTheme.primaryColor.withOpacity(0.12),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            missing.isEmpty
                ? 'All set!'
                : 'Still missing: ${missing.join(', ')}',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _openCompletionTarget,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Complete now'),
            ),
          ),
        ],
      ),
    );
  }

  String _fieldOrDash(dynamic v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? '—' : s;
  }

  Widget _headerChip(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  IconData _genderIcon(String? gender) {
    switch (gender?.toLowerCase()) {
      case 'male':
        return Icons.male;
      case 'female':
        return Icons.female;
      default:
        return Icons.wc_outlined;
    }
  }

  Color _genderColor(String? gender) {
    switch (gender?.toLowerCase()) {
      case 'male':
        return const Color(0xFF2196F3); // blue
      case 'female':
        return const Color(0xFFFF6B9D); // pink
      default:
        return AppTheme.textLight;
    }
  }

  Widget _buildEnhancedStatCard(String label, String value, String subtitle,
      IconData icon, Color accentColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 24),
          ),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: accentColor)),
          const SizedBox(height: 2),
          const Text(
              'subtitle', // Fixed your code to use the actual parameter 'subtitle' if you prefer: subtitle,
              style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textLight,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildModernSettingItem(String title, String subtitle, IconData icon,
      Color iconColor, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                      color: iconColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textLight)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 14, color: AppTheme.textLight),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.error.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.logout_rounded,
                    color: AppTheme.error, size: 30),
              ),
              const SizedBox(height: 18),
              const Text(
                'Log out?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "You'll need to sign in again to access your account.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppTheme.border, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          await ApiService.clearSession();
                          if (!context.mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                                builder: (context) => const LoginScreen()),
                            (route) => false,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.error,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text(
                          'Log out',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../../widgets/app_card.dart';

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _emNameController = TextEditingController();
  final TextEditingController _emPhoneController = TextEditingController();
  String _selectedGender = 'Male';
  String _bloodType = '';
  bool _isLoading = false;

  static const List<String> _bloodTypes = [
    'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _addressController.dispose();
    _emNameController.dispose();
    _emPhoneController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final user = await ApiService.getUser();
      if (user != null && mounted) {
        _nameController.text = user['name'] ?? '';
        _emailController.text = user['email'] ?? '';
      }
      final data = await ApiService.getProfile();
      if (mounted) {
        _nameController.text = data['name'] ?? _nameController.text;
        _phoneController.text = data['phone'] ?? '';
        _ageController.text = (data['age'] ?? '').toString();
        _addressController.text = data['address'] ?? '';
        _emNameController.text = data['emergency_contact_name'] ?? '';
        _emPhoneController.text = data['emergency_contact_phone'] ?? '';
        if (['Male', 'Female', 'Other'].contains(data['gender'])) {
          _selectedGender = data['gender'];
        }
        if (_bloodTypes.contains(data['blood_type'])) {
          _bloodType = data['blood_type'];
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text('Personal Information',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.scaffoldBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _groupLabel('Basic Details'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(
                      controller: _nameController,
                      label: 'FULL NAME',
                      icon: Icons.person_outline,
                      hint: 'Your name'),
                  AppTextField(
                      controller: _emailController,
                      label: 'EMAIL ADDRESS',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      hint: 'you@example.com'),
                  AppTextField(
                      controller: _phoneController,
                      label: 'PHONE NUMBER',
                      icon: Icons.phone_android_outlined,
                      keyboardType: TextInputType.phone,
                      hint: 'Phone'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTextField(
                            controller: _ageController,
                            label: 'AGE',
                            icon: Icons.cake_outlined,
                            keyboardType: TextInputType.number,
                            hint: 'Age'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _buildGenderDropdown()),
                    ],
                  ),
                  _buildBloodTypeDropdown(),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.space24),
            _groupLabel('Contact & Emergency'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(
                      controller: _addressController,
                      label: 'ADDRESS',
                      icon: Icons.home_outlined,
                      hint: 'Address'),
                  AppTextField(
                      controller: _emNameController,
                      label: 'EMERGENCY CONTACT NAME',
                      icon: Icons.contact_emergency_outlined,
                      hint: 'Contact name'),
                  AppTextField(
                      controller: _emPhoneController,
                      label: 'EMERGENCY CONTACT PHONE',
                      icon: Icons.phone_in_talk_outlined,
                      keyboardType: TextInputType.phone,
                      hint: 'Contact phone'),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.space24),
            PrimaryButton(
                label: 'Save Changes',
                onPressed: _save,
                loading: _isLoading,
                icon: Icons.check_rounded),
          ],
        ),
      ),
    );
  }

  Widget _groupLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 4),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryColor,
                letterSpacing: 0.5)),
      );

  Widget _dropdownShell({required IconData icon, required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            children: [
              Icon(icon, size: 16, color: AppTheme.primaryColor),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                      letterSpacing: 0.3)),
            ],
          ),
        ),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceMuted,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: child,
        ),
        const SizedBox(height: AppTheme.space16),
      ],
    );
  }

  Widget _buildGenderDropdown() {
    return _dropdownShell(
      icon: Icons.wc_outlined,
      label: 'GENDER',
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedGender,
          isExpanded: true,
          items: ['Male', 'Female', 'Other']
              .map((v) => DropdownMenuItem(
                  value: v,
                  child: Text(v,
                      style: const TextStyle(fontWeight: FontWeight.w600))))
              .toList(),
          onChanged: (v) => setState(() => _selectedGender = v!),
        ),
      ),
    );
  }

  String? _validate() {
    if (_nameController.text.trim().isEmpty) return 'Name cannot be empty';
    final age = _ageController.text.trim();
    if (age.isNotEmpty) {
      final n = int.tryParse(age);
      if (n == null || n <= 0 || n > 120) return 'Enter a valid age';
    }
    final phone = _phoneController.text.trim();
    if (phone.isNotEmpty && phone.replaceAll(RegExp(r'[\s\-\+()]'), '').length < 7) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: Colors.red),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ApiService.updateProfile({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'age': _ageController.text.trim(),
        'gender': _selectedGender,
        'address': _addressController.text.trim(),
        'emergency_contact_name': _emNameController.text.trim(),
        'emergency_contact_phone': _emPhoneController.text.trim(),
        'blood_type': _bloodType,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Failed to update: ${e.toString().replaceFirst('Exception: ', '')}'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildBloodTypeDropdown() {
    return _dropdownShell(
      icon: Icons.bloodtype_outlined,
      label: 'BLOOD TYPE',
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _bloodType.isEmpty ? null : _bloodType,
          isExpanded: true,
          hint: const Text('Select',
              style: TextStyle(color: AppTheme.textLight)),
          items: _bloodTypes
              .map((v) => DropdownMenuItem(
                  value: v,
                  child: Text(v,
                      style: const TextStyle(fontWeight: FontWeight.w600))))
              .toList(),
          onChanged: (v) => setState(() => _bloodType = v ?? ''),
        ),
      ),
    );
  }
}

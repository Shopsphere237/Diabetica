import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../../widgets/app_card.dart';

class MedicalHistoryScreen extends StatefulWidget {
  const MedicalHistoryScreen({super.key});

  @override
  State<MedicalHistoryScreen> createState() => _MedicalHistoryScreenState();
}

class _MedicalHistoryScreenState extends State<MedicalHistoryScreen> {
  // Controllers to capture manual user input
  final TextEditingController _conditionsController = TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _surgeriesController = TextEditingController();
  final TextEditingController _medicationsController = TextEditingController();
  final TextEditingController _diagnosisYearController = TextEditingController();
  String _diabetesType = '';
  bool _isLoading = false;

  static const List<String> _diabetesTypes = [
    'Type 1', 'Type 2', 'Prediabetes', 'Gestational', 'None'
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await ApiService.getMedicalHistory();
      if (mounted) {
        _conditionsController.text = (data['conditions'] as List?)?.join(', ') ?? '';
        _allergiesController.text = (data['allergies'] as List?)?.join(', ') ?? '';
        // _surgeriesController.text = (data['past_surgeries'] as List?)?.join(', ') ?? '';
        _medicationsController.text = (data['medications'] as List?)?.join(', ') ?? '';
        _diagnosisYearController.text = (data['diagnosis_year'] ?? '').toString();
        if (_diabetesTypes.contains(data['diabetes_type'])) {
          _diabetesType = data['diabetes_type'];
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    // Always dispose controllers to prevent memory leaks
    _conditionsController.dispose();
    _allergiesController.dispose();
    // _surgeriesController.dispose();
    _medicationsController.dispose();
    _diagnosisYearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          'Medical History',
          style: TextStyle(
              color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppTheme.scaffoldBg,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Intro banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: AppTheme.primaryColor.withOpacity(0.15)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.medical_information_outlined,
                      color: AppTheme.primaryColor, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Enter your medical details below. This helps provide more accurate insights.',
                      style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                          height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.space24),

            const SectionHeader('Diabetes Details'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bloodtype_outlined,
                          size: 18, color: AppTheme.primaryColor),
                      const SizedBox(width: 8),
                      const Text("Diabetes Type",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonFormField<String>(
                      value: _diabetesType.isEmpty ? null : _diabetesType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Select your diabetes type',
                      ),
                      items: _diabetesTypes
                          .map((v) => DropdownMenuItem(
                              value: v,
                              child: Text(v,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600))))
                          .toList(),
                      onChanged: (v) => setState(() => _diabetesType = v ?? ''),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildManualInputField(
                    label: "Diagnosis Year",
                    hint: "e.g. 2021",
                    controller: _diagnosisYearController,
                    icon: Icons.calendar_today_outlined,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.space24),

            const SectionHeader('Medical Records'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildManualInputField(
                    label: "Chronic Conditions",
                    hint: "e.g. Hypertension, Asthma, Type 2 Diabetes",
                    controller: _conditionsController,
                    icon: Icons.history_edu,
                    maxLines: 3,
                  ),
                  _buildManualInputField(
                    label: "Allergies",
                    hint: "e.g. Penicillin, Peanuts, Pollen",
                    controller: _allergiesController,
                    icon: Icons.warning_amber_rounded,
                    maxLines: 2,
                  ),
                  _buildManualInputField(
                    label: "Current Medications",
                    hint: "e.g. Metformin 500mg, Lisinopril",
                    controller: _medicationsController,
                    icon: Icons.medication,
                    maxLines: 2,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppTheme.space24),

            // Save Button
            _buildSaveButton(),

            const SizedBox(height: 20),
            _buildPrivacyNote(),
          ],
        ),
      ),
    );
  }

  Widget _buildManualInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    int maxLines = 1,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            maxLines: maxLines,
            style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
              filled: true,
              fillColor: AppTheme.surfaceMuted,
              contentPadding: const EdgeInsets.all(16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: AppTheme.primaryColor, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : () async {
          setState(() => _isLoading = true);
          try {
            await ApiService.updateMedicalHistory({
              'diabetes_type': _diabetesType,
              'diagnosis_year': _diagnosisYearController.text.trim(),
              'conditions': _conditionsController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
              'allergies': _allergiesController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
              // 'past_surgeries': _surgeriesController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
              'medications': _medicationsController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
            });
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Medical History saved successfully!'),
                  backgroundColor: Colors.green,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              Navigator.pop(context, true);
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save: $e'),
                  backgroundColor: Colors.red,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } finally {
            if (mounted) setState(() => _isLoading = false);
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: _isLoading 
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Text(
                'Save Medical History',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
      ),
    );
  }

  Widget _buildPrivacyNote() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade500),
        const SizedBox(width: 6),
        Text(
          "Your health data is private and secure",
          style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
        ),
      ],
    );
  }
}

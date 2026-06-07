import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import 'package:diabetica/screens/Personal%20information.dart';
import 'package:diabetica/screens/Medicalhistory.dart';

class HealthProfileScreen extends StatefulWidget {
  const HealthProfileScreen({super.key});

  @override
  State<HealthProfileScreen> createState() => _HealthProfileScreenState();
}

class _HealthProfileScreenState extends State<HealthProfileScreen> {
  String _name = "Loading...";
  String _age = "--";
  String _selectedGender = '--';
  String _diabetesLabel = '—';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadHealthProfile();
  }

  Future<void> _loadHealthProfile() async {
    setState(() => _isLoading = true);
    try {
      final user = await ApiService.getUser();
      if (user != null && mounted) {
        setState(() => _name = user['name'] ?? "Unknown");
      }
      final data = await ApiService.getProfile();
      if (mounted) {
        setState(() {
          _age = (data['age'] ?? '--').toString();
          if (['Male', 'Female', 'Other'].contains(data['gender'])) {
            _selectedGender = data['gender'];
          }
        });
      }
      final med = await ApiService.getMedicalHistory();
      if (mounted) {
        final type = (med['diabetes_type'] ?? '').toString().trim();
        final year = (med['diagnosis_year'] ?? '').toString().trim();
        setState(() {
          if (type.isNotEmpty) {
            _diabetesLabel = year.isNotEmpty ? '$type (since $year)' : type;
          } else {
            _diabetesLabel = 'Not specified';
          }
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Data for the recent reports section
  final List<Map<String, String>> _recentReports = [
    // {'date': 'Oct 12, 2025', 'result': '6.2%', 'type': 'HbA1c Test'},
    // {'date': 'Jan 05, 2026', 'result': '98 mg/dL', 'type': 'Fasting Glucose'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text('Health Profile',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PersonalInfoScreen()));
              _loadHealthProfile();
            },
            icon: const Icon(Icons.edit_outlined,
                size: 18, color: AppTheme.primaryColor),
            label: const Text('Edit',
                style: TextStyle(color: AppTheme.primaryColor)),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle("Basic Clinical Data"),
            _buildReadOnlyField(
                "Patient Name", _name, Icons.person_outline),
            Row(
              children: [
                Expanded(
                    child: _buildReadOnlyField(
                        "Age", _age, Icons.cake_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildReadOnlyField(
                        "Gender", _selectedGender, Icons.wc_outlined)),
              ],
            ),
            const SizedBox(height: 24),
            _buildSectionTitle("Condition Details"),
            _buildDiabetesStatusCard(),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MedicalHistoryScreen()));
                  _loadHealthProfile();
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.primaryColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.edit_note, color: AppTheme.primaryColor),
                label: const Text('Edit Medical Details',
                    style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 24),
            _buildSectionTitle("Recent Laboratory Reports"),
            if (_recentReports.isEmpty)
              _buildNoReports()
            else
              ..._recentReports.map((report) => _buildReportTile(report)),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(title,
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textSecondary)),
    );
  }

  Widget _buildReadOnlyField(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.primaryColor),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textLight,
                      fontWeight: FontWeight.w500)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiabetesStatusCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.medical_information_rounded,
                color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Diabetes Diagnosis",
                    style: TextStyle(fontSize: 12, color: AppTheme.textLight)),
                Text(_diabetesLabel,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const Icon(Icons.medical_information_outlined,
              color: AppTheme.primaryColor, size: 20),
        ],
      ),
    );
  }

  Widget _buildNoReports() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        children: [
          Icon(Icons.science_outlined, size: 36, color: AppTheme.textLight),
          const SizedBox(height: 10),
          const Text(
            "No lab reports available",
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            "Your laboratory results will appear here once added.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppTheme.textLight),
          ),
        ],
      ),
    );
  }

  Widget _buildReportTile(Map<String, String> report) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade50),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(report['type']!,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              Text(report['date']!,
                  style:
                      const TextStyle(fontSize: 12, color: AppTheme.textLight)),
            ],
          ),
          Text(
            report['result']!,
            style: const TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 16),
          ),
        ],
      ),
    );
  }
}

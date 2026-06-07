import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../../utils/data_helper.dart';
import '../../widgets/custom_appbar.dart';
import 'scan_detail_screen.dart';

/// Full history of the user's past retinal scans (newest first), loaded from
/// ApiService.getScans(). Loading / empty / error states + pull-to-refresh.
class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryScreenState();
}

class _ScanHistoryScreenState extends State<ScanHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _scans = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getScans();
      final list = (data['scans'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (mounted) {
        setState(() {
          _scans = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Color _riskColor(String risk) => risk == 'High'
      ? AppTheme.error
      : risk == 'Moderate'
          ? AppTheme.warning
          : AppTheme.success;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: const CustomAppBar(title: 'Scan History'),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppTheme.primaryColor,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor));
    }
    if (_error != null) {
      return _buildMessage(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load scans',
        subtitle: _error!,
        showRetry: true,
      );
    }
    if (_scans.isEmpty) {
      return _buildMessage(
        icon: Icons.remove_red_eye_outlined,
        title: 'No scans yet',
        subtitle: 'Upload your first retinal image to see it here.',
        showRetry: false,
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: _scans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _buildScanCard(_scans[i]),
    );
  }

  // A scrollable wrapper so pull-to-refresh works even when empty/error.
  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool showRetry,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.22),
        Icon(icon, size: 64, color: AppTheme.textLight),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary)),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5)),
        ),
        if (showRetry) ...[
          const SizedBox(height: 20),
          Center(
            child: ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildThumb(String imageB64, double size) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.remove_red_eye, color: AppTheme.primaryColor),
    );
    if (imageB64.isEmpty) return fallback;
    try {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          base64Decode(imageB64),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    } catch (_) {
      return fallback;
    }
  }

  Widget _buildScanCard(Map<String, dynamic> scan) {
    final ml = (scan['ml_result'] as Map?)?.cast<String, dynamic>() ?? {};
    final diagnosisRaw = (scan['diagnosis_label'] as String?) ?? '';
    final diagnosis = diagnosisRaw.isNotEmpty
        ? diagnosisRaw
        : (ml['prediction'] as String? ?? 'Unknown');
    final risk = (scan['risk_level'] as String?) ??
        (ml['risk_level'] as String?) ??
        'Unknown';
    final color = _riskColor(risk);
    final date = DateHelper.formatRaw(scan['scan_date'] as String? ?? '');
    final imageName = (scan['image_name'] as String?) ?? '';
    final imageB64 = (scan['image_base64'] as String?) ?? '';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ScanDetailScreen(scan: scan)),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, spreadRadius: 1),
            ],
          ),
          child: Row(
            children: [
              _buildThumb(imageB64, 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(diagnosis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(date, style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    if (imageName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(imageName,
                          style: TextStyle(fontSize: 11, color: AppTheme.textLight),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Text(risk,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                  ),
                  const SizedBox(height: 6),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppTheme.textLight),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

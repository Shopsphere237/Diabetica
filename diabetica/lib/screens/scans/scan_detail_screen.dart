import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../utils/data_helper.dart';
import '../../widgets/custom_appbar.dart';

/// Read-only detail view for a single past scan, built from its `ml_result`
/// map. Mirrors the analysis report styling (stat cards + metric tiles) but
/// has no image header / PDF — past scans don't carry the original image file.
class ScanDetailScreen extends StatelessWidget {
  final Map<String, dynamic> scan;

  const ScanDetailScreen({super.key, required this.scan});

  // ── Helpers ────────────────────────────────────────────────────────────────
  double _safeDouble(dynamic v, [double fallback = 0.0]) {
    if (v == null) return fallback;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? fallback;
  }

  String _pct(dynamic v, {int decimals = 1}) =>
      '${(_safeDouble(v) * 100).toStringAsFixed(decimals)}%';

  String _fmt(dynamic v, {int decimals = 4}) =>
      _safeDouble(v).toStringAsFixed(decimals);

  Color _riskColor(String risk) => risk == 'High'
      ? AppTheme.error
      : risk == 'Moderate'
          ? AppTheme.warning
          : AppTheme.success;

  @override
  Widget build(BuildContext context) {
    final ml = (scan['ml_result'] as Map?)?.cast<String, dynamic>() ?? {};
    final metrics = (ml['metrics'] as Map?)?.cast<String, dynamic>() ?? {};

    final diagnosisRaw = (scan['diagnosis_label'] as String?) ?? '';
    final diagnosis = diagnosisRaw.isNotEmpty
        ? diagnosisRaw
        : (ml['prediction'] as String? ?? 'Unknown');
    final risk =
        (scan['risk_level'] as String?) ?? (ml['risk_level'] as String?) ?? 'Unknown';
    final riskColor = _riskColor(risk);

    final drProb = _pct(ml['disease_ratio']);
    final confidence = _pct(ml['confidence']);
    final date = DateHelper.formatRaw(scan['scan_date'] as String? ?? '');
    final imageName = (scan['image_name'] as String?) ?? '';
    final imageB64 = (scan['image_base64'] as String?) ?? '';
    final comments = (scan['doctor_comments'] as String?) ?? '';

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: const CustomAppBar(title: 'Scan Details'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageB64.isNotEmpty) ...[
              _buildImage(imageB64),
              const SizedBox(height: 20),
            ],
            _buildHeaderCard(diagnosis, risk, riskColor, date),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: _buildStatCard('DR PROBABILITY', drProb, risk, riskColor, Icons.trending_up)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard('AI CONFIDENCE', confidence, 'Model output', AppTheme.success, Icons.verified)),
            ]),
            const SizedBox(height: 24),
            _buildSectionHeader(Icons.analytics_outlined, 'Model Performance Metrics'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _buildMetricTile('Accuracy', _pct(metrics['accuracy']), Icons.check_circle_outline, AppTheme.success)),
              const SizedBox(width: 12),
              Expanded(child: _buildMetricTile('F1 Score', _fmt(metrics['f1_score']), Icons.balance, const Color(0xFFEA580C))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _buildMetricTile('Sensitivity', _pct(metrics['sensitivity']), Icons.search, const Color(0xFF0891B2))),
              const SizedBox(width: 12),
              Expanded(child: _buildMetricTile('Specificity', _pct(metrics['specificity']), Icons.shield_outlined, const Color(0xFF059669))),
            ]),
            const SizedBox(height: 12),
            _buildMetricTile('Precision', _pct(metrics['precision']), Icons.adjust, const Color(0xFFD97706)),
            const SizedBox(height: 24),
            _buildDetailInfoCard(date, imageName),
            if (comments.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildCommentsCard(comments),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Widgets ──────────────────────────────────────────────────────────────
  Widget _buildImage(String imageB64) {
    final broken = Container(
      height: 240,
      alignment: Alignment.center,
      color: AppTheme.cardBackground,
      child: const Icon(Icons.broken_image_outlined,
          size: 48, color: AppTheme.textLight),
    );
    Widget child;
    try {
      child = Image.memory(
        base64Decode(imageB64),
        fit: BoxFit.contain,
        height: 240,
        width: double.infinity,
        errorBuilder: (_, __, ___) => broken,
      );
    } catch (_) {
      child = broken;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 240,
        width: double.infinity,
        color: Colors.black,
        child: child,
      ),
    );
  }

  Widget _buildHeaderCard(String diagnosis, String risk, Color riskColor, String date) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.remove_red_eye, color: AppTheme.primaryColor, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(diagnosis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.calendar_today, size: 12, color: AppTheme.textLight),
                const SizedBox(width: 6),
                Expanded(child: Text(date, style: TextStyle(fontSize: 12, color: AppTheme.textSecondary))),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 10, color: riskColor),
            const SizedBox(width: 8),
            Text('$risk Risk', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: riskColor)),
          ]),
        ),
      ]),
    );
  }

  Widget _buildStatCard(String label, String value, String subtitle, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textLight, letterSpacing: 0.8)),
        const SizedBox(height: 10),
        Text(value, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: color, height: 1, letterSpacing: -1)),
        const SizedBox(height: 8),
        Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(subtitle, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
        ]),
      ]),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: AppTheme.primaryColor, size: 20),
      ),
      const SizedBox(width: 12),
      Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
    ]);
  }

  Widget _buildMetricTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.15)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textLight, letterSpacing: 0.5),
              overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 10),
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.5)),
      ]),
    );
  }

  Widget _buildDetailInfoCard(String date, String imageName) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Detailed Information',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 16),
        _buildDetailRow('Scan Date', date, Icons.calendar_today),
        const Divider(height: 24),
        _buildDetailRow('Image', imageName.isNotEmpty ? imageName : 'N/A', Icons.image_outlined),
        const Divider(height: 24),
        _buildDetailRow('Analysis Model', 'RetinalNet v3.2', Icons.psychology),
      ]),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 18, color: AppTheme.primaryColor),
      ),
      const SizedBox(width: 14),
      Text(label, style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary, fontWeight: FontWeight.w500)),
      const Spacer(),
      Flexible(child: Text(value, textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary), overflow: TextOverflow.ellipsis)),
    ]);
  }

  Widget _buildCommentsCard(String comments) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.info.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.info.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.comment_outlined, size: 18, color: AppTheme.info),
          const SizedBox(width: 8),
          const Text('Doctor Comments', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        ]),
        const SizedBox(height: 10),
        Text(comments, style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.5)),
      ]),
    );
  }
}

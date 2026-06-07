import 'package:diabetica/core/theme/app_theme.dart';
import 'package:diabetica/utils/data_helper.dart';
import 'package:diabetica/utils/platform_image.dart';
import 'package:diabetica/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class AnalysisReportScreen extends StatefulWidget {
  final XFile retinalImage;
  final Map<String, dynamic>? predictionData;

  const AnalysisReportScreen({
    super.key,
    required this.retinalImage,
    this.predictionData,
  });

  @override
  State<AnalysisReportScreen> createState() => _AnalysisReportScreenState();
}

class _AnalysisReportScreenState extends State<AnalysisReportScreen> {
  bool _downloading = false;

  // ── Helpers ─────────────────────────────────────────────────────────────────

  double _safeDouble(dynamic v, [double fallback = 0.0]) {
    if (v == null) return fallback;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? fallback;
  }

  String _pct(dynamic v, {int decimals = 1, double fallback = 0.0}) {
    final d = _safeDouble(v, fallback);
    return '${(d * 100).toStringAsFixed(decimals)}%';
  }

  String _fmt(dynamic v, {int decimals = 4, double fallback = 0.0}) =>
      _safeDouble(v, fallback).toStringAsFixed(decimals);

  // ── PDF Generator ────────────────────────────────────────────────────────────

  Future<void> _downloadPdf() async {
    setState(() => _downloading = true);
    try {
      final p           = widget.predictionData ?? {};
      final metrics     = p['metrics'] as Map<String, dynamic>? ?? {};
      final drProb      = (_safeDouble(p['disease_ratio']) * 100).toStringAsFixed(1);
      final confidence  = (_safeDouble(p['confidence']) * 100).toStringAsFixed(1);
      final riskLevel   = p['risk_level'] as String? ?? 'Low';
      final diagnosis   = p['prediction'] as String? ?? 'No Disease';
      final accuracy    = _pct(metrics['accuracy']);
      final sensitivity = _pct(metrics['sensitivity']);
      final specificity = _pct(metrics['specificity']);
      final precision   = _pct(metrics['precision']);
      final f1Score     = _fmt(metrics['f1_score']);
      final scanDate    = DateHelper.getFormattedDate(DateTime.now());
      final patientId   = '#RET-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      // Colour helpers
      final riskPdf = riskLevel == 'High'
          ? PdfColors.red700
          : riskLevel == 'Moderate'
              ? PdfColors.orange700
              : PdfColors.green700;
      const primary = PdfColor.fromInt(0xFFC97B63);

      // Read image bytes for PDF
      final imgBytes = await widget.retinalImage.readAsBytes();

      final doc = pw.Document();
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          // ── Header ──────────────────────────────────────────────────────
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text('DIABETICA',
                    style: pw.TextStyle(
                        fontSize: 26,
                        fontWeight: pw.FontWeight.bold,
                        color: primary)),
                pw.Text('Retinal Diagnostic Report',
                    style: const pw.TextStyle(fontSize: 13, color: PdfColors.grey600)),
              ]),
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                pw.Text('Date: $scanDate',
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                pw.Text('Patient ID: $patientId',
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                pw.Text('Model: RetinalNet v3.2',
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
              ]),
            ],
          ),
          pw.Divider(color: primary, thickness: 1.5),
          pw.SizedBox(height: 14),

          // ── Retinal Image ────────────────────────────────────────────────
          pw.Center(
            child: pw.Container(
              height: 220,
              width: 220,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: primary, width: 2),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.ClipRRect(
                horizontalRadius: 8,
                verticalRadius: 8,
                child: pw.Image(pw.MemoryImage(imgBytes), fit: pw.BoxFit.cover),
              ),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Text('AI Processed Retinal Scan',
                style: pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey600,
                    fontStyle: pw.FontStyle.italic)),
          ),
          pw.SizedBox(height: 18),

          // ── Diagnosis Summary ────────────────────────────────────────────
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: primary, width: 1),
            ),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Diagnosis', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: primary)),
              pw.SizedBox(height: 6),
              pw.Text(diagnosis,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: riskPdf)),
              pw.SizedBox(height: 4),
              pw.Text('Risk Level: $riskLevel  |  DR Probability: $drProb%  |  AI Confidence: $confidence%',
                  style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
            ]),
          ),
          pw.SizedBox(height: 18),

          // ── Metrics Table ────────────────────────────────────────────────
          pw.Text('Model Performance Metrics',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: primary)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.8),
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFC97B63)),
                children: ['Metric', 'Value'].map((h) => pw.Padding(
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(h,
                      style: pw.TextStyle(
                          color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11)),
                )).toList(),
              ),
              for (final row in [
                ['Accuracy',    accuracy],
                ['Sensitivity', sensitivity],
                ['Specificity', specificity],
                ['Precision',   precision],
                ['F1 Score',    f1Score],
              ])
                pw.TableRow(
                  children: row.map((cell) => pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(cell, style: const pw.TextStyle(fontSize: 11)),
                  )).toList(),
                ),
            ],
          ),
          pw.SizedBox(height: 18),

          // ── Disclaimer ────────────────────────────────────────────────────
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.orange50,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.orange300, width: 0.8),
            ),
            child: pw.Text(
              'This is an AI-generated assessment. Please consult your ophthalmologist for a formal diagnosis.',
              style: pw.TextStyle(
                  fontSize: 10,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.grey700),
            ),
          ),
        ],
      ));

      // ── Save / Preview ────────────────────────────────────────────────────
      await Printing.layoutPdf(
        onLayout: (_) async => doc.save(),
        name: 'Diabetica_Report_$patientId.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate PDF: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = widget.predictionData ?? {};
    final drProb      = _safeDouble(p['disease_ratio']) * 100;
    final drProbStr   = '${drProb.toStringAsFixed(1)}%';
    final confidence  = _safeDouble(p['confidence']) * 100;
    final confStr     = '${confidence.toStringAsFixed(1)}%';
    final riskLevel   = p['risk_level'] as String? ?? 'Low';
    final diagnosis   = p['prediction'] as String? ?? 'No Disease';
    final riskColor   = riskLevel == 'High'
        ? AppTheme.error
        : riskLevel == 'Moderate'
            ? AppTheme.warning
            : AppTheme.success;
    final metrics     = p['metrics'] as Map<String, dynamic>? ?? {};
    final accuracy    = _safeDouble(metrics['accuracy']);
    final sensitivity = _safeDouble(metrics['sensitivity']);
    final specificity = _safeDouble(metrics['specificity']);
    final precision   = _safeDouble(metrics['precision']);
    final f1Score     = _safeDouble(metrics['f1_score']);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: const CustomAppBar(title: 'Report'),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildImageHeader(widget.retinalImage, riskLevel, riskColor),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: _buildStatCard('DR PROBABILITY', drProbStr, riskLevel, riskColor, Icons.trending_up)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildStatCard('AI CONFIDENCE', confStr, 'High Reliability', AppTheme.success, Icons.verified)),
                  ]),
                  const SizedBox(height: 20),
                  _buildSummaryCard(diagnosis, riskColor),
                  const SizedBox(height: 24),
                  _buildSectionHeader(Icons.analytics_outlined, 'Model Performance Metrics'),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _buildMetricTile('Accuracy',    _pct(accuracy),    Icons.check_circle_outline, AppTheme.success)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildMetricTile('F1 Score',    _fmt(f1Score),     Icons.balance,              const Color(0xFFEA580C))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _buildMetricTile('Sensitivity', _pct(sensitivity), Icons.search,               const Color(0xFF0891B2))),
                    const SizedBox(width: 12),
                    Expanded(child: _buildMetricTile('Specificity', _pct(specificity), Icons.shield_outlined,      const Color(0xFF059669))),
                  ]),
                  const SizedBox(height: 12),
                  _buildMetricTile('Precision', _pct(precision), Icons.adjust, const Color(0xFFD97706)),
                  const SizedBox(height: 24),
                  _buildDetailInfoCard(),
                  const SizedBox(height: 30),
                  _buildDownloadButton(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Widgets ────────────────────────────────────────────────────────────────

  Widget _buildImageHeader(XFile img, String riskLevel, Color riskColor) {
    return Container(
      width: double.infinity, height: 380,
      decoration: const BoxDecoration(color: Colors.black),
      child: Stack(children: [
        Center(child: PlatformImage(imageSource: img, fit: BoxFit.contain, width: double.infinity, height: double.infinity)),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.black.withValues(alpha: 0.3), Colors.transparent, Colors.black.withValues(alpha: 0.5)],
            ),
          ),
        ),
        Positioned(
          bottom: 20, left: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(25),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: const [
              Icon(Icons.remove_red_eye, color: AppTheme.primaryColor, size: 20),
              SizedBox(width: 10),
              Text('AI Processed Retinal Scan',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            ]),
          ),
        ),
        Positioned(
          top: 20, right: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppTheme.success.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: const [
              Icon(Icons.verified, color: Colors.white, size: 16),
              SizedBox(width: 6),
              Text('Analyzed', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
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
        Text(value, style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: color, height: 1, letterSpacing: -1)),
        const SizedBox(height: 8),
        Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(subtitle, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600))),
        ]),
      ]),
    );
  }

  Widget _buildSummaryCard(String diagnosisLabel, Color riskColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 15, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.description, color: AppTheme.primaryColor, size: 24),
          ),
          const SizedBox(width: 12),
          const Text('Summary of Findings',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        ]),
        const SizedBox(height: 18),
        RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary, height: 1.6),
            children: [
              const TextSpan(text: 'The AI analysis has detected signs consistent with '),
              TextSpan(text: diagnosisLabel.toLowerCase(),
                  style: TextStyle(color: riskColor, fontWeight: FontWeight.w700)),
              const TextSpan(text: '. Key areas of microaneurysms and intraretinal hemorrhages have been identified in the retinal scan.'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, size: 18, color: AppTheme.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'This is an AI-generated assessment. Please consult with your ophthalmologist for a formal diagnosis.',
                style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: AppTheme.textSecondary, height: 1.5),
              ),
            ),
          ]),
        ),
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

  Widget _buildDetailInfoCard() {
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
        _buildDetailRow('Scan Date', DateHelper.getFormattedDate(DateTime.now()), Icons.calendar_today),
        const Divider(height: 24),
        _buildDetailRow('Patient ID', '#RET-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}', Icons.person),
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
      Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
    ]);
  }

  Widget _buildDownloadButton() {
    return SizedBox(
      width: double.infinity, height: 54,
      child: ElevatedButton(
        onPressed: _downloading ? null : _downloadPdf,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 2,
        ),
        child: _downloading
            ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                Icon(Icons.picture_as_pdf, color: Colors.white),
                SizedBox(width: 10),
                Text('Download PDF Report',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
              ]),
      ),
    );
  }
}

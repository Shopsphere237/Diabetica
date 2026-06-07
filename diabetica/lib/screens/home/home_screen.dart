import 'dart:convert';
import 'package:diabetica/screens/symptom/symptom_checker_screen.dart';
import 'package:diabetica/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../services/api_service.dart';
import '../analysis/analysis_screen.dart';
import '../scans/scan_history_screen.dart';
import '../scans/scan_detail_screen.dart';
import 'package:diabetica/screens/Personal%20information.dart';
import 'package:diabetica/screens/Medicalhistory.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _dashboard;
  bool _loading = true;
  Map<String, dynamic>? _completion;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadCompletion();
    _maybeShowWelcome();
  }

  /// Public hook so the parent nav can refresh the dashboard when the Home
  /// tab is re-selected (IndexedStack keeps this state alive, so initState
  /// won't re-run on tab switches).
  Future<void> reload() {
    _loadCompletion();
    return _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    try {
      final data = await ApiService.getDashboard();
      if (mounted) setState(() { _dashboard = data; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCompletion() async {
    try {
      final c = await ApiService.getProfileCompletion();
      if (mounted) setState(() => _completion = c);
    } catch (_) {}
  }

  // Route the completion CTA to the screen owning the first missing field.
  Future<void> _openCompletionTarget() async {
    final target = _completion?['firstTarget'];
    final Widget screen = target == 'medical'
        ? const MedicalHistoryScreen()
        : const PersonalInfoScreen();
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    _loadCompletion();
    _loadDashboard();
  }

  // One-time welcome the first time the app is opened.
  Future<void> _maybeShowWelcome() async {
    if (await ApiService.isOnboardingSeen()) return;
    await ApiService.setOnboardingSeen();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Welcome to Diabetica 👋',
              style: TextStyle(fontWeight: FontWeight.w700)),
          content: const Text(
              'Track your retinal scans, check symptoms, and manage your health profile. '
              'Complete your profile to get the most accurate insights.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Got it'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PersonalInfoScreen()));
                _loadCompletion();
                _loadDashboard();
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white),
              child: const Text('Complete profile'),
            ),
          ],
        ),
      );
    });
  }

  String get _userName {
    final user = _dashboard?['user'] as Map?;
    final name = user?['name'] as String? ?? '';
    return name.isNotEmpty ? name.split(' ').first : 'there';
  }

  List<Map<String, dynamic>> get _recentScans {
    final list = _dashboard?['recent_scans'] as List?;
    return list?.cast<Map<String, dynamic>>() ?? [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: const CustomAppBar(title: 'DIABETICA'),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : RefreshIndicator(
              onRefresh: _loadDashboard,
              color: AppTheme.primaryColor,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppTheme.space16, AppTheme.space16, AppTheme.space16, AppTheme.space24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHero(),
                      _buildCompletionBanner(),
                      const SizedBox(height: AppTheme.space24),
                      const SectionHeader('Quick Actions'),
                      _buildAnalysisCard(context),
                      const SizedBox(height: AppTheme.space16),
                      _buildSymptomCheckerCard(context),
                      const SizedBox(height: AppTheme.space24),
                      SectionHeader(
                        'Recent Scans',
                        action: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ScanHistoryScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            'View all',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryColor),
                          ),
                        ),
                      ),
                      _buildRecentScans(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }


  Widget _buildCompletionBanner() {
    final c = _completion;
    if (c == null || _bannerDismissed) return const SizedBox.shrink();
    if ((c['isComplete'] as bool?) ?? false) return const SizedBox.shrink();
    final percent = (c['percent'] as int?) ?? 0;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.account_circle_outlined,
                color: AppTheme.primaryColor, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Complete your profile',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary)),
                  const SizedBox(height: 2),
                  Text('$percent% done — add a few details for better insights.',
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18, color: AppTheme.textLight),
              onPressed: () => setState(() => _bannerDismissed = true),
            ),
            TextButton(
              onPressed: _openCompletionTarget,
              child: const Text('Complete'),
            ),
          ],
        ),
      ),
    );
  }

  /// Premium gradient hero: greeting + today's stats in one card.
  Widget _buildHero() {
    final stats = _dashboard?['stats'] as Map?;
    final latestScan = stats?['latest_scan'] as Map?;
    final mlResult = latestScan?['ml_result'] as Map?;

    final totalScans = stats?['total_scans'] ?? 0;
    final drisk = mlResult != null
        ? '${((mlResult['disease_ratio'] ?? 0) * 100).toStringAsFixed(0)}%'
        : '--';
    final lastScanLabel = latestScan != null ? 'Latest' : 'No scans';
    final aiScore = mlResult != null
        ? '${((mlResult['confidence'] ?? 0) * 100).toStringAsFixed(0)}%'
        : '--';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.space24),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.medical_services,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $_userName 👋',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Let's manage diabetes smartly",
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.85)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space24),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppTheme.space16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppTheme.radius),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('DR Risk', drisk, Icons.visibility),
                _heroDivider(),
                _buildStatItem(lastScanLabel, '$totalScans scans',
                    Icons.access_time),
                _heroDivider(),
                _buildStatItem('AI Score', aiScore, Icons.verified),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() =>
      Container(width: 1, height: 36, color: Colors.white.withOpacity(0.25));

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 22),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.9),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisCard(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AnalysisScreen()),
        );
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              height: 140,
              decoration: const BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppTheme.radiusLg),
                  topRight: Radius.circular(AppTheme.radiusLg),
                ),
              ),
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(AppTheme.radiusLg),
                        topRight: Radius.circular(AppTheme.radiusLg),
                      ),
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.8,
                        colors: [
                          Colors.orange[700]!,
                          Colors.orange[800]!,
                          Colors.orange[900]!,
                          Colors.black,
                        ],
                      ),
                    ),
                  ),
                  Center(
                    child: Icon(
                      Icons.remove_red_eye_outlined,
                      size: 60,
                      color: Colors.white.withOpacity(0.3),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Analyze Retinal Image',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Upload or capture a fundus image for immediate AI-powered screening.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const AnalysisScreen()),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Start Analysis',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSymptomCheckerCard(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SymptomCheckerScreen()),
        );
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              height: 140,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFD4A574), Color(0xFFC19A6B)],
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppTheme.radiusLg),
                  topRight: Radius.circular(AppTheme.radiusLg),
                ),
              ),
              child: Center(
                child: Transform.rotate(
                  angle: -0.05,
                  child: Container(
                    width: 120,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 40,
                          child: Container(
                            width: 40,
                            height: 20,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2C3E50),
                              borderRadius: BorderRadius.only(
                                bottomLeft: Radius.circular(6),
                                bottomRight: Radius.circular(6),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 15,
                          top: 28,
                          child: Text(
                            'Health Statistics',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 15,
                          top: 45,
                          child: Column(
                            children: [
                              for (final w in const [65.0, 65.0, 50.0]) ...[
                                Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                            color: Colors.grey[400]!,
                                            width: 1.5),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                        width: w,
                                        height: 2,
                                        color: Colors.grey[300]),
                                  ],
                                ),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Symptom Checker',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Assess diabetic symptoms and vision changes',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) =>
                                  const SymptomCheckerScreen()),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C3E50),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.fact_check, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Start Assessment',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentScans() {
    if (_recentScans.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade100),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.remove_red_eye_outlined,
                  size: 32, color: AppTheme.primaryColor),
            ),
            const SizedBox(height: 14),
            const Text(
              'No scans yet',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Upload your first retinal image to get started.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return Column(
      children: _recentScans.map((scan) {
        final risk = scan['risk_level'] as String? ?? 'Unknown';
        final mlResult = scan['ml_result'] as Map?;
        final label = mlResult?['prediction'] as String? ?? 'Unknown';
        final date = scan['scan_date'] as String? ?? '';
        final shortDate = date.length >= 10 ? date.substring(0, 10) : date;
        final color = risk == 'High'
            ? AppTheme.error
            : risk == 'Moderate'
                ? AppTheme.warning
                : AppTheme.success;
        final imageB64 = scan['image_base64'] as String? ?? '';
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ScanDetailScreen(scan: scan),
                ),
              );
            },
            child: _buildScanItem(shortDate, label, 'Risk: $risk', color, imageB64),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildScanThumb(String imageB64, double size) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.remove_red_eye, color: AppTheme.primaryColor),
    );
    if (imageB64.isEmpty) return fallback;
    try {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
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

  Widget _buildScanItem(String date, String result, String probability,
      Color statusColor, String imageB64) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        children: [
          _buildScanThumb(imageB64, 50),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  probability,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              result,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

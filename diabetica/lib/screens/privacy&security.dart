import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:diabetica/services/api_service.dart';
import 'package:diabetica/screens/auth/change_password_screen.dart';
import 'package:diabetica/screens/entry/welcome_screen.dart';

class PrivacySecurityScreen extends StatelessWidget {
  const PrivacySecurityScreen({super.key});

  // Real account deletion with loading / error / reauth handling.
  void _showDeleteDialog(BuildContext context) {
    final passwordController = TextEditingController();
    bool loading = false;
    bool needPassword = false;
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          Future<void> doDelete() async {
            setD(() {
              loading = true;
              error = null;
            });
            try {
              if (needPassword) {
                await ApiService.reauthenticate(passwordController.text);
              }
              await ApiService.deleteAccount();
              await ApiService.clearSession();
              if (!ctx.mounted) return;
              Navigator.of(ctx).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                (r) => false,
              );
            } catch (e) {
              final msg = e.toString().replaceFirst('Exception: ', '');
              if (msg.contains('requires-recent-login')) {
                setD(() {
                  needPassword = true;
                  loading = false;
                  error = 'For security, enter your password to confirm.';
                });
              } else {
                setD(() {
                  loading = false;
                  error = msg;
                });
              }
            }
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text("Delete Account?"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                    "This will permanently erase your medical history and profile data. This cannot be undone."),
                if (needPassword) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!,
                      style: const TextStyle(
                          color: Colors.red, fontSize: 13)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: loading ? null : () => Navigator.pop(ctx),
                child: const Text("Cancel",
                    style: TextStyle(color: AppTheme.textSecondary)),
              ),
              TextButton(
                onPressed: loading ? null : doDelete,
                child: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.red))
                    : const Text("Delete",
                        style: TextStyle(
                            color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text('Privacy & Security',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSectionHeader("Account Security"),
          _buildActionTile(
              context,
              "Change Password",
              "Update your login credentials",
              Icons.lock_outline,
              const ChangePasswordScreen()),
          const SizedBox(height: 24),
          _buildSectionHeader("Legal & Privacy"),
          _buildActionTile(
              context,
              "Privacy Policy",
              "How we handle your health data",
              Icons.description_outlined,
              const PrivacyPolicyScreen()),
          _buildActionTile(
              context,
              "Terms of Service",
              "Our agreement with you",
              Icons.gavel_outlined,
              const TermsOfServiceScreen()),
          const SizedBox(height: 48),
          _buildDangerZone(context),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(title,
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textSecondary)),
    );
  }

  Widget _buildActionTile(BuildContext context, String title, String subtitle,
      IconData icon, Widget? targetScreen) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: AppTheme.primaryColor, size: 22),
        ),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 12, color: AppTheme.textLight)),
        trailing: const Icon(Icons.arrow_forward_ios,
            size: 14, color: AppTheme.textLight),
        onTap: () {
          if (targetScreen != null) {
            Navigator.push(
                context, MaterialPageRoute(builder: (context) => targetScreen));
          }
        },
      ),
    );
  }

  Widget _buildDangerZone(BuildContext context) {
    return Column(
      children: [
        const Divider(),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => _showDeleteDialog(context),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              side: const BorderSide(color: Colors.redAccent),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text("Delete Account",
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          "Permanently delete your profile and all medical history.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppTheme.textLight),
        ),
      ],
    );
  }
}

// --- PRIVACY POLICY SCREEN ---
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
          title: const Text("Privacy Policy",
              style: TextStyle(color: AppTheme.textPrimary)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                color: AppTheme.textPrimary, size: 20),
            onPressed: () => Navigator.pop(context),
          )),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextSection("1. Data Collection",
                "We collect health-related data including blood glucose levels and medical history to provide personalized health tracking."),
            _buildTextSection("2. Data Security",
                "All health data is stored using industry-standard encryption. We do not sell your medical data to third parties."),
            _buildTextSection("3. Data Rights",
                "You can request an export of your data or choose to delete it permanently at any time through the security settings."),
          ],
        ),
      ),
    );
  }

  Widget _buildTextSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        Text(content,
            style: const TextStyle(color: AppTheme.textSecondary, height: 1.5)),
      ]),
    );
  }
}

// --- TERMS OF SERVICE SCREEN ---
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
          title: const Text("Terms of Service",
              style: TextStyle(color: AppTheme.textPrimary)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                color: AppTheme.textPrimary, size: 20),
            onPressed: () => Navigator.pop(context),
          )),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Effective Date: February 2026",
                style: TextStyle(color: AppTheme.textLight, fontSize: 12)),
            const SizedBox(height: 20),
            _buildTextSection("1. Service Intent",
                "This app is a tracking tool and does not provide professional medical diagnosis or treatment advice."),
            _buildTextSection("2. User Accuracy",
                "You are responsible for the accuracy of any medical data manually entered into the profile."),
            _buildTextSection("3. Limitation of Liability",
                "The developers are not liable for health outcomes resulting from incorrect data entry or app usage."),
          ],
        ),
      ),
    );
  }

  Widget _buildTextSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        Text(content,
            style: const TextStyle(color: AppTheme.textSecondary, height: 1.5)),
      ]),
    );
  }
}

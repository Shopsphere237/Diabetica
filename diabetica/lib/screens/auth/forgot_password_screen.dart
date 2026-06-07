import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import 'login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // ── State ──────────────────────────────────────────────────────────────────
  int _step = 0; // 0 = enter email, 1 = enter OTP, 2 = new password
  bool _isLoading = false;

  final _emailController       = TextEditingController();
  final _otpController         = TextEditingController();
  final _newPassController     = TextEditingController();
  final _confirmPassController = TextEditingController();

  bool _obscureNew     = true;
  bool _obscureConfirm = true;
  String _resetToken   = '';

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  // ── Step handlers ──────────────────────────────────────────────────────────

  Future<void> _sendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _showError('Please enter a valid email address.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ApiService.forgotPassword(email);
      if (mounted) setState(() { _step = 1; });
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      _showError('Please enter the 6-digit code from your email.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      _resetToken = await ApiService.verifyOtp(_emailController.text.trim(), otp);
      if (mounted) setState(() { _step = 2; });
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final pwd  = _newPassController.text;
    final pwd2 = _confirmPassController.text;
    if (pwd.length < 6) {
      _showError('Password must be at least 6 characters.');
      return;
    }
    if (pwd != pwd2) {
      _showError('Passwords do not match.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ApiService.resetPassword(_resetToken, pwd);
      if (mounted) {
        _showSuccess('Password reset! Please sign in with your new password.');
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          }
        });
      }
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.error),
    );
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.success),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.primaryColor, AppTheme.primaryDark],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── Top bar ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (_step == 0) {
                          Navigator.pop(context);
                        } else {
                          setState(() { _step -= 1; });
                        }
                      },
                      child: Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'RESET PASSWORD',
                      style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700,
                        color: Colors.white, letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
              // ── Step indicator ────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Row(
                  children: List.generate(3, (i) {
                    final active = i <= _step;
                    return Expanded(
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              color: active ? Colors.white : Colors.white.withValues(alpha: 0.3),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700,
                                  color: active ? AppTheme.primaryColor : Colors.white,
                                ),
                              ),
                            ),
                          ),
                          if (i < 2)
                            Expanded(
                              child: Container(
                                height: 2,
                                color: active && i < _step
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 30),
              // ── White card ────────────────────────────────────────────────
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: _step == 0
                          ? _buildEmailStep()
                          : _step == 1
                              ? _buildOtpStep()
                              : _buildNewPasswordStep(),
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

  // ── Step 0: Email ──────────────────────────────────────────────────────────
  Widget _buildEmailStep() {
    return Column(
      key: const ValueKey(0),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Icon(Icons.lock_reset, size: 48, color: AppTheme.primaryColor),
        const SizedBox(height: 16),
        const Text(
          'Forgot Password?',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppTheme.primaryColor),
        ),
        const SizedBox(height: 8),
        Text(
          "Enter your registered email address and we'll send a 6-digit reset code.",
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 36),
        _label('EMAIL ADDRESS'),
        const SizedBox(height: 10),
        _field(
          controller: _emailController,
          hint: 'Enter your email',
          keyboardType: TextInputType.emailAddress,
          icon: Icons.email_outlined,
        ),
        const SizedBox(height: 32),
        _primaryButton('Send Reset Code', _isLoading ? null : _sendOtp),
        const SizedBox(height: 20),
        Center(
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Back to Sign In',
              style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  // ── Step 1: OTP ────────────────────────────────────────────────────────────
  Widget _buildOtpStep() {
    return Column(
      key: const ValueKey(1),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Icon(Icons.mark_email_read_outlined, size: 48, color: AppTheme.primaryColor),
        const SizedBox(height: 16),
        const Text(
          'Check Your Email',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppTheme.primaryColor),
        ),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            style: TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5),
            children: [
              const TextSpan(text: 'We sent a 6-digit code to\n'),
              TextSpan(
                text: _emailController.text.trim(),
                style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        _label('VERIFICATION CODE'),
        const SizedBox(height: 10),
        TextField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          style: const TextStyle(
            fontSize: 28, fontWeight: FontWeight.w700,
            letterSpacing: 12, color: AppTheme.primaryColor,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: '------',
            hintStyle: TextStyle(letterSpacing: 12, fontSize: 28, color: Colors.grey.shade300),
            filled: true,
            fillColor: AppTheme.cardBackground,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: _isLoading ? null : _sendOtp,
            child: Text(
              "Didn't receive it? Resend",
              style: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.8), fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _primaryButton('Verify Code', _isLoading ? null : _verifyOtp),
      ],
    );
  }

  // ── Step 2: New Password ───────────────────────────────────────────────────
  Widget _buildNewPasswordStep() {
    return Column(
      key: const ValueKey(2),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Icon(Icons.lock_open_rounded, size: 48, color: AppTheme.success),
        const SizedBox(height: 16),
        const Text(
          'New Password',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppTheme.primaryColor),
        ),
        const SizedBox(height: 8),
        Text(
          'Set a strong password. It must be at least 6 characters.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 36),
        _label('NEW PASSWORD'),
        const SizedBox(height: 10),
        _passwordField(
          controller: _newPassController,
          hint: '• • • • • • • •',
          obscure: _obscureNew,
          onToggle: () => setState(() => _obscureNew = !_obscureNew),
        ),
        const SizedBox(height: 20),
        _label('CONFIRM PASSWORD'),
        const SizedBox(height: 10),
        _passwordField(
          controller: _confirmPassController,
          hint: '• • • • • • • •',
          obscure: _obscureConfirm,
          onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
        ),
        const SizedBox(height: 36),
        _primaryButton('Reset Password', _isLoading ? null : _resetPassword),
      ],
    );
  }

  // ── Reusable widgets ───────────────────────────────────────────────────────

  Widget _label(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 11, fontWeight: FontWeight.w700,
      color: AppTheme.textSecondary, letterSpacing: 0.8,
    ),
  );

  Widget _field({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    IconData? icon,
  }) =>
      TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: icon != null ? Icon(icon, color: AppTheme.textLight, size: 20) : null,
          filled: true,
          fillColor: AppTheme.cardBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
          ),
        ),
      );

  Widget _passwordField({
    required TextEditingController controller,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
  }) =>
      TextField(
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: AppTheme.cardBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
          ),
          suffixIcon: IconButton(
            icon: Icon(
              obscure ? Icons.visibility_off : Icons.visibility,
              color: AppTheme.textLight,
            ),
            onPressed: onToggle,
          ),
        ),
      );

  Widget _primaryButton(String label, VoidCallback? onPressed) => SizedBox(
    width: double.infinity,
    height: 54,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
      ),
      child: _isLoading
          ? const SizedBox(
              width: 22, height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
            ),
    ),
  );
}

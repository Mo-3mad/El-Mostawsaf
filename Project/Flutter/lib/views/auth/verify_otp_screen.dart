import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import 'create_new_password_screen.dart';

class VerifyOtpScreen extends StatefulWidget {
  final String email;
  final String contextType; // 'forgot_password', 'login_2fa', 'registration'
  final Map<String, dynamic>? registrationData;
  final bool? rememberMe;

  const VerifyOtpScreen({
    super.key, 
    required this.email,
    required this.contextType,
    this.registrationData,
    this.rememberMe,
  });

  @override
  State<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends State<VerifyOtpScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _pulseController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: _buildContent(),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
              child: _buildOtpForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtpForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(),
          const SizedBox(height: 36),
          _buildOtpField(),
          const SizedBox(height: 32),
          _buildVerifyButton(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      children: [
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            return Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.2 + _pulseController.value * 0.1),
                    Colors.white.withValues(alpha: 0.1 + _pulseController.value * 0.05),
                  ],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.1 * _pulseController.value),
                    blurRadius: 20 + _pulseController.value * 15,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(Icons.mark_email_read_rounded, size: 44, color: Colors.white),
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          isAr ? 'تحقق من بريدك الإلكتروني' : 'Check Your Email',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isAr ? 'لقد أرسلنا رمزاً مكوناً من 6 أرقام إلى\n${widget.email}' : 'We\'ve sent a 6-digit code to\n${widget.email}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildOtpField() {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(isAr ? 'رمز التحقق' : 'Verification Code', style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white, fontSize: 13)),
        ),
        TextFormField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          style: const TextStyle(color: Colors.white, fontSize: 18, letterSpacing: 8),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            counterText: '',
            hintText: '• • • • • •',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 18, letterSpacing: 8),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) return isAr ? 'الرجاء إدخال الرمز' : 'Please enter the code';
            if (value.length != 6) return isAr ? 'يجب أن يتكون الرمز من 6 أرقام' : 'Code must be 6 digits';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildVerifyButton() {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: authProvider.isLoading
                ? null
                : const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)]),
            color: authProvider.isLoading ? Colors.white.withValues(alpha: 0.15) : null,
            boxShadow: authProvider.isLoading
                ? []
                : [BoxShadow(color: const Color(0xFF4C1D95).withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: authProvider.isLoading ? null : _handleVerifyOtp,
              borderRadius: BorderRadius.circular(16),
              child: Center(
                child: authProvider.isLoading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.7)),
                        ),
                      )
                    : Text(
                        isAr ? 'تأكيد الرمز' : 'Verify Code',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleVerifyOtp() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final otp = _otpController.text.trim();

    bool success = false;

    if (widget.contextType == 'forgot_password') {
      success = await authProvider.verifyOtp(widget.email, otp);
      if (success) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => CreateNewPasswordScreen(
              email: widget.email,
              otp: otp,
            ),
          ),
        );
        return;
      }
    } else if (widget.contextType == 'login_2fa') {
      success = await authProvider.verifyLogin2FA(
        email: widget.email,
        otp: otp,
        rememberMe: widget.rememberMe ?? false,
      );
      if (success) {
        if (!mounted) return;
        if (authProvider.userProfile?['date_of_birth'] == null) {
          Navigator.pushNamedAndRemoveUntil(context, '/complete-profile', (r) => false);
        } else {
          Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (r) => false);
        }
        return;
      }
    } else if (widget.contextType == 'registration') {
      success = await authProvider.registerWithEmailAndPassword(
        email: widget.email,
        password: widget.registrationData!['password'],
        fullName: widget.registrationData!['fullName'],
        phone: widget.registrationData!['phone'],
        profilePhoto: widget.registrationData!['profilePhoto'],
        rememberMe: widget.rememberMe ?? false,
        otp: otp,
      );
      if (success) {
        if (!mounted) return;
        if (authProvider.userProfile?['date_of_birth'] == null) {
          Navigator.pushNamedAndRemoveUntil(context, '/complete-profile', (r) => false);
        } else {
          Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (r) => false);
        }
        return;
      }
    } else if (widget.contextType == 'setup_2fa') {
      success = await authProvider.verify2FASetupOtp(otp);
      if (success) {
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }
    }

    if (!success) {
      _showErrorDialog(
        authProvider.error ?? (isAr ? 'الرمز غير صحيح أو منتهي الصلاحية. يرجى المحاولة مرة أخرى.' : 'Invalid or expired code. Please try again.'),
      );
    }
  }

  void _showErrorDialog(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

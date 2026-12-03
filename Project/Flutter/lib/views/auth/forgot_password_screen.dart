import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../routes.dart';
import 'verify_otp_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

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
    _emailController.dispose();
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
              child: _buildResetForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResetForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(),
          const SizedBox(height: 36),
          _buildEmailField(),
          const SizedBox(height: 32),
          _buildResetButton(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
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
              child: const Icon(Icons.lock_reset_rounded, size: 44, color: Colors.white),
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          isArabic ? 'نسيت كلمة المرور' : 'Forgot Password',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isArabic
              ? 'أدخل عنوان بريدك الإلكتروني وسنرسل لك رمز التحقق لإعادة تعيين كلمة المرور الخاصة بك'
              : 'Enter your email address and we\'ll send you instructions to reset your password',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildEmailField() {
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            isArabic ? 'البريد الإلكتروني' : 'Email',
            style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white, fontSize: 13),
          ),
        ),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: isArabic ? 'أدخل بريدك الإلكتروني' : 'Enter your email',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
            prefixIcon: Icon(Icons.email_outlined, color: Colors.white.withValues(alpha: 0.7), size: 20),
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
            if (value == null || value.isEmpty) {
              return isArabic ? 'الرجاء إدخال البريد الإلكتروني' : 'Please enter your email';
            }
            if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
              return isArabic ? 'الرجاء إدخال بريد إلكتروني صحيح' : 'Please enter a valid email';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildResetButton() {
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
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
              onTap: authProvider.isLoading ? null : _handlePasswordReset,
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
                        isArabic ? 'إرسال رابط إعادة التعيين' : 'Send Reset Link',
                        style: const TextStyle(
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

  Future<void> _handlePasswordReset() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final email = _emailController.text.trim();
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';

    final success = await authProvider.forgotPassword(email);

    if (success) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => VerifyOtpScreen(
            email: email,
            contextType: 'forgot_password',
          ),
        ),
      );
    } else {
      _showErrorDialog(
        authProvider.error ?? 
        (isArabic 
            ? 'فشل إرسال بريد إعادة التعيين. الرجاء المحاولة مرة أخرى.'
            : 'Failed to send reset email. Please try again.'),
      );
    }
  }

  void _showErrorDialog(String message) {
    final localizations = AppLocalizations.of(context);
    
    bool isEmailNotFound = message.toLowerCase().contains('email not found') || 
                           message.contains('not registered');

    String displayMessage = message;
    if (isEmailNotFound) {
      displayMessage = localizations?.email_not_found ?? 'Email not found';
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(displayMessage),
        backgroundColor: Colors.redAccent.shade700,
        behavior: SnackBarBehavior.floating,
        action: isEmailNotFound
            ? SnackBarAction(
                label: localizations?.register_now ?? 'Register Now',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.pushReplacementNamed(context, AppRoutes.register);
                },
              )
            : null,
      ),
    );
  }
}

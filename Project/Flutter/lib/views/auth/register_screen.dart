import 'dart:ui';
import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:provider/provider.dart';
import '../../core/utils/image_compress.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import 'verify_otp_screen.dart';
import '../../core/utils/helpers.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  String _completePhoneNumber = '';

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptTerms = false;
  File? _imageFile;
  String? _profilePhotoBase64;
  late TapGestureRecognizer _termsRecognizer;
  late TapGestureRecognizer _privacyRecognizer;

  Future<void> _pickImage() async {
    final result = await pickAndCompressImage();
    if (result != null) {
      setState(() {
        _imageFile = result.file;
      });
      _profilePhotoBase64 = result.base64DataUrl;
    }
  }

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()..onTap = _showTermsOfService;
    _privacyRecognizer = TapGestureRecognizer()..onTap = _showPrivacyPolicy;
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

    _animationController.forward();
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _animationController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _showTermsOfService() {
    final isArabic = AppLocalizations.of(context)?.localeName == 'ar';
    _showDocumentDialog(
      title: isArabic ? 'شروط الخدمة' : 'Terms of Service',
      content: isArabic
          ? 'شروط الخدمة لتطبيق المستوصف:\n\n'
              '1. قبول الشروط: باستخدامك هذا التطبيق، فإنك توافق على الالتزام بشروط الخدمة هذه.\n\n'
              '2. الاستخدام الطبي: يقدم التطبيق استشارات ونصائح عامة للرعاية الصحية ولا يعتبر بديلاً للتشخيص الطبي المهني الفوري في الحالات الطارئة.\n\n'
              '3. حسابات المستخدمين: تلتزم بتقديم معلومات صحيحة ودقيقة عند التسجيل للحفاظ على سلامتك.\n\n'
              '4. الخصوصية والأمان: حماية بياناتك الطبية والشخصية هي أولويتنا القصوى وفقاً للمعايير الصحية المعتمدة.'
          : 'Terms of Service for El-Mostawsaf:\n\n'
              '1. Acceptance of Terms: By using this app, you agree to comply with these terms of service.\n\n'
              '2. Medical Disclaimer: The app provides general health information and consultation guidelines, and is not a substitute for immediate professional emergency medical care.\n\n'
              '3. User Accounts: You agree to provide accurate and truthful information upon registration to ensure your safety.\n\n'
              '4. Security & Privacy: We prioritize the safety of your personal and health records in accordance with global healthcare standards.',
    );
  }

  void _showPrivacyPolicy() {
    final isArabic = AppLocalizations.of(context)?.localeName == 'ar';
    _showDocumentDialog(
      title: isArabic ? 'سياسة الخصوصية' : 'Privacy Policy',
      content: isArabic
          ? 'سياسة الخصوصية لتطبيق المستوصف:\n\n'
              '1. جمع البيانات: نقوم بجمع البيانات الحيوية من الأجهزة القابلة للارتداء لغرض تحليلها ومراقبة حالتك الصحية.\n\n'
              '2. مشاركة البيانات: لا يتم مشاركة بياناتك الصحية أو الشخصية مع أي طرف ثالث دون موافقتك الصريحة.\n\n'
              '3. حماية البيانات: نستخدم تقنيات تشفير متطورة لحماية سجلاتك الطبية من الوصول غير المصرح به.\n\n'
              '4. حقوق المستخدم: لديك الحق الكامل في مراجعة بياناتك أو طلب حذف حسابك وسجلاتك في أي وقت.'
          : 'Privacy Policy for El-Mostawsaf:\n\n'
              '1. Data Collection: We collect biological readings from wearable devices for the purpose of health analysis and monitoring.\n\n'
              '2. Data Sharing: Your health data and personal records are never shared with any third party without your explicit consent.\n\n'
              '3. Security Measures: We implement advanced encryption technologies to protect your medical records from unauthorized access.\n\n'
              '4. User Rights: You have the right to access, edit, or request the deletion of your health records and account at any time.',
    );
  }

  void _showDocumentDialog({required String title, required String content}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: const Color(0xFF4C1D95),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Text(
            content,
            style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLocalizations.of(context)?.localeName == 'ar' ? 'إغلاق' : 'Close',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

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
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: _buildRegisterForm(l10n),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterForm(AppLocalizations l10n) {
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
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(l10n),
                    const SizedBox(height: 32),
                    _buildNameField(l10n),
                    const SizedBox(height: 16),
                    _buildEmailField(l10n),
                    const SizedBox(height: 16),
                    _buildPasswordField(l10n),
                    const SizedBox(height: 16),
                    _buildConfirmPasswordField(l10n),
                    const SizedBox(height: 16),
                    _buildPhoneField(l10n),
                    const SizedBox(height: 16),
                    _buildTermsCheckbox(l10n),
                    const SizedBox(height: 28),
                    _buildRegisterButton(l10n),
                    const SizedBox(height: 28),
                    _buildLoginLink(l10n),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Column(
      children: [
        GestureDetector(
          onTap: _pickImage,
          child: Stack(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white.withValues(alpha: 0.25), Colors.white.withValues(alpha: 0.1)],
                  ),
                  shape: BoxShape.circle,
                  image: _imageFile != null
                      ? DecorationImage(
                          image: FileImage(_imageFile!),
                          fit: BoxFit.cover,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.08),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: _imageFile == null
                    ? const Icon(Icons.person_add_outlined, size: 44, color: Colors.white)
                    : null,
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Color(0xFF4C1D95),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.create_account,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.app_subtitle,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildNameField(AppLocalizations l10n) {
    return _buildTextField(
      controller: _nameController,
      label: l10n.full_name,
      hint: l10n.enter_full_name,
      icon: Icons.person_outline,
      textCapitalization: TextCapitalization.words,
      inputFormatters: [CapitalizeWordsFormatter()],
      validator: (value) {
        if (value == null || value.isEmpty) return l10n.please_enter_name;
        return null;
      },
    );
  }

  Widget _buildEmailField(AppLocalizations l10n) {
    return _buildTextField(
      controller: _emailController,
      label: l10n.email,
      hint: l10n.enter_email,
      icon: Icons.email_outlined,
      keyboardType: TextInputType.emailAddress,
      validator: (value) {
        if (value == null || value.isEmpty) return l10n.please_enter_email;
        if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) return l10n.please_enter_valid_email;
        return null;
      },
    );
  }

  Widget _buildPasswordField(AppLocalizations l10n) {
    return _buildTextField(
      controller: _passwordController,
      label: l10n.password,
      hint: l10n.enter_password,
      icon: Icons.lock_outlined,
      obscureText: _obscurePassword,
      suffixIcon: IconButton(
        icon: Icon(_obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white70, size: 20),
        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) return l10n.please_enter_password;
        if (value.length < 8) return l10n.password_min_length;
        return null;
      },
    );
  }

  Widget _buildConfirmPasswordField(AppLocalizations l10n) {
    return _buildTextField(
      controller: _confirmPasswordController,
      label: l10n.confirm_password,
      hint: l10n.confirm_password,
      icon: Icons.lock_clock_outlined,
      obscureText: _obscureConfirmPassword,
      suffixIcon: IconButton(
        icon: Icon(_obscureConfirmPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white70, size: 20),
        onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) return l10n.please_confirm_password;
        if (value != _passwordController.text) return l10n.passwords_dont_match;
        return null;
      },
    );
  }

  Widget _buildPhoneField(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(l10n.phone, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white, fontSize: 13)),
        ),
        IntlPhoneField(
          controller: _phoneController,
          initialCountryCode: 'EG',
          style: const TextStyle(color: Colors.white, fontSize: 15),
          dropdownTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: l10n.enter_phone,
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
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
              borderSide: BorderSide(color: Colors.redAccent.shade400, width: 1.5),
            ),
          ),
          onChanged: (phone) {
            _completePhoneNumber = phone.completeNumber;
          },
          invalidNumberMessage: l10n.invalid_phone,
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white, fontSize: 13)),
        ),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
            prefixIcon: Icon(icon, color: Colors.white.withValues(alpha: 0.7), size: 20),
            suffixIcon: suffixIcon,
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
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildTermsCheckbox(AppLocalizations l10n) {
    final isArabic = l10n.localeName == 'ar';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            height: 24,
            width: 24,
            child: Checkbox(
              value: _acceptTerms,
              onChanged: (value) => setState(() => _acceptTerms = value ?? false),
              fillColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? Colors.white : Colors.transparent),
              checkColor: const Color(0xFF4C1D95),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
                children: [
                  TextSpan(text: isArabic ? 'أوافق على ' : 'I agree to the '),
                  TextSpan(
                    text: isArabic ? 'شروط الخدمة' : 'Terms of Service',
                    recognizer: _termsRecognizer,
                    style: const TextStyle(fontWeight: FontWeight.bold, decoration: TextDecoration.underline, decorationColor: Colors.white54),
                  ),
                  TextSpan(text: isArabic ? ' و ' : ' & '),
                  TextSpan(
                    text: isArabic ? 'سياسة الخصوصية' : 'Privacy Policy',
                    recognizer: _privacyRecognizer,
                    style: const TextStyle(fontWeight: FontWeight.bold, decoration: TextDecoration.underline, decorationColor: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterButton(AppLocalizations l10n) {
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
              onTap: authProvider.isLoading ? null : () => _handleRegister(l10n),
              borderRadius: BorderRadius.circular(16),
              child: Center(
                child: authProvider.isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.person_add_rounded, size: 20, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            l10n.create_account,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoginLink(AppLocalizations l10n) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(l10n.already_have_account, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14)),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Text(
            l10n.sign_in,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
              decorationColor: Colors.white54,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleRegister(AppLocalizations l10n) async {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.please_accept_terms),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.registerInit(
      email: _emailController.text.trim(),
      phone: _completePhoneNumber.isNotEmpty ? _completePhoneNumber : _phoneController.text.trim(),
    );

    if (success) {
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VerifyOtpScreen(
              email: _emailController.text.trim(),
              contextType: 'registration',
              registrationData: {
                'password': _passwordController.text,
                'fullName': _nameController.text.trim(),
                'phone': _completePhoneNumber.isNotEmpty ? _completePhoneNumber : _phoneController.text.trim(),
                'profilePhoto': _profilePhotoBase64,
              },
              rememberMe: true,
            ),
          ),
        );
      }
    } else {
      if (mounted) {
        _showErrorDialog(authProvider.error ?? l10n.registration_failed);
      }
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

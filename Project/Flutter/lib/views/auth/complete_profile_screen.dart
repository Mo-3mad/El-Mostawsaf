import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../routes.dart';
import '../../l10n/app_localizations.dart';
import '../../core/utils/helpers.dart';
import 'package:intl_phone_field/intl_phone_field.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  
  final TextEditingController _dayController = TextEditingController();
  final TextEditingController _monthController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  String? _gender;
  String? _bloodType;
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  
  final TextEditingController _occupationController = TextEditingController();
  String? _maritalStatus;
  final TextEditingController _emergencyNameController = TextEditingController();
  final TextEditingController _emergencyPhoneController = TextEditingController();
  String _completeEmergencyPhone = '';
  final TextEditingController _emergencyRelationController = TextEditingController();
  final TextEditingController _insuranceProviderController = TextEditingController();
  final TextEditingController _insuranceNumberController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  final List<String> _chronicDiseasesList = [];
  final List<String> _allergiesList = [];
  final List<String> _medicationsList = [];

  final TextEditingController _diseaseInputController = TextEditingController();
  final TextEditingController _allergyInputController = TextEditingController();
  final TextEditingController _medicationInputController = TextEditingController();
  
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final List<String> _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
  final List<String> _genders = ['Male', 'Female'];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOut));
    _animationController.forward();
    _loadExistingData();
  }

  void _loadExistingData() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      
      try {
        await profileProvider.loadMedicalHistory(authProvider.userId);
      } catch (_) {}
      
      if (mounted) {
        final history = profileProvider.medicalHistory;
        
        if (authProvider.userBirthDate != null && authProvider.userBirthDate!.isNotEmpty) {
          try {
            final dob = DateTime.parse(authProvider.userBirthDate!);
            _yearController.text = dob.year.toString();
            _monthController.text = dob.month.toString();
            _dayController.text = dob.day.toString();
          } catch (_) {}
        }

        if (history != null) {
          setState(() {
            _heightController.text = history.height?.toString() ?? '';
            _weightController.text = history.weight?.toString() ?? '';
            
            if (history.gender != null && history.gender!.isNotEmpty) {
              final g = history.gender!.toLowerCase();
              _gender = g == 'male' ? 'Male' : (g == 'female' ? 'Female' : null);
            }
            if (_bloodTypes.contains(history.bloodType)) {
              _bloodType = history.bloodType;
            }
            _occupationController.text = history.occupation ?? '';
            if (['single', 'married', 'divorced', 'widowed'].contains(history.maritalStatus)) {
              _maritalStatus = history.maritalStatus;
            }
            _emergencyNameController.text = history.emergencyContactName ?? '';
            _emergencyPhoneController.text = history.emergencyContactPhone ?? '';
            _emergencyRelationController.text = history.emergencyContactRelation ?? '';
            _insuranceProviderController.text = history.insuranceProvider ?? '';
            _insuranceNumberController.text = history.insuranceNumber ?? '';
            _notesController.text = history.notes ?? '';
            
            _chronicDiseasesList.addAll(history.chronicDiseases ?? []);
            _allergiesList.addAll(history.allergies ?? []);
            _medicationsList.addAll(history.currentMedications ?? []);
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _occupationController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _emergencyRelationController.dispose();
    _insuranceProviderController.dispose();
    _insuranceNumberController.dispose();
    _notesController.dispose();
    _diseaseInputController.dispose();
    _allergyInputController.dispose();
    _medicationInputController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState!.validate()) {
      final l10n = AppLocalizations.of(context)!;
      final int? day = int.tryParse(_dayController.text);
      final int? month = int.tryParse(_monthController.text);
      final int? year = int.tryParse(_yearController.text);
      
      if (day == null || month == null || year == null || day < 1 || day > 31 || month < 1 || month > 12 || year < 1900 || year > DateTime.now().year) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.valid_dob_error),
            backgroundColor: Colors.redAccent.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      
      final String formattedDate = '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      final Map<String, dynamic> data = {
        'date_of_birth': formattedDate,
        'gender': _gender?.toLowerCase(),
        'blood_type': _bloodType,
        'height': double.tryParse(_heightController.text),
        'weight': double.tryParse(_weightController.text),
        'occupation': _occupationController.text.trim().isEmpty ? null : _occupationController.text.trim(),
        'marital_status': _maritalStatus,
        'emergency_contact_name': _emergencyNameController.text.trim().isEmpty ? null : _emergencyNameController.text.trim(),
        'emergency_contact_phone': _completeEmergencyPhone.isNotEmpty 
            ? _completeEmergencyPhone 
            : (_emergencyPhoneController.text.trim().isEmpty ? null : _emergencyPhoneController.text.trim()),
        'emergency_contact_relation': _emergencyRelationController.text.trim().isEmpty ? null : _emergencyRelationController.text.trim(),
        'insurance_provider': _insuranceProviderController.text.trim().isEmpty ? null : _insuranceProviderController.text.trim(),
        'insurance_number': _insuranceNumberController.text.trim().isEmpty ? null : _insuranceNumberController.text.trim(),
        'notes': _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        'chronic_diseases': _chronicDiseasesList,
        'allergies': _allergiesList,
        'current_medications': _medicationsList,
      };

      final success = await authProvider.completePatientProfile(data);
      if (success && mounted) {
        AppRoutes.navigateToDashboard(context);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authProvider.error ?? l10n.failed_save_profile),
            backgroundColor: Colors.redAccent.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Widget _buildChipFormSection({
    required BuildContext context,
    required String title,
    required String hintText,
    required List<String> itemsList,
    required TextEditingController inputController,
    required VoidCallback onAdd,
    required Function(String) onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white70),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: inputController,
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [CapitalizeSentencesFormatter()],
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 13,
                  ),
                  hintTextDirection: TextDirection.rtl,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.08),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onFieldSubmitted: (_) => onAdd(),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                onPressed: onAdd,
                icon: const Icon(Icons.add, color: Colors.white),
              ),
            )
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: itemsList.map((item) {
            return Chip(
              label: Text(item, style: const TextStyle(color: Colors.white)),
              backgroundColor: const Color(0xFF4C1D95),
              deleteIcon: const Icon(Icons.close, size: 16, color: Colors.white70),
              onDeleted: () => onRemove(item),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              ),
            );
          }).toList(),
        )
      ],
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
              padding: const EdgeInsets.all(24.0),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Container(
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
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Icon(Icons.health_and_safety_rounded, color: Colors.white, size: 60),
                              const SizedBox(height: 16),
                              Text(
                                l10n.complete_profile_title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.complete_profile_subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 36),
                              
                              // Basic Info
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      controller: _dayController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: _inputDecoration(l10n.day_hint, null),
                                      validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      controller: _monthController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: _inputDecoration(l10n.month_hint, null),
                                      validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: TextFormField(
                                      controller: _yearController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: _inputDecoration(l10n.year_hint, null),
                                      validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                initialValue: _gender,
                                decoration: _inputDecoration(l10n.gender, Icons.person_outline),
                                dropdownColor: const Color(0xFF1E1B4B),
                                style: const TextStyle(color: Colors.white),
                                items: _genders.map((g) => DropdownMenuItem(value: g, child: Text(g == 'Male' ? l10n.male : l10n.female))).toList(),
                                onChanged: (val) => setState(() => _gender = val),
                                validator: (val) => val == null ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                initialValue: _bloodType,
                                decoration: _inputDecoration(l10n.blood_type, Icons.bloodtype_outlined),
                                dropdownColor: const Color(0xFF1E1B4B),
                                style: const TextStyle(color: Colors.white),
                                items: _bloodTypes.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                                onChanged: (val) => setState(() => _bloodType = val),
                                validator: (val) => val == null ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _heightController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: _inputDecoration(l10n.height_cm, null),
                                      validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _weightController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: _inputDecoration(l10n.weight_kg, null),
                                      validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              
                              const Divider(color: Colors.white24),
                              const SizedBox(height: 16),
                              
                              // Professional & Social
                              TextFormField(
                                controller: _occupationController,
                                style: const TextStyle(color: Colors.white),
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [CapitalizeWordsFormatter()],
                                decoration: _inputDecoration(l10n.occupation, Icons.work_outline),
                                validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                initialValue: _maritalStatus,
                                decoration: _inputDecoration(l10n.marital_status, Icons.people_outline),
                                dropdownColor: const Color(0xFF1E1B4B),
                                style: const TextStyle(color: Colors.white),
                                items: [
                                  DropdownMenuItem(value: 'single', child: Text(l10n.single_status)),
                                  DropdownMenuItem(value: 'married', child: Text(l10n.married_status)),
                                  DropdownMenuItem(value: 'divorced', child: Text(l10n.divorced_status)),
                                  DropdownMenuItem(value: 'widowed', child: Text(l10n.widowed_status)),
                                ],
                                onChanged: (val) => setState(() => _maritalStatus = val),
                                validator: (val) => val == null ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 24),

                              const Divider(color: Colors.white24),
                              const SizedBox(height: 16),

                              // Emergency Contact
                              TextFormField(
                                controller: _emergencyNameController,
                                style: const TextStyle(color: Colors.white),
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [CapitalizeWordsFormatter()],
                                decoration: _inputDecoration(l10n.emergency_contact_name, Icons.contact_phone_outlined),
                                validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 16),
                                IntlPhoneField(
                                  controller: _emergencyPhoneController,
                                  keyboardType: TextInputType.phone,
                                  style: const TextStyle(color: Colors.white),
                                  dropdownTextStyle: const TextStyle(color: Colors.white),
                                  decoration: _inputDecoration(l10n.emergency_contact_phone, Icons.phone_android),
                                  initialCountryCode: 'EG',
                                  invalidNumberMessage: l10n.invalid_phone,
                                  onChanged: (phone) {
                                    _completeEmergencyPhone = phone.completeNumber;
                                  },
                                ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _emergencyRelationController,
                                style: const TextStyle(color: Colors.white),
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [CapitalizeWordsFormatter()],
                                decoration: _inputDecoration(l10n.relation, Icons.family_restroom_outlined),
                                validator: (val) => (val == null || val.isEmpty) ? l10n.required_field : null,
                              ),
                              const SizedBox(height: 24),

                              const Divider(color: Colors.white24),
                              const SizedBox(height: 16),

                              // Insurance (Optional)
                              TextFormField(
                                controller: _insuranceProviderController,
                                style: const TextStyle(color: Colors.white),
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [CapitalizeWordsFormatter()],
                                decoration: _inputDecoration("${l10n.insurance_provider} ${l10n.optional_field}", Icons.business_outlined),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _insuranceNumberController,
                                style: const TextStyle(color: Colors.white),
                                decoration: _inputDecoration("${l10n.insurance_number} ${l10n.optional_field}", Icons.featured_play_list_outlined),
                              ),
                              const SizedBox(height: 24),

                              const Divider(color: Colors.white24),
                              const SizedBox(height: 16),

                              // Medical Data (Optional Lists)
                              _buildChipFormSection(
                                context: context,
                                title: "${l10n.chronic_diseases_title} ${l10n.optional_field}",
                                hintText: l10n.chronic_diseases_example,
                                itemsList: _chronicDiseasesList,
                                inputController: _diseaseInputController,
                                onAdd: () {
                                  if (_diseaseInputController.text.trim().isNotEmpty) {
                                    setState(() {
                                      _chronicDiseasesList.add(_diseaseInputController.text.trim());
                                      _diseaseInputController.clear();
                                    });
                                  }
                                },
                                onRemove: (item) {
                                  setState(() {
                                    _chronicDiseasesList.remove(item);
                                  });
                                },
                              ),
                              const SizedBox(height: 24),
                              _buildChipFormSection(
                                context: context,
                                title: "${l10n.food_drug_allergies} ${l10n.optional_field}",
                                hintText: l10n.allergies_example,
                                itemsList: _allergiesList,
                                inputController: _allergyInputController,
                                onAdd: () {
                                  if (_allergyInputController.text.trim().isNotEmpty) {
                                    setState(() {
                                      _allergiesList.add(_allergyInputController.text.trim());
                                      _allergyInputController.clear();
                                    });
                                  }
                                },
                                onRemove: (item) {
                                  setState(() {
                                    _allergiesList.remove(item);
                                  });
                                },
                              ),
                              const SizedBox(height: 24),
                              _buildChipFormSection(
                                context: context,
                                title: "${l10n.current_medications_taken} ${l10n.optional_field}",
                                hintText: l10n.medications_example,
                                itemsList: _medicationsList,
                                inputController: _medicationInputController,
                                onAdd: () {
                                  if (_medicationInputController.text.trim().isNotEmpty) {
                                    setState(() {
                                      _medicationsList.add(_medicationInputController.text.trim());
                                      _medicationInputController.clear();
                                    });
                                  }
                                },
                                onRemove: (item) {
                                  setState(() {
                                    _medicationsList.remove(item);
                                  });
                                },
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                controller: _notesController,
                                maxLines: 3,
                                style: const TextStyle(color: Colors.white),
                                textCapitalization: TextCapitalization.sentences,
                                inputFormatters: [CapitalizeSentencesFormatter()],
                                decoration: _inputDecoration("${l10n.additional_medical_notes} ${l10n.optional_field}", Icons.note_alt_outlined),
                              ),

                              const SizedBox(height: 36),
                              
                              // Submit Button
                              Consumer<AuthProvider>(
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
                                        onTap: authProvider.isLoading ? null : _submit,
                                        borderRadius: BorderRadius.circular(16),
                                        child: Center(
                                          child: authProvider.isLoading
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                  ),
                                                )
                                              : Text(
                                                  l10n.save_btn,
                                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                                ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData? icon) {
    return InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
      prefixIcon: icon != null ? Icon(icon, color: Colors.white.withValues(alpha: 0.6), size: 20) : null,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.08),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}

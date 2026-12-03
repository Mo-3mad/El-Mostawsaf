import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:open_filex/open_filex.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path/path.dart' as p;
import 'package:intl_phone_field/intl_phone_field.dart';
import '../../providers/profile_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/premium_app_bar.dart';
import '../../core/services/database_helper.dart';
import '../../core/services/api_service.dart';
import '../../models/medical_history.dart';
import '../../core/services/pdf_report_service.dart';
import '../../l10n/app_localizations.dart';

class HealthRecordsScreen extends StatefulWidget {
  final bool isActive;
  const HealthRecordsScreen({super.key, this.isActive = false});

  @override
  State<HealthRecordsScreen> createState() => _HealthRecordsScreenState();
}

class _HealthRecordsScreenState extends State<HealthRecordsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _sectionTabController;
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final ApiService _apiService = ApiService();

  // Lists of reports
  List<Map<String, dynamic>> _localAiReports = [];
  List<Map<String, dynamic>> _doctorDiagnoses = [];
  List<Map<String, dynamic>> _patientFiles = [];
  String? _lastUserId;

  // File Picker variables
  File? _selectedFile;
  String? _selectedFileName;
  bool _isPdf = false;
  bool _isAnalyzing = false;
  String _analysisStatus = '';

  // Input Controllers
  final TextEditingController _manualNotesController = TextEditingController();

  // Selected AI Report for viewing details
  Map<String, dynamic>? _activeAiReport;

  Timer? _syncTimer;
  bool _initialFetchDone = false;

  @override
  void initState() {
    super.initState();
    _sectionTabController = TabController(length: 3, vsync: this);
    _sectionTabController.addListener(_handleTabSelection);
    if (widget.isActive) {
      _startSyncTimer();
    }
  }

  void _handleTabSelection() {
    setState(() {});
  }

  void _startSyncTimer() {
    _stopSyncTimer();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (auth.userId.isNotEmpty && widget.isActive) {
        _syncFromBackend(auth.userId);
      }
    });
  }

  void _stopSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  @override
  void didUpdateWidget(HealthRecordsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (!_initialFetchDone && auth.userId.isNotEmpty) {
        _initialFetchDone = true;
        _doInitialFetch(auth.userId);
      } else if (auth.userId.isNotEmpty) {
        _syncFromBackend(auth.userId);
      }
      _startSyncTimer();
    } else if (!widget.isActive && oldWidget.isActive) {
      _stopSyncTimer();
    }
  }

  void _doInitialFetch(String userId) {
    final profile = Provider.of<ProfileProvider>(context, listen: false);

    Future.microtask(() async {
      // 1. Load Local Reports instantly so the UI populates right away
      await _loadLocalAiReports(userId);

      // Load local doctor reports instantly
      final docs = await _dbHelper.getDoctorReports(userId);
      if (mounted) {
        setState(() {
          _doctorDiagnoses = docs;
        });
      }

      // 3. Sync AI reports and doctor notes from backend
      await _syncFromBackend(userId);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = Provider.of<AuthProvider>(context);
    if (auth.isLoading) return;
    final userId = auth.userId;
    if (userId.isNotEmpty && _lastUserId != userId) {
      _lastUserId = userId;

      // Preload medical history globally for the profile provider the moment we have a user
      Provider.of<ProfileProvider>(context, listen: false)
          .loadMedicalHistory(userId);

      if (widget.isActive) {
        _initialFetchDone = true;
        _doInitialFetch(userId);
      }
      if (widget.isActive) {
        _startSyncTimer();
      }
    } else if (userId.isEmpty && _lastUserId != userId) {
      _lastUserId = userId;
      setState(() {
        _localAiReports = [];
        _doctorDiagnoses = [];
      });
      _stopSyncTimer();
    }
  }

  @override
  void dispose() {
    _stopSyncTimer();
    _sectionTabController.removeListener(_handleTabSelection);
    _sectionTabController.dispose();
    _manualNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalAiReports(String userId) async {
    try {
      final reports = await _dbHelper.getAiReports(userId);
      setState(() {
        _localAiReports = reports;
      });
    } catch (e) {
      debugPrint('Error loading local AI reports: $e');
    }
  }

  Future<void> _deleteReport(Map<String, dynamic> report) async {
    final localizations = AppLocalizations.of(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations?.delete_session_title ?? 'Delete Report'),
        content: Text(
          localizations != null && localizations.localeName == 'ar'
              ? 'هل أنت متأكد من رغبتك في حذف هذا التقرير؟'
              : 'Are you sure you want to delete this report?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localizations?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localizations?.delete_btn ?? 'Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final backendId = report['backend_id'];
      if (backendId != null) {
        final success = await _apiService.deleteAiReport(backendId as int);
        if (!success) {
          debugPrint(
              'Backend deletion failed or returned false. Proceeding with local deletion.');
        }
      }

      final localId = report['id'];
      if (localId != null) {
        await _dbHelper.deleteAiReport(localId as int);
      }

      if (_activeAiReport != null &&
          (_activeAiReport!['id'] == localId ||
              (backendId != null &&
                  _activeAiReport!['backend_id'] == backendId))) {
        setState(() {
          _activeAiReport = null;
        });
      }

      _showSnackBar(
        localizations != null && localizations.localeName == 'ar'
            ? 'تم حذف التقرير بنجاح'
            : 'Report deleted successfully',
      );

      // Refresh reports list
      await _loadLocalAiReports(auth.userId);
    } catch (e) {
      _showSnackBar(
        localizations != null && localizations.localeName == 'ar'
            ? 'فشل حذف التقرير: $e'
            : 'Failed to delete report: $e',
        isError: true,
      );
    }
  }

  Future<void> _syncFromBackend(String userId) async {
    final localizations = AppLocalizations.of(context);
    try {
      // 0. Sync Patient Profile (Medical History)
      if (mounted) {
        await Provider.of<ProfileProvider>(context, listen: false)
            .loadMedicalHistory(userId);
      }

      // 1. Fetch Doctor Diagnoses / Medical Records via Patient Summary
      final summary = await _apiService.getPatientSummary(userId);
      if (summary != null && summary['medical_records'] != null) {
        final records =
            List<Map<String, dynamic>>.from(summary['medical_records']);

        // Wipe local doctor reports and replace them with the perfectly synced backend list
        await _dbHelper.deleteAllDoctorReports(userId);

        // Save to local doctor reports DB
        for (var rec in records) {
          final backendId = rec['id'];
          final doctorName = rec['doctor_name'] ??
              (localizations?.default_doctor_name ?? 'Clinic Doctor');
          final diagnosis = rec['diagnosis'] ?? '';
          final notes = rec['notes'] ?? '';
          final createdAt =
              rec['created_at'] ?? DateTime.now().toIso8601String();

          await _dbHelper.insertDoctorReport({
            'user_id': userId,
            'backend_id': backendId,
            'doctor_name': doctorName,
            'diagnosis': diagnosis,
            'notes': notes,
            'created_at': createdAt,
          });
        }
      }

      // 2. Fetch AI Reports from Backend (Bidirectional Sync)
      var remoteAiReports = await _apiService.getAiReports();
      remoteAiReports = remoteAiReports.where((r) {
        final type = r['analysis_type'];
        return type != 'vital_signs_analysis' && type != 'wearable_analysis';
      }).toList();
      var localReports = await _dbHelper.getAiReports(userId);

      // A. Bidirectional Deletion: Delete local reports that were deleted on backend
      for (var localRep in localReports) {
        final localBackendId = localRep['backend_id'];
        if (localBackendId != null) {
          final stillExists =
              remoteAiReports.any((r) => r['id'] == localBackendId);
          if (!stillExists) {
            await _dbHelper.deleteAiReport(localRep['id']);
          }
        }
      }

      // Re-fetch local reports after local deletions to have accurate state
      localReports = await _dbHelper.getAiReports(userId);

      // B. Upload local-only reports (backend_id is null)
      bool uploadedAny = false;
      for (var localRep in localReports) {
        if (localRep['backend_id'] == null) {
          final localText = localRep['report_text'] ?? '';
          if (localText.isEmpty) continue;

          // Check if it already exists remotely by text matching (e.g. uploaded but backend_id wasn't saved)
          final remoteMatch = remoteAiReports.firstWhere(
            (r) => (r['summary'] ?? r['doctor_notes'] ?? '') == localText,
            orElse: () => <String, dynamic>{},
          );

          if (remoteMatch.isNotEmpty) {
            // Update local report with the remote ID
            await _dbHelper.insertAiReport({
              'id': localRep['id'],
              'user_id': userId,
              'report_text': localRep['report_text'],
              'created_at': localRep['created_at'],
              'title': localRep['title'],
              'risk_level': localRep['risk_level'],
              'doctor_notes': localRep['doctor_notes'],
              'lab_values': localRep['lab_values'],
              'backend_id': remoteMatch['id'],
            });
          } else {
            try {
              final Map<String, dynamic> reportData = {
                'analysis_type': localRep['title'] == 'تحليل ملف طبي' ||
                        localRep['title'] == 'Medical Record Review'
                    ? 'medical_record_review'
                    : 'symptom_analysis',
                'summary': localText,
                'risk_level': localRep['risk_level'] ?? 'low',
                'details': {
                  'lab_values': localRep['lab_values'] ?? '',
                },
                'recommendations': {},
                'confidence_score': 0.95,
                'model_name': 'Gemini 1.5 Flash',
                'status': 'pending',
              };
              final remoteRes = await _apiService.createAiReport(reportData);
              if (remoteRes != null && remoteRes['id'] != null) {
                await _dbHelper.insertAiReport({
                  'id': localRep['id'],
                  'user_id': userId,
                  'report_text': localRep['report_text'],
                  'created_at': localRep['created_at'],
                  'title': localRep['title'],
                  'risk_level': localRep['risk_level'],
                  'doctor_notes': localRep['doctor_notes'],
                  'lab_values': localRep['lab_values'],
                  'backend_id': remoteRes['id'],
                });
                uploadedAny = true;
              }
            } catch (uploadError) {
              debugPrint('Failed to sync upload local report: $uploadError');
            }
          }
        }
      }

      // If any local reports were uploaded, re-fetch remote reports
      if (uploadedAny) {
        remoteAiReports = await _apiService.getAiReports();
        remoteAiReports = remoteAiReports.where((r) {
          final type = r['analysis_type'];
          return type != 'vital_signs_analysis' && type != 'wearable_analysis';
        }).toList();
      }

      // Re-fetch local reports again to ensure we match correctly
      localReports = await _dbHelper.getAiReports(userId);

      // C. Download remote reports that are missing locally
      for (var rep in remoteAiReports) {
        final remoteId = rep['id'];
        final remoteReportText = rep['summary'] ?? rep['doctor_notes'] ?? '';
        final remoteRiskLevel = rep['risk_level'] ?? 'low';
        final remoteDoctorNotes = rep['doctor_notes'] ?? '';
        final remoteCreatedAt =
            rep['created_at'] ?? DateTime.now().toIso8601String();
        final remoteTitle = rep['analysis_type'] == 'medical_record_review'
            ? 'تحليل ملف طبي'
            : 'تحليل أعراض حيوية';

        // Try to match by backend_id first, then by text
        final localMatch = localReports.firstWhere(
          (r) =>
              r['backend_id'] == remoteId ||
              (r['backend_id'] == null && r['report_text'] == remoteReportText),
          orElse: () => <String, dynamic>{},
        );

        if (localMatch.isEmpty) {
          // No local match, insert as new report
          await _dbHelper.insertAiReport({
            'user_id': userId,
            'report_text': remoteReportText,
            'created_at': remoteCreatedAt,
            'title': remoteTitle,
            'risk_level': remoteRiskLevel,
            'doctor_notes': remoteDoctorNotes,
            'lab_values': rep['details'] != null && rep['details'] is Map
                ? (rep['details']['lab_values'] ?? '')
                : '',
            'backend_id': remoteId,
          });
        } else {
          // Found local match. Update backend_id if null, or check if risk level or doctor notes updated
          if (localMatch['backend_id'] != remoteId ||
              localMatch['risk_level'] != remoteRiskLevel ||
              localMatch['doctor_notes'] != remoteDoctorNotes) {
            await _dbHelper.insertAiReport({
              'id': localMatch['id'],
              'user_id': userId,
              'report_text': remoteReportText,
              'created_at': localMatch['created_at'],
              'title': localMatch['title'],
              'risk_level': remoteRiskLevel,
              'doctor_notes': remoteDoctorNotes,
              'lab_values': localMatch['lab_values'],
              'backend_id': remoteId,
            });
          }
        }
      }

      // Reload local caches after sync
      await _loadLocalAiReports(userId);
      final docs = await _dbHelper.getDoctorReports(userId);
      final files = await _apiService.getPatientFiles() ?? [];

      if (mounted) {
        setState(() {
          _doctorDiagnoses = docs;
          _patientFiles = files;
        });
      }
    } catch (e) {
      debugPrint('Backend sync error: $e. Using local cached reports.');
      // Load offline doctor reports cache
      final docs = await _dbHelper.getDoctorReports(userId);
      setState(() {
        _doctorDiagnoses = docs;
      });
    }
  }

  Future<void> _deleteDoctorReport(int backendId, int index) async {
    final localizations = AppLocalizations.of(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(localizations?.delete_session_title ?? 'Delete Record'),
        content: Text(localizations?.delete_session_desc ??
            'Are you sure you want to delete this medical record?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(localizations?.cancel_leave_queue ?? 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(localizations?.delete_btn ?? 'Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // Optimistic UI update
      setState(() {
        _doctorDiagnoses.removeAt(index);
      });

      try {
        final success = await _apiService.deleteMedicalRecord(backendId);
        if (success) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Record deleted successfully'),
                  backgroundColor: Colors.green),
            );
          }
          // Re-fetch to ensure local db syncs up
          _syncFromBackend(auth.userId);
        } else {
          throw Exception('Backend returned false');
        }
      } catch (e) {
        debugPrint('Error deleting record: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Failed to delete record'),
                backgroundColor: Colors.red),
          );
        }
        _syncFromBackend(auth.userId); // Rollback UI if failed
      }
    }
  }

  // --- Document Picker Handlers ---
  Future<void> _pickPDF() async {
    final localizations = AppLocalizations.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
          _selectedFileName = result.files.single.name;
          _isPdf = true;
        });
      }
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.pdf_pick_failed(e.toString())
              : 'Failed to pick PDF file: $e',
          isError: true);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final localizations = AppLocalizations.of(context);
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        setState(() {
          _selectedFile = File(pickedFile.path);
          _selectedFileName = p.basename(pickedFile.path);
          _isPdf = false;
        });
      }
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.image_pick_failed(e.toString())
              : 'Failed to pick/capture image: $e',
          isError: true);
    }
  }

  void _clearSelectedFile() {
    setState(() {
      _selectedFile = null;
      _selectedFileName = null;
      _isPdf = false;
    });
  }

  // --- AI Analysis Logic ---
  Future<void> _triggerAiAnalysis({bool skipDbUpload = false}) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final profile = Provider.of<ProfileProvider>(context, listen: false);
    final localizations = AppLocalizations.of(context);
    final isAr = localizations?.localeName == 'ar';

    if (_selectedFile == null && _manualNotesController.text.trim().isEmpty) {
      _showSnackBar(
          localizations?.select_file_or_write_notes ??
              'Please select a file or enter analysis details manually',
          isError: true);
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _analysisStatus = localizations?.uploading_and_processing_ai ??
          'Uploading and processing file with AI...';
    });

    try {
      String extractedText = '';
      String sessionId = 'ehr_${auth.userId}';

      if (_selectedFile != null && !skipDbUpload) {
        final bytes = await _selectedFile!.readAsBytes();
        final base64String =
            'data:image/${_isPdf ? 'pdf' : 'jpeg'};base64,${base64Encode(bytes)}';
        await _apiService.uploadPatientFile(
          _selectedFileName ?? 'AI_Document',
          _selectedFileName ?? 'AI_Document',
          base64String,
        );
        _syncFromBackend(auth.userId);
      }

      // STEP 1: Process file upload if selected
      if (_selectedFile != null) {
        if (_isPdf) {
          final uploadRes = await _apiService.uploadPdfDocument(
            filePath: _selectedFile!.path,
          );
          if (uploadRes['success'] == true) {
            extractedText = uploadRes['data'] ?? '';
            if (uploadRes['session_id'] != null) {
              sessionId = uploadRes['session_id'];
            }
          }
        } else {
          final uploadRes = await _apiService.uploadMedicalImage(
            filePath: _selectedFile!.path,
            patientId: auth.userId,
          );
          if (uploadRes['success'] == true) {
            extractedText = uploadRes['data'] ?? '';
          }
        }
      }

      setState(() {
        _analysisStatus = localizations?.analyzing_and_merging_history ??
            'Analyzing document and merging with your medical history...';
      });

      // STEP 2: Compile user history context
      final history = profile.medicalHistory;
      String historyContext = '';
      if (isAr) {
        historyContext = 'التاريخ الطبي الثابت للمريض:\n';
        if (history != null) {
          historyContext +=
              '- فصيلة الدم: ${history.bloodType ?? "غير محدد"}\n';
          historyContext +=
              '- الطول: ${history.height ?? "غير محدد"} سم، الوزن: ${history.weight ?? "غير محدد"} كجم\n';
          historyContext +=
              '- الأمراض المزمنة: ${history.chronicDiseases.join(", ")}\n';
          historyContext += '- الحساسية: ${history.allergies.join(", ")}\n';
          historyContext +=
              '- الأدوية الحالية: ${history.currentMedications.join(", ")}\n';
        } else {
          historyContext += 'لا يوجد ملف طبي مسجل حالياً.\n';
        }
      } else {
        historyContext = 'Patient\'s static medical history:\n';
        if (history != null) {
          historyContext +=
              '- Blood Type: ${history.bloodType ?? "Not specified"}\n';
          historyContext +=
              '- Height: ${history.height ?? "Not specified"} cm, Weight: ${history.weight ?? "Not specified"} kg\n';
          historyContext +=
              '- Chronic Diseases: ${history.chronicDiseases.join(", ")}\n';
          historyContext += '- Allergies: ${history.allergies.join(", ")}\n';
          historyContext +=
              '- Current Medications: ${history.currentMedications.join(", ")}\n';
        } else {
          historyContext += 'No medical history registered currently.\n';
        }
      }

      // STEP 3: Gather ONLY the last AI report summary (newest)
      String pastReportsContext = '';
      if (isAr) {
        pastReportsContext = 'تقرير المريض السابق الأخير:\n';
        if (_localAiReports.isNotEmpty) {
          final lastReport = _localAiReports.first;
          pastReportsContext +=
              '--- تقرير بتاريخ ${lastReport['created_at']} ---\n${lastReport['report_text']}\n\n';
        } else {
          pastReportsContext += 'لا يوجد تقارير سابقة.\n';
        }
      } else {
        pastReportsContext = 'Patient\'s last past report:\n';
        if (_localAiReports.isNotEmpty) {
          final lastReport = _localAiReports.first;
          pastReportsContext +=
              '--- Report dated ${lastReport['created_at']} ---\n${lastReport['report_text']}\n\n';
        } else {
          pastReportsContext += 'No past reports.\n';
        }
      }

      // STEP 4: Prompt AI to analyze together with smart truncation to fit 2000 chars limit
      const maxTotalLength = 1980;
      final baseInstructions = isAr
          ? "يرجى صياغة تقرير طبي ملخص (Mini Report) باللغة العربية يوضح:\n"
              "1. التحليل الطبي للنتائج الجديدة مقارنةً بالقديمة وسياق المريض.\n"
              "2. تقييم مستوى الخطورة (low/medium/high/critical) بوضوح.\n"
              "3. توصيات محددة للمريض.\n"
              "يرجى كتابة التقرير بلغة طبية رصينة ومفهومة للمريض."
          : "Please formulate a summarized medical report (Mini Report) in English explaining:\n"
              "1. The medical analysis of new results compared to old ones and patient context.\n"
              "2. Clearly assess the risk level (low/medium/high/critical).\n"
              "3. Specific recommendations for the patient.\n"
              "Please write the report in a professional medical language that is easy for the patient to understand.";

      int remainingBudget = maxTotalLength -
          baseInstructions.length -
          historyContext.length -
          120;
      if (remainingBudget < 0) remainingBudget = 0;

      String safeNewNotes = _manualNotesController.text;
      if (safeNewNotes.length > 250) {
        safeNewNotes = safeNewNotes.substring(0, 230) +
            (isAr
                ? '... [تم اختصار جزء من الملاحظات]'
                : '... [Part of notes truncated]');
      }

      int textAndReportsBudget = remainingBudget - safeNewNotes.length;
      if (textAndReportsBudget < 0) textAndReportsBudget = 0;

      // We prioritize new extracted text over past reports.
      // Allocate 70% of remaining space to new extracted text, and 30% to past reports.
      int extractedBudget = (textAndReportsBudget * 0.70).round();
      String safeExtractedText = extractedText;
      if (safeExtractedText.length > extractedBudget) {
        if (extractedBudget > 50) {
          safeExtractedText = safeExtractedText.substring(
                  0, extractedBudget - 35) +
              (isAr
                  ? '\n... [تم اختصار جزء من النص الجديد لتناسب الحد الأقصى]\n'
                  : '\n... [New text truncated to fit limit]\n');
        } else {
          safeExtractedText = '';
        }
      }

      // Re-allocate whatever is left from textAndReportsBudget to pastReportsContext
      int pastReportsBudget = textAndReportsBudget - safeExtractedText.length;
      if (pastReportsBudget < 0) pastReportsBudget = 0;

      if (pastReportsContext.length > pastReportsBudget) {
        if (pastReportsBudget > 50) {
          pastReportsContext = pastReportsContext.substring(
                  0, pastReportsBudget - 45) +
              (isAr
                  ? '\n... [تم اختصار بعض التقارير السابقة لتناسب الحد الأقصى]\n'
                  : '\n... [Some past reports truncated to fit limit]\n');
        } else {
          pastReportsContext =
              isAr ? 'تقارير سابقة (مختصرة).\n' : 'Past reports (shortened).\n';
        }
      }

      final prompt = isAr
          ? "$historyContext\n$pastReportsContext\n"
              "هذه نتائج تحاليل مخبرية أو ملاحظات جديدة: $safeNewNotes\n"
              "النص المستخرج من الملف المرفق: $safeExtractedText\n\n"
              "$baseInstructions"
          : "$historyContext\n$pastReportsContext\n"
              "Here are new lab results or notes: $safeNewNotes\n"
              "Extracted text from attached file: $safeExtractedText\n\n"
              "$baseInstructions";

      final chatResponse = await _apiService.sendChatMessage(
        message: prompt,
        sessionId: sessionId,
      );

      if (chatResponse['success'] == true && chatResponse['data'] != null) {
        final rawData = chatResponse['data'];
        String aiReply = '';
        if (rawData is String) {
          aiReply = rawData;
        } else if (rawData is Map) {
          aiReply = rawData['reply'] as String? ??
              rawData['response'] as String? ??
              rawData['message'] as String? ??
              rawData['content'] as String? ??
              rawData['text'] as String? ??
              rawData['ai_response'] as String? ??
              '';
        }

        // Determine risk level based on keywords
        String riskLevel = 'low';
        final lowerReply = aiReply.toLowerCase();
        if (lowerReply.contains('critical') ||
            lowerReply.contains('حرجة') ||
            lowerReply.contains('خطير جدا')) {
          riskLevel = 'critical';
        } else if (lowerReply.contains('high') ||
            lowerReply.contains('مرتفع') ||
            lowerReply.contains('خطير')) {
          riskLevel = 'high';
        } else if (lowerReply.contains('medium') ||
            lowerReply.contains('متوسط')) {
          riskLevel = 'medium';
        }

        int? backendId;
        // Sync report to backend database
        try {
          final Map<String, dynamic> reportData = {
            'analysis_type': _selectedFile != null
                ? 'medical_record_review'
                : 'symptom_analysis',
            'summary': aiReply,
            'risk_level': riskLevel,
            'details': {
              'lab_values': _manualNotesController.text,
            },
            'recommendations': {},
            'confidence_score': 0.95,
            'model_name': 'Gemini 1.5 Flash',
            'status': 'pending',
            'chat_session_id':
                sessionId.startsWith('session_') ? null : sessionId,
          };

          final remoteReport = await _apiService.createAiReport(reportData);
          if (remoteReport != null && remoteReport['id'] != null) {
            backendId = remoteReport['id'] as int;
          }
        } catch (e) {
          debugPrint('Failed to save AI report to backend: $e');
        }

        // Save AI analysis results
        final Map<String, dynamic> newReport = {
          'user_id': auth.userId,
          'report_text': aiReply,
          'created_at': DateTime.now().toIso8601String(),
          'title': localizations?.integrated_analysis_report ??
              'Integrated Analysis Report',
          'lab_values': _manualNotesController.text,
          'risk_level': riskLevel,
          'doctor_notes': '',
          'backend_id': backendId,
        };

        final id = await _dbHelper.insertAiReport(newReport);
        newReport['id'] = id;

        _showSnackBar(localizations?.ai_analysis_completed_saved ??
            'AI analysis completed successfully and saved');
        setState(() {
          _activeAiReport = newReport;
          _selectedFile = null;
          _selectedFileName = null;
          _manualNotesController.clear();
        });

        // Refresh reports
        await _loadLocalAiReports(auth.userId);
      } else {
        throw Exception(localizations?.failed_get_ai_response ??
            'Failed to get response from AI assistant');
      }
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.analysis_error(e.toString())
              : 'An error occurred during analysis: $e',
          isError: true);
    } finally {
      setState(() {
        _isAnalyzing = false;
      });
    }
  }

  // --- Profile Vital Editors ---
  void _showEditProfileDialog() {
    final profile = Provider.of<ProfileProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final history = profile.medicalHistory;
    final localizations = AppLocalizations.of(context);

    final heightController =
        TextEditingController(text: history?.height?.toString() ?? '');
    final weightController =
        TextEditingController(text: history?.weight?.toString() ?? '');
    String? currentBloodType = history?.bloodType;
    String? currentGender = history?.gender;

    final String? birthDateStr = auth.userBirthDate;
    DateTime? selectedDob;
    if (birthDateStr != null && birthDateStr.isNotEmpty) {
      selectedDob = DateTime.tryParse(birthDateStr);
    }

    final occupationController =
        TextEditingController(text: history?.occupation ?? '');
    String? currentMaritalStatus = history?.maritalStatus;
    final emergencyNameController =
        TextEditingController(text: history?.emergencyContactName ?? '');
    String completeEmergencyPhone = history?.emergencyContactPhone ?? '';
    final emergencyRelationController =
        TextEditingController(text: history?.emergencyContactRelation ?? '');
    final insuranceProviderController =
        TextEditingController(text: history?.insuranceProvider ?? '');
    final insuranceNumberController =
        TextEditingController(text: history?.insuranceNumber ?? '');
    final notesController = TextEditingController(text: history?.notes ?? '');

    final List<String> chronicDiseasesList =
        List.from(history?.chronicDiseases ?? []);
    final List<String> allergiesList = List.from(history?.allergies ?? []);
    final List<String> medicationsList =
        List.from(history?.currentMedications ?? []);

    final diseaseInputController = TextEditingController();
    final allergyInputController = TextEditingController();
    final medicationInputController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.only(bottom: keyboardHeight),
              child: Container(
                height:
                    MediaQuery.of(context).size.height * 0.85 - keyboardHeight,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(30)),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: ListView(
                  children: [
                    Center(
                      child: Container(
                        width: 60,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade700
                              : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          localizations?.edit_basic_medical_data ??
                              'Edit Basic Medical Data',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close,
                              color: isDark ? Colors.white70 : Colors.black87),
                          onPressed: () => Navigator.pop(context),
                        )
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 16),

                    Text(
                        localizations?.personal_physical_data ??
                            'Personal & Physical Data',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),

                    // Height & Weight Form Row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: heightController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              labelText:
                                  localizations?.height_cm ?? 'Height (cm)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              prefixIcon: const Icon(Icons.height),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: weightController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              labelText:
                                  localizations?.weight_kg ?? 'Weight (kg)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              prefixIcon:
                                  const Icon(Icons.monitor_weight_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Birthday Picker Widget
                    InkWell(
                      onTap: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDob ?? DateTime(2000, 1, 1),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setModalState(() {
                            selectedDob = picked;
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: localizations?.birth_date ?? 'Birth Date',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.cake),
                        ),
                        child: Text(
                          selectedDob != null
                              ? "${selectedDob!.year}-${selectedDob!.month.toString().padLeft(2, '0')}-${selectedDob!.day.toString().padLeft(2, '0')}"
                              : (localizations?.select_birth_date ??
                                  'Select Birth Date'),
                          style: TextStyle(
                            fontSize: 16,
                            color: selectedDob != null
                                ? (isDark ? Colors.white : Colors.black87)
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Blood Type Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: currentBloodType,
                      items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                          .map((type) =>
                              DropdownMenuItem(value: type, child: Text(type)))
                          .toList(),
                      onChanged: (val) {
                        setModalState(() {
                          currentBloodType = val;
                        });
                      },
                      decoration: InputDecoration(
                        labelText: localizations?.blood_type ?? 'Blood Type',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.bloodtype),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Gender Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: currentGender,
                      items: [
                        DropdownMenuItem(
                            value: 'male',
                            child: Text(localizations?.male ?? 'Male')),
                        DropdownMenuItem(
                            value: 'female',
                            child: Text(localizations?.female ?? 'Female')),
                      ],
                      onChanged: (val) {
                        setModalState(() {
                          currentGender = val;
                        });
                      },
                      decoration: InputDecoration(
                        labelText: localizations?.gender ?? 'Gender',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                        localizations?.professional_social_info ??
                            'Professional & Social Information',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),

                    // Occupation Input
                    TextField(
                      controller: occupationController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText:
                            localizations?.occupation ?? 'Occupation / Job',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.work_outline),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Marital Status Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: currentMaritalStatus,
                      items: [
                        DropdownMenuItem(
                            value: 'single',
                            child:
                                Text(localizations?.single_status ?? 'Single')),
                        DropdownMenuItem(
                            value: 'married',
                            child: Text(
                                localizations?.married_status ?? 'Married')),
                        DropdownMenuItem(
                            value: 'divorced',
                            child: Text(
                                localizations?.divorced_status ?? 'Divorced')),
                        DropdownMenuItem(
                            value: 'widowed',
                            child: Text(
                                localizations?.widowed_status ?? 'Widowed')),
                      ],
                      onChanged: (val) {
                        setModalState(() {
                          currentMaritalStatus = val;
                        });
                      },
                      decoration: InputDecoration(
                        labelText:
                            localizations?.marital_status ?? 'Marital Status',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.people_outline),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                        localizations?.emergency_contact_info ??
                            'Emergency Contact Details',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),

                    TextField(
                      controller: emergencyNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: localizations?.emergency_contact_name ??
                            'Emergency Contact Name',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.contact_phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),

                    IntlPhoneField(
                      initialValue: completeEmergencyPhone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: localizations?.emergency_contact_phone ??
                            'Emergency Contact Phone',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.phone_android),
                      ),
                      initialCountryCode: 'EG',
                      invalidNumberMessage: localizations?.invalid_phone,
                      onChanged: (phone) {
                        completeEmergencyPhone = phone.completeNumber;
                      },
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: emergencyRelationController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: localizations?.relation ?? 'Relationship',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.family_restroom_outlined),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                        localizations?.medical_insurance_info ??
                            'Medical Insurance Details',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),

                    TextField(
                      controller: insuranceProviderController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: localizations?.insurance_provider ??
                            'Insurance Provider',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.business_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: insuranceNumberController,
                      decoration: InputDecoration(
                        labelText: localizations?.insurance_number ??
                            'Insurance Policy Number',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon:
                            const Icon(Icons.featured_play_list_outlined),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Text(
                        localizations?.diseases_prevention_notes ??
                            'Diseases, Prevention & Notes',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),

                    // Chronic Diseases Inputs & Chips
                    _buildChipFormSection(
                      context: context,
                      title: localizations?.chronic_diseases_title ??
                          'Chronic Diseases',
                      hintText: localizations?.chronic_diseases_example ??
                          'Example: diabetes, blood pressure...',
                      itemsList: chronicDiseasesList,
                      inputController: diseaseInputController,
                      onAdd: () {
                        if (diseaseInputController.text.trim().isNotEmpty) {
                          setModalState(() {
                            chronicDiseasesList
                                .add(diseaseInputController.text.trim());
                            diseaseInputController.clear();
                          });
                        }
                      },
                      onRemove: (item) {
                        setModalState(() {
                          chronicDiseasesList.remove(item);
                        });
                      },
                    ),
                    const SizedBox(height: 24),

                    // Allergies Inputs & Chips
                    _buildChipFormSection(
                      context: context,
                      title: localizations?.food_drug_allergies ??
                          'Food & Drug Allergies',
                      hintText: localizations?.allergies_example ??
                          'Example: penicillin, peanuts...',
                      itemsList: allergiesList,
                      inputController: allergyInputController,
                      onAdd: () {
                        if (allergyInputController.text.trim().isNotEmpty) {
                          setModalState(() {
                            allergiesList
                                .add(allergyInputController.text.trim());
                            allergyInputController.clear();
                          });
                        }
                      },
                      onRemove: (item) {
                        setModalState(() {
                          allergiesList.remove(item);
                        });
                      },
                    ),
                    const SizedBox(height: 24),

                    // Medications Inputs & Chips
                    _buildChipFormSection(
                      context: context,
                      title: localizations?.current_medications_taken ??
                          'Current Medications Taken',
                      hintText: localizations?.medications_example ??
                          'Example: Aspirin 100mg...',
                      itemsList: medicationsList,
                      inputController: medicationInputController,
                      onAdd: () {
                        if (medicationInputController.text.trim().isNotEmpty) {
                          setModalState(() {
                            medicationsList
                                .add(medicationInputController.text.trim());
                            medicationInputController.clear();
                          });
                        }
                      },
                      onRemove: (item) {
                        setModalState(() {
                          medicationsList.remove(item);
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: notesController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: localizations?.additional_medical_notes ??
                            'Additional Medical Notes',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.note_alt_outlined),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Save Profile Button
                    ElevatedButton(
                      onPressed: () async {
                        final updatedHistory = MedicalHistory(
                          userId: auth.userId,
                          height: double.tryParse(heightController.text),
                          weight: double.tryParse(weightController.text),
                          bloodType: currentBloodType,
                          gender: currentGender,
                          chronicDiseases: chronicDiseasesList,
                          allergies: allergiesList,
                          currentMedications: medicationsList,
                          occupation: occupationController.text.trim().isEmpty
                              ? null
                              : occupationController.text.trim(),
                          maritalStatus: currentMaritalStatus,
                          emergencyContactName:
                              emergencyNameController.text.trim().isEmpty
                                  ? null
                                  : emergencyNameController.text.trim(),
                          emergencyContactPhone:
                              completeEmergencyPhone.isEmpty
                                  ? null
                                  : completeEmergencyPhone,
                          emergencyContactRelation:
                              emergencyRelationController.text.trim().isEmpty
                                  ? null
                                  : emergencyRelationController.text.trim(),
                          insuranceProvider:
                              insuranceProviderController.text.trim().isEmpty
                                  ? null
                                  : insuranceProviderController.text.trim(),
                          insuranceNumber:
                              insuranceNumberController.text.trim().isEmpty
                                  ? null
                                  : insuranceNumberController.text.trim(),
                          notes: notesController.text.trim().isEmpty
                              ? null
                              : notesController.text.trim(),
                        );

                        // Save birthday to AuthProvider first
                        bool authUpdateSuccess = true;
                        if (selectedDob != null) {
                          final dobStr =
                              "${selectedDob!.year}-${selectedDob!.month.toString().padLeft(2, '0')}-${selectedDob!.day.toString().padLeft(2, '0')}";
                          authUpdateSuccess = await auth
                              .updateUserProfile({'date_of_birth': dobStr});
                        }

                        // Save physical vitals to ProfileProvider
                        final success =
                            await profile.saveMedicalHistory(updatedHistory);

                        if (success && authUpdateSuccess) {
                          _showSnackBar(localizations?.data_updated_success ??
                              'Data updated successfully');
                          if (context.mounted) {
                            Navigator.pop(context);
                          }
                        } else {
                          final errorMsg = !authUpdateSuccess
                              ? (auth.error ??
                                  (localizations?.birth_date_update_failed ??
                                      'Failed to update birth date'))
                              : (profile.error ??
                                  (localizations?.medical_data_save_failed ??
                                      'Failed to save medical data'));
                          _showSnackBar(errorMsg, isError: true);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                          localizations?.save_data_update ??
                              'Save & Update Data',
                          style: const TextStyle(
                              fontSize: 16, color: Colors.white)),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: inputController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: hintText,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.secondary),
            )
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: itemsList.map((item) {
            return Chip(
              label: Text(item),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => onRemove(item),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            );
          }).toList(),
        )
      ],
    );
  }

  // --- Action Handlers: Share, PDF ---
  Future<void> _shareReportText(String reportText) async {
    final localizations = AppLocalizations.of(context);
    try {
      await Share.share(reportText,
          subject:
              localizations?.ai_report_summary ?? 'AI Medical Report Summary');
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.report_share_failed(e.toString())
              : 'Failed to share report: $e',
          isError: true);
    }
  }

  Future<void> _exportReportToPdf(Map<String, dynamic> report) async {
    final profile = Provider.of<ProfileProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final history = profile.medicalHistory;
    final localizations = AppLocalizations.of(context);

    try {
      _showSnackBar(localizations?.generating_pdf_sharing ??
          'Generating PDF and sharing...');

      // Synthesize basic information to forward to PDF Report Service
      await PdfReportService.generateAndShareEhrReport(
        patientName: auth.userDisplayName,
        patientAge:
            history?.height != null ? 35 : 0, // Fallback placeholder age
        patientGender: _getLocalizedGender(history?.gender, localizations),
        patientId: auth.userId,
        vitals: [], // PDF accepts empty vital lists
        medicalHistory: history ?? MedicalHistory(userId: auth.userId),
        aiDiagnosticSummary: report['report_text'],
      );
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.pdf_generation_failed(e.toString())
              : 'Failed to generate PDF: $e',
          isError: true);
    }
  }

  // --- Custom SnackBar helper ---
  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: isError ? Colors.red : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- UI Layout Sections ---
  @override
  Widget build(BuildContext context) {
    final profile = Provider.of<ProfileProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final history = profile.medicalHistory;
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
    final textDirection = isArabic ? TextDirection.rtl : TextDirection.ltr;

    return Directionality(
      textDirection: textDirection,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: PremiumAppBar(
          title: Text(
            localizations?.medical_record_ai ?? 'Medical Records & AI',
          ),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(48.0),
            child: SizedBox(height: 48.0),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () => _syncFromBackend(auth.userId),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 72 + 16,
              left: 16,
              right: 16,
              bottom: 16,
            ),
            children: [
              // 1. Basic Health Profile Header Card
              _buildProfileDashboardCard(history, auth.userAge),
              const SizedBox(height: 20),
              // 2. Extra Medical Info Card
              _buildExtraInfoCard(history),
              const SizedBox(height: 20),
              // 3. Upload / Add Document Uploader Section
              _buildDocumentUploaderSection(),
              const SizedBox(height: 24),

              // 4. Highlighted active/analyzed report display
              if (_activeAiReport != null) ...[
                _buildActiveReportView(),
                const SizedBox(height: 24),
              ],

              // 5. Chronological lists (Dual Segment: AI Reports & Doctor Reports)
              _buildReportsSectionHeader(),
              const SizedBox(height: 12),
              _buildSegmentedTabContent(),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  String _getLocalizedGender(String? gender, AppLocalizations? localizations) {
    if (gender == 'male') return localizations?.male ?? 'Male';
    if (gender == 'female') return localizations?.female ?? 'Female';
    return '--';
  }

  String _getLocalizedMaritalStatus(
      String? status, AppLocalizations? localizations) {
    if (status == 'single') return localizations?.single_status ?? 'Single';
    if (status == 'married') return localizations?.married_status ?? 'Married';
    if (status == 'divorced') {
      return localizations?.divorced_status ?? 'Divorced';
    }
    if (status == 'widowed') return localizations?.widowed_status ?? 'Widowed';
    return '--';
  }

  Widget _buildExtraInfoCard(MedicalHistory? history) {
    if (history == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localizations = AppLocalizations.of(context);

    // Check if any of the new fields are actually present to decide if we should display
    final hasData = (history.occupation != null &&
            history.occupation!.isNotEmpty) ||
        (history.maritalStatus != null && history.maritalStatus!.isNotEmpty) ||
        (history.emergencyContactName != null &&
            history.emergencyContactName!.isNotEmpty) ||
        (history.emergencyContactPhone != null &&
            history.emergencyContactPhone!.isNotEmpty) ||
        (history.emergencyContactRelation != null &&
            history.emergencyContactRelation!.isNotEmpty) ||
        (history.insuranceProvider != null &&
            history.insuranceProvider!.isNotEmpty) ||
        (history.insuranceNumber != null &&
            history.insuranceNumber!.isNotEmpty) ||
        (history.notes != null && history.notes!.isNotEmpty);

    if (!hasData) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline,
                    color: Theme.of(context).colorScheme.primary, size: 24),
                const SizedBox(width: 8),
                Text(
                  localizations?.extra_medical_profile_details ??
                      'Extra Medical Profile Details',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),

            // Professional & Social
            if ((history.occupation != null &&
                    history.occupation!.isNotEmpty) ||
                (history.maritalStatus != null &&
                    history.maritalStatus!.isNotEmpty)) ...[
              _buildInfoRow(localizations?.occupation ?? 'Occupation / Job',
                  history.occupation ?? '--'),
              _buildInfoRow(
                  localizations?.marital_status ?? 'Marital Status',
                  _getLocalizedMaritalStatus(
                      history.maritalStatus, localizations)),
              const SizedBox(height: 12),
            ],

            // Emergency Contact
            if ((history.emergencyContactName != null &&
                    history.emergencyContactName!.isNotEmpty) ||
                (history.emergencyContactPhone != null &&
                    history.emergencyContactPhone!.isNotEmpty) ||
                (history.emergencyContactRelation != null &&
                    history.emergencyContactRelation!.isNotEmpty)) ...[
              Text(
                localizations?.emergency_contact ?? 'Emergency Contact',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? Colors.cyan.shade300 : Colors.cyan.shade800,
                ),
              ),
              const SizedBox(height: 4),
              _buildInfoRow(localizations?.name ?? 'Name',
                  history.emergencyContactName ?? '--'),
              _buildInfoRow(localizations?.phone_number ?? 'Phone Number',
                  history.emergencyContactPhone ?? '--'),
              _buildInfoRow(localizations?.relation ?? 'Relationship',
                  history.emergencyContactRelation ?? '--'),
              const SizedBox(height: 12),
            ],

            // Insurance
            if ((history.insuranceProvider != null &&
                    history.insuranceProvider!.isNotEmpty) ||
                (history.insuranceNumber != null &&
                    history.insuranceNumber!.isNotEmpty)) ...[
              Text(
                localizations?.medical_insurance ?? 'Medical Insurance',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? Colors.cyan.shade300 : Colors.cyan.shade800,
                ),
              ),
              const SizedBox(height: 4),
              _buildInfoRow(
                  localizations?.insurance_company ?? 'Insurance Company',
                  history.insuranceProvider ?? '--'),
              _buildInfoRow(localizations?.policy_number ?? 'Policy Number',
                  history.insuranceNumber ?? '--'),
              const SizedBox(height: 12),
            ],

            // Notes
            if (history.notes != null && history.notes!.isNotEmpty) ...[
              Text(
                localizations?.extra_notes ?? 'Extra Notes',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? Colors.cyan.shade300 : Colors.cyan.shade800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                history.notes!,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }

  // Basic Profile Card
  Widget _buildProfileDashboardCard(MedicalHistory? history, int? age) {
    double? bmi;
    if (history?.height != null &&
        history?.weight != null &&
        history!.height! > 0) {
      final heightInMeters = history.height! / 100;
      bmi = history.weight! / (heightInMeters * heightInMeters);
    }
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.primary.withRed(100),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.health_and_safety,
                          color: Colors.white, size: 28),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          localizations?.basic_vitals_medical_profile ??
                              'Basic Vitals Medical Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.white),
                  onPressed: _showEditProfileDialog,
                  tooltip: localizations?.edit_basic_data ?? 'Edit Basic Data',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.gender ?? 'Gender',
                          _getLocalizedGender(history?.gender, localizations),
                          Icons.person_outline),
                    ),
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.age ?? 'Age',
                          age != null
                              ? (isArabic ? '$age سنة' : '$age years old')
                              : '--',
                          Icons.cake),
                    ),
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.blood_type ?? 'Blood Type',
                          history?.bloodType ?? '--',
                          Icons.bloodtype),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.height_cm ?? 'Height (cm)',
                          history?.height != null
                              ? (isArabic
                                  ? '${history!.height!.toInt()} سم'
                                  : '${history!.height!.toInt()} cm')
                              : '--',
                          Icons.straighten),
                    ),
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.weight_kg ?? 'Weight (kg)',
                          history?.weight != null
                              ? (isArabic
                                  ? '${history!.weight!.toInt()} كجم'
                                  : '${history!.weight!.toInt()} kg')
                              : '--',
                          Icons.scale),
                    ),
                    Expanded(
                      child: _buildProfileMetricItem(
                          localizations?.bmi_index ?? 'BMI Index',
                          bmi != null ? bmi.toStringAsFixed(1) : '--',
                          Icons.analytics),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(color: Colors.white24),
            const SizedBox(height: 10),

            // Medical Tags Section
            _buildProfileTagRow(
                localizations?.chronic_diseases_title ?? 'Chronic Diseases',
                history?.chronicDiseases ?? []),
            const SizedBox(height: 8),
            _buildProfileTagRow(localizations?.allergies ?? 'Allergies',
                history?.allergies ?? []),
            const SizedBox(height: 8),
            _buildProfileTagRow(
                localizations?.current_medications_taken ??
                    'Current Medications Taken',
                history?.currentMedications ?? []),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileMetricItem(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white70, size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTagRow(String label, List<String> tags) {
    final localizations = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ',
            style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 12)),
        Expanded(
          child: tags.isNotEmpty
              ? Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: tags.map((t) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(t,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10)),
                    );
                  }).toList(),
                )
              : Text(localizations?.none ?? 'None',
                  style: const TextStyle(color: Colors.white30, fontSize: 11)),
        )
      ],
    );
  }

  Widget _buildDocumentUploaderSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localizations = AppLocalizations.of(context);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations?.document_lab_analysis ??
                  'Documents & Lab Results Analysis',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 6),
            Text(
              localizations?.upload_analysis_desc ??
                  'Upload your medical analysis in image or PDF format for the AI to analyze it completely and link it with your medical history.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            // Uploader Grid / Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickPDF,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(
                        localizations?.upload_pdf_btn ?? 'Upload PDF File'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: Text(
                        localizations?.image_gallery_btn ?? 'Image Gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  tooltip:
                      localizations?.camera_capture_tooltip ?? 'Camera Capture',
                ),
              ],
            ),

            // Display selected file if any
            if (_selectedFileName != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.blue.shade900.withValues(alpha: 0.3)
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(_isPdf ? Icons.picture_as_pdf : Icons.image,
                        color: isDark
                            ? Colors.blue.shade300
                            : Colors.blue.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedFileName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? Colors.blue.shade200
                                : Colors.blue.shade900),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: _clearSelectedFile,
                    )
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Manual Lab Values input
            TextField(
              controller: _manualNotesController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: localizations?.write_readings_symptoms_hint ??
                    'Or enter analysis readings or symptoms manually...',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor:
                    isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade50,
              ),
            ),
            const SizedBox(height: 16),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isAnalyzing ? null : _triggerAiAnalysis,
                icon: _isAnalyzing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.auto_awesome, color: Colors.white),
                label: Text(
                  _isAnalyzing
                      ? (localizations?.currently_analyzing ??
                          'Analyzing now...')
                      : (localizations?.start_integrated_ai_analysis ??
                          'Start Integrated AI Analysis'),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor:
                      const Color(0xFF00BCD4), // Cyan medical indicator
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),

            if (_isAnalyzing) ...[
              const SizedBox(height: 12),
              Center(
                child: Text(
                  _analysisStatus,
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blue,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  // Active analysis result view
  Widget _buildActiveReportView() {
    final rep = _activeAiReport!;
    final color = _getRiskColor(rep['risk_level']);
    final localizations = AppLocalizations.of(context);

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.purple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    localizations?.integrated_smart_analysis_report ??
                        'Integrated Smart Medical Analysis Report',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    localizations != null
                        ? localizations.risk_level_value(
                            _getRiskText(rep['risk_level'], localizations))
                        : 'Risk Level: ${_getRiskText(rep['risk_level'], localizations)}',
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                )
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              rep['report_text'],
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _shareReportText(rep['report_text']),
                    icon: const Icon(Icons.share),
                    label: Text(localizations?.share_report ?? 'Share Report'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _exportReportToPdf(rep),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(localizations?.export_pdf ?? 'Export PDF'),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  // Reports Segment Headers
  Widget _buildReportsSectionHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        controller: _sectionTabController,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? Colors.white70 : Colors.black54,
        labelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.normal,
          fontFamily: 'Cairo',
        ),
        tabs: [
          Tab(
            text: isArabic ? 'الذكاء الاصطناعي' : 'AI Analyses',
          ),
          Tab(
            text: isArabic ? 'تقارير الأطباء' : 'Doctors\' Reports',
          ),
          Tab(
            text: isArabic ? 'نتائج التحاليل' : 'Lab Results',
          ),
        ],
      ),
    );
  }

  // Segment Tab Contents
  Widget _buildSegmentedTabContent() {
    if (_sectionTabController.index == 0) {
      return _buildAiReportsTimeline();
    } else if (_sectionTabController.index == 1) {
      return _buildDoctorReportsTimeline();
    } else {
      return _buildPatientFilesTimeline();
    }
  }

  // AI Timeline
  Widget _buildAiReportsTimeline() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localizations = AppLocalizations.of(context);
    if (_localAiReports.isEmpty) {
      return _buildEmptyState(
          localizations?.no_ai_reports_saved ?? 'No AI reports saved currently',
          Icons.psychology_alt);
    }

    return ListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _localAiReports.length,
      itemBuilder: (context, idx) {
        final rep = _localAiReports[idx];
        final riskColor = _getRiskColor(rep['risk_level']);
        final date = _formatIsoDate(rep['created_at']);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            leading: Icon(Icons.auto_awesome, color: riskColor),
            title: Text(
              _getLocalizedReportTitle(rep['title'], localizations),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              localizations != null
                  ? localizations.date_risk_summary(
                      date, _getRiskText(rep['risk_level'], localizations))
                  : 'Date: $date | Risk: ${_getRiskText(rep['risk_level'], localizations)}',
              style: const TextStyle(fontSize: 11),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rep['report_text'],
                        style: const TextStyle(fontSize: 13, height: 1.5)),
                    if (rep['doctor_notes'] != null &&
                        rep['doctor_notes'].toString().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.orange.shade900.withValues(alpha: 0.2)
                              : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.medical_services,
                                    color: isDark
                                        ? Colors.orange.shade300
                                        : Colors.orange,
                                    size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  localizations?.doctor_review_notes ??
                                      'Doctor\'s Review & Notes:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? Colors.orange.shade300
                                        : Colors.orange,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(rep['doctor_notes'],
                                style: const TextStyle(
                                    fontSize: 12, fontStyle: FontStyle.italic)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => _shareReportText(rep['report_text']),
                          icon: const Icon(Icons.share, size: 18),
                          label: Text(localizations?.share ?? 'Share',
                              style: const TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => _exportReportToPdf(rep),
                          icon: const Icon(Icons.picture_as_pdf, size: 18),
                          label: Text(localizations?.export_pdf ?? 'Export PDF',
                              style: const TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => _deleteReport(rep),
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: Colors.red),
                          label: Text(localizations?.delete_btn ?? 'Delete',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.red)),
                        ),
                      ],
                    )
                  ],
                ),
              )
            ],
          ),
        );
      },
    );
  }

  // Doctor Timeline
  Widget _buildDoctorReportsTimeline() {
    final localizations = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_doctorDiagnoses.isEmpty) {
      return _buildEmptyState(
          localizations?.no_official_doctor_reports ??
              'No official doctor reports or diagnoses registered',
          Icons.assignment_ind);
    }

    return ListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _doctorDiagnoses.length,
      itemBuilder: (context, idx) {
        final doc = _doctorDiagnoses[idx];
        final date = _formatIsoDate(doc['created_at']);
        final backendId = doc['backend_id'];

        String displayNotes = doc['notes']?.toString() ?? '';
        if (localizations?.localeName == 'ar') {
          displayNotes =
              displayNotes.replaceAll('Diagnosis Details:', 'تفاصيل التشخيص:');
          displayNotes =
              displayNotes.replaceAll('Prescriptions:', 'الوصفات الطبية:');
          displayNotes =
              displayNotes.replaceAll('Lab Tests:', 'التحاليل المخبرية:');
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.grey.shade800.withValues(alpha: 0.5)
                      : Colors.blue.shade50,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.medical_services,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc['doctor_name'] ?? 'Clinic Doctor',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            date,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (backendId != null)
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent, size: 22),
                        onPressed: () =>
                            _deleteDoctorReport(backendId as int, idx),
                        tooltip: localizations?.delete_btn ?? 'Delete',
                      ),
                  ],
                ),
              ),
              // Body
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localizations != null
                          ? localizations.diagnosis_value(doc['diagnosis'])
                          : 'Diagnosis: ${doc['diagnosis']}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          localizations?.diagnosis_notes_meds ??
                              'Diagnosis Notes & Prescribed Medications:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: isDark
                                ? Colors.blue.shade300
                                : Colors.blue.shade800,
                          ),
                        ),
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.grey.shade800
                                  : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark
                                    ? Colors.grey.shade700
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: Text(
                              displayNotes.isNotEmpty
                                  ? displayNotes
                                  : (localizations?.no_additional_notes ??
                                      'No additional notes.'),
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: isDark
                                    ? Colors.grey.shade300
                                    : Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Files Timeline
  Widget _buildPatientFilesTimeline() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: ElevatedButton.icon(
            onPressed: _handleFileUpload,
            icon: const Icon(Icons.upload_file),
            label: Text(AppLocalizations.of(context)?.localeName == 'ar'
                ? 'رفع نتيجة تحليل أو صورة'
                : 'Upload Lab Result or Image'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        if (_patientFiles.isEmpty)
          _buildEmptyState(
              AppLocalizations.of(context)?.localeName == 'ar'
                  ? 'لا توجد نتائج تحاليل أو صور مرفوعة بعد.'
                  : 'No lab results or images uploaded yet.',
              Icons.file_present)
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _patientFiles.length,
            padding: const EdgeInsets.only(bottom: 24),
            itemBuilder: (context, index) {
              final file = _patientFiles[index];
              final date = _formatIsoDate(file['uploaded_at'] ?? '');
              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                      color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor:
                        Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    child: Icon(Icons.file_present,
                        color: Theme.of(context).colorScheme.primary),
                  ),
                  title: Text(
                    file['title'] ?? 'Document',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('$date • ${file['file_type']}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.open_in_new, color: Colors.blue),
                        onPressed: () async {
                          try {
                            String url = file['file_url'] ?? '';
                            if (url.startsWith('data:')) {
                              final parts = url.split(',');
                              if (parts.length == 2) {
                                final base64Str = parts[1];
                                final bytes = base64Decode(base64Str);
                                final ext = file['title']
                                        ?.split('.')
                                        .last
                                        .toLowerCase() ??
                                    'pdf';
                                final tempDir = Directory.systemTemp;
                                final tempFile = File(
                                    '${tempDir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext');
                                await tempFile.writeAsBytes(bytes);
                                await OpenFilex.open(tempFile.path);
                                return;
                              }
                            }
                            if (!url.startsWith('http')) {
                              url =
                                  'https://el-mostawsaf-backend.vercel.app$url';
                            }
                            await launchUrl(Uri.parse(url));
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Could not open file: $e')),
                            );
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deletePatientFile(file['id']),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _handleFileUpload() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        final base64String =
            'data:image/${result.files.single.extension};base64,${base64Encode(bytes)}'; // Simplified mime type for demo

        // Show loading indicator
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Uploading file...')),
          );
        }

        final success = await _apiService.uploadPatientFile(
          result.files.single.name,
          result.files.single.name,
          base64String,
        );

        if (success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File uploaded successfully!')),
          );
          final auth = Provider.of<AuthProvider>(context, listen: false);
          _syncFromBackend(auth.userId);

          setState(() {
            _selectedFile = file;
            _selectedFileName = result.files.single.name;
            _isPdf = result.files.single.extension?.toLowerCase() == 'pdf';
            _manualNotesController.clear();
          });
          _sectionTabController.animateTo(0);
          await _triggerAiAnalysis(skipDbUpload: true);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Failed to upload file.'),
                backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      debugPrint('File upload error: $e');
    }
  }

  Future<void> _deletePatientFile(int fileId) async {
    final localizations = AppLocalizations.of(context);
    final isArabic = localizations?.localeName == 'ar';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'حذف الملف' : 'Delete File'),
        content: Text(isArabic
            ? 'هل أنت متأكد من رغبتك في حذف هذا الملف؟'
            : 'Are you sure you want to delete this file?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isArabic ? 'إلغاء' : 'Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(isArabic ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final success = await _apiService.deletePatientFile(fileId);
      if (success) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        _syncFromBackend(auth.userId);
      }
    }
  }

  Widget _buildEmptyState(String text, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 64,
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(text,
                style: TextStyle(
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // --- Helper Helpers ---
  Color _getRiskColor(String? risk) {
    switch (risk?.toLowerCase()) {
      case 'critical':
        return Colors.red.shade900;
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
      default:
        return Colors.green;
    }
  }

  String _getLocalizedReportTitle(
      String? title, AppLocalizations? localizations) {
    if (title == 'تحليل ملف طبي' || title == 'Medical Record Review') {
      return localizations?.analysis_type_review ?? 'Medical Record Review';
    }
    if (title == 'تحليل أعراض حيوية' || title == 'Vital Signs Review') {
      return localizations?.analysis_type_vitals ?? 'Vital Signs Review';
    }
    return localizations?.integrated_medical_analysis ??
        'Integrated Medical Analysis';
  }

  String _getRiskText(String? risk, AppLocalizations? localizations) {
    switch (risk?.toLowerCase()) {
      case 'critical':
        return localizations?.risk_critical ?? 'Critical';
      case 'high':
        return localizations?.risk_high ?? 'High';
      case 'medium':
        return localizations?.risk_medium ?? 'Medium';
      case 'low':
      default:
        return localizations?.risk_low ?? 'Normal / Low';
    }
  }

  String _formatIsoDate(String isoString) {
    try {
      final parsed = DateTime.parse(isoString).toLocal();
      final formatted = DateFormat('hh:mm a yyyy/MM/dd').format(parsed);
      // Wrap in Unicode Left-to-Right Isolate (LRI) and Pop Directional Isolate (PDI)
      // to ensure the English date format is never scrambled by RTL layout engines.
      return '\u2066$formatted\u2069';
    } catch (_) {
      return isoString;
    }
  }
}

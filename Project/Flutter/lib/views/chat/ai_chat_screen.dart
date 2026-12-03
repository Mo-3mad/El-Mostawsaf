import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../providers/ai_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/premium_app_bar.dart';
import '../../l10n/app_localizations.dart';

class AIChatScreen extends StatefulWidget {
  final bool isActive;
  const AIChatScreen({super.key, this.isActive = true});

  @override
  State<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends State<AIChatScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  late AnimationController _logoPulseController;

  String? _lastUserId;
  bool _initialFetchDone = false;

  String? _selectedFilePath;
  String? _selectedFileName;
  bool _isSelectedFileImage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _logoPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authProvider = Provider.of<AuthProvider>(context);
    if (authProvider.isLoading) return;

    final userId = authProvider.userEmail.isNotEmpty
        ? authProvider.userEmail
        : 'patient_anonymous';

    if (userId.isNotEmpty && _lastUserId != userId) {
      _lastUserId = userId;
      if (widget.isActive) {
        _initialFetchDone = true;
        Provider.of<AiProvider>(context, listen: false)
            .initUserSessions(userId)
            .then((_) {
          if (mounted) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _scrollToBottom());
          }
        });
      }
    }
  }

  @override
  void didUpdateWidget(AIChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      if (!_initialFetchDone) {
        _initialFetchDone = true;
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final userId = authProvider.userEmail.isNotEmpty
            ? authProvider.userEmail
            : 'patient_anonymous';
        Provider.of<AiProvider>(context, listen: false)
            .initUserSessions(userId)
            .then((_) {
          if (mounted) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _scrollToBottom());
          }
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textController.dispose();
    _scrollController.dispose();
    _logoPulseController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Intentionally left blank to preserve chat state when app resumes
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty && _selectedFilePath == null) return;

    _textController.clear();

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final patientId = authProvider.userEmail.isNotEmpty
        ? authProvider.userEmail
        : 'patient_anonymous';

    final aiProvider = Provider.of<AiProvider>(context, listen: false);

    // Add post-frame callback to scroll down right after the user message is added
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    if (_selectedFilePath != null) {
      final l10n = AppLocalizations.of(context);
      final prompt = text.isNotEmpty
          ? text
          : (_isSelectedFileImage
              ? (l10n?.please_analyze_image_precision ??
                  'Please analyze this medical image and extract the diagnosis accurately')
              : (l10n?.please_analyze_pdf_precision ??
                  'Please analyze this medical document and extract results and recommendations accurately'));

      final filePath = _selectedFilePath!;
      final fileName = _selectedFileName!;

      setState(() {
        _selectedFilePath = null;
        _selectedFileName = null;
      });

      aiProvider
          .analyzeDocument(
        filePath: filePath,
        patientId: patientId,
        fileName: fileName,
        message: prompt,
      )
          .then((_) {
        if (!mounted) return;
        if (aiProvider.errorMessage != null) {
          _showErrorSnackBar(aiProvider.errorMessage!);
        } else {
          _scrollToBottom();
        }
      });
    } else {
      aiProvider.sendChat(text, patientId).then((_) {
        _scrollToBottom();
      });
    }

    FocusScope.of(context).unfocus();
  }

  Future<void> _pickAndAnalyzeImage() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (pickedFile == null) return;
      if (!mounted) return;

      setState(() {
        _selectedFilePath = pickedFile.path;
        _selectedFileName = pickedFile.name;
        _isSelectedFileImage = true;
      });
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showErrorSnackBar(l10n?.failed_load_image_error(e.toString()) ??
          'Failed to load image: $e');
    }
  }

  Future<void> _pickPdfAndAnalyze() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.files.single.path == null) return;
      if (!mounted) return;

      setState(() {
        _selectedFilePath = result.files.single.path!;
        _selectedFileName = result.files.single.name;
        _isSelectedFileImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showErrorSnackBar(l10n?.failed_load_pdf_error(e.toString()) ??
          'Failed to load document: $e');
    }
  }

  Future<void> _pickAndAnalyzeCameraImage() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );

      if (pickedFile == null) return;
      if (!mounted) return;

      setState(() {
        _selectedFilePath = pickedFile.path;
        _selectedFileName = pickedFile.name;
        _isSelectedFileImage = true;
      });
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _showErrorSnackBar(l10n?.failed_load_image_error(e.toString()) ??
          'Failed to load image: $e');
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context)?.attach_medical_doc ??
                    'Attach Medical Document',
                style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_rounded,
                    color: Colors.redAccent, size: 28),
                title: Text(
                    AppLocalizations.of(context)?.attach_pdf_report ??
                        'Attach Medical Report (PDF)',
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _pickPdfAndAnalyze();
                },
              ),
              ListTile(
                leading: const Icon(Icons.add_photo_alternate_rounded,
                    color: Colors.cyan, size: 28),
                title: Text(
                    AppLocalizations.of(context)?.choose_gallery ??
                        'Choose from Gallery',
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndAnalyzeImage();
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded,
                    color: Colors.teal, size: 28),
                title: Text(
                    'Take Photo with Camera',
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndAnalyzeCameraImage();
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Cairo', color: Colors.white),
          textAlign: AppLocalizations.of(context)?.localeName == 'ar'
              ? TextAlign.right
              : TextAlign.left,
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showClearChatDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n?.clear_chat_title ?? 'Clear Conversation',
            style: const TextStyle(
                fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
        content: Text(
            l10n?.clear_chat_confirmation ??
                'Are you sure you want to delete all messages in this session?',
            style: const TextStyle(fontFamily: 'Cairo')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n?.cancel ?? 'Cancel',
                style:
                    const TextStyle(fontFamily: 'Cairo', color: Colors.grey)),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () {
              Provider.of<AiProvider>(context, listen: false).clearChat();
              Navigator.pop(context);
            },
            child: Text(l10n?.delete_now ?? 'Delete Now',
                style:
                    const TextStyle(fontFamily: 'Cairo', color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor:
          isDark ? const Color(0xFF13131A) : const Color(0xFFF8F9FB),
      drawer: _buildHistoryDrawer(),
      appBar: PremiumAppBar(
        centerTitle: true,
        title: Text(
          AppLocalizations.of(context)?.ai_consultant_doctor ??
              'AI Consultant Doctor',
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(48.0),
          child: SizedBox(height: 48.0),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_rounded,
                color: Colors.white, size: 24),
            tooltip:
                AppLocalizations.of(context)?.new_chat_tooltip ?? 'New Chat',
            onPressed: () {
              final authProvider =
                  Provider.of<AuthProvider>(context, listen: false);
              final userId = authProvider.userEmail.isNotEmpty
                  ? authProvider.userEmail
                  : 'patient_anonymous';
              Provider.of<AiProvider>(context, listen: false)
                  .createNewChat(userId);
            },
          ),
        ],
      ),
      body: Consumer<AiProvider>(
        builder: (context, aiProvider, child) {
          return Column(
            children: [
              Expanded(
                child: aiProvider.chatMessages.isEmpty
                    ? _buildStunningWelcomeView()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top,
                          left: 16,
                          right: 16,
                          bottom: 16,
                        ),
                        itemCount: aiProvider.chatMessages.length +
                            (aiProvider.isLoading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (aiProvider.isLoading &&
                              index == aiProvider.chatMessages.length) {
                            return _buildTypingIndicator();
                          }

                          final message = aiProvider.chatMessages[index];
                          final isUser = message['sender'] == 'user';

                          return _buildChatBubble(
                              message['text'] ?? '', isUser);
                        },
                      ),
              ),
              _buildFloatingInputBar(aiProvider.isLoading),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStunningWelcomeView() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 110,
        left: 20,
        right: 20,
        bottom: 24,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _logoPulseController,
            builder: (context, child) {
              return Container(
                width: 95,
                height: 95,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00BCD4), Color(0xFF0D47A1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00BCD4).withValues(
                        alpha: 0.3 + (_logoPulseController.value * 0.4),
                      ),
                      blurRadius: 15 + (_logoPulseController.value * 15),
                      spreadRadius: 2 + (_logoPulseController.value * 5),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.health_and_safety_rounded,
                      size: 48, color: Colors.white),
                ),
              );
            },
          ),
          const SizedBox(height: 28),
          Text(
            AppLocalizations.of(context)?.how_can_i_help_today ??
                'How can I help you today?',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.of(context)?.ask_any_medical_question ??
                'Ask any medical question, or upload an image of x-rays/reports for instant analysis.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio:
                MediaQuery.of(context).size.width > 600 ? 1.0 : 1.45,
            children: [
              _buildWelcomePromptCard(
                title: AppLocalizations.of(context)?.diagnose_symptoms ??
                    '🌡️ Diagnose Symptoms',
                desc: AppLocalizations.of(context)?.diagnose_symptoms_desc ??
                    'I have a severe headache and mild fever...',
                prompt: AppLocalizations.of(context)
                        ?.diagnose_symptoms_prompt ??
                    'I have been experiencing a persistent severe headache with a mild fever for two days. What are the possible causes and what should I do?',
              ),
              _buildWelcomePromptCard(
                title: AppLocalizations.of(context)?.read_lab_results ??
                    '📑 Read Lab Results',
                desc: AppLocalizations.of(context)?.read_lab_results_desc ??
                    'I want to interpret my CBC blood test...',
                prompt: AppLocalizations.of(context)?.read_lab_results_prompt ??
                    'I would like to upload an image of my CBC blood test results. Can you interpret the basic indicators for me?',
              ),
              _buildWelcomePromptCard(
                title: AppLocalizations.of(context)
                        ?.ai_quick_action_medication_title ??
                    '💊 Medication Query',
                desc: AppLocalizations.of(context)
                        ?.ai_quick_action_medication_desc ??
                    'Paracetamol interactions with...',
                prompt: AppLocalizations.of(context)
                        ?.ai_quick_action_medication_prompt ??
                    'Are there any dangerous interactions or drug combinations when taking paracetamol with aspirin together?',
              ),
              _buildWelcomePromptCard(
                title: AppLocalizations.of(context)
                        ?.ai_quick_action_nutrition_title ??
                    '🥗 Nutrition Tips',
                desc: AppLocalizations.of(context)
                        ?.ai_quick_action_nutrition_desc ??
                    'Healthy foods to lower cholesterol...',
                prompt: AppLocalizations.of(context)
                        ?.ai_quick_action_nutrition_prompt ??
                    'What is the best dietary plan and practical tips to help lower LDL (bad) cholesterol in the blood?',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomePromptCard({
    required String title,
    required String desc,
    required String prompt,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _textController.text = prompt;
          _sendMessage();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF2E2E3F) : Colors.grey.shade200,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: Colors.cyan,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  color: Colors.grey.shade500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBubble(String text, bool isUser) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: isUser ? null : double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: isUser
              ? MediaQuery.of(context).size.width * 0.75
              : double.infinity,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? const Color(0xFF0D47A1)
              : (isDark ? const Color(0xFF1E1E2C) : const Color(0xFFF1F2F6)),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft:
                isUser ? const Radius.circular(20) : const Radius.circular(4),
            bottomRight:
                isUser ? const Radius.circular(4) : const Radius.circular(20),
          ),
        ),
        child: isUser
            ? Text(
                text,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.white,
                ),
                textDirection: AppLocalizations.of(context)?.localeName == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
              )
            : MarkdownBody(
                data: text,
                selectable: false,
                styleSheet: MarkdownStyleSheet(
                  p: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    height: 1.5,
                    color: isDark ? Colors.grey.shade200 : Colors.black87,
                  ),
                  h1: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueAccent,
                  ),
                  h2: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueAccent,
                  ),
                  h3: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueAccent,
                  ),
                  listBullet: TextStyle(
                    color: isDark ? Colors.grey.shade200 : Colors.black87,
                  ),
                  tableBody: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: isDark ? Colors.grey.shade200 : Colors.black87,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2C) : const Color(0xFFF1F2F6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const SizedBox(
          width: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                  width: 8,
                  height: 8,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              Text('...', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingInputBar(bool isLoading) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final keyboardVisible = View.of(context).viewInsets.bottom > 0;

    return Padding(
      padding: EdgeInsets.only(
        bottom: keyboardVisible ? 0 : 92.0,
      ),
      child: Container(
        padding: const EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: 12.0,
        ),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF13131A) : const Color(0xFFF8F9FB),
          border: Border(
            top: BorderSide(
              color: isDark ? const Color(0xFF2E2E3F) : Colors.grey.shade200,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectedFilePath != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8, left: 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2E2E3F) : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isSelectedFileImage ? Icons.image : Icons.picture_as_pdf,
                      size: 20,
                      color: Colors.blue.shade700,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _selectedFileName ?? 'File attached',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: Colors.blue.shade900,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedFilePath = null;
                          _selectedFileName = null;
                        });
                      },
                      child: Icon(Icons.close,
                          size: 18, color: Colors.blue.shade700),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                // Attachment Options Button
                IconButton(
                  icon: const Icon(Icons.attach_file_rounded,
                      color: Color(0xFF0D47A1), size: 28),
                  onPressed: isLoading ? null : _showAttachmentOptions,
                ),
                const SizedBox(width: 8),
                // Text Input Pill
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2E2E3F)
                            : Colors.grey.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              controller: _textController,
                              textDirection:
                                  AppLocalizations.of(context)?.localeName ==
                                          'ar'
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                              style: const TextStyle(
                                  fontFamily: 'Cairo', fontSize: 14),
                              decoration: InputDecoration(
                                hintText: AppLocalizations.of(context)
                                        ?.ask_consultant_hint ??
                                    'Ask the consultant doctor...',
                                hintStyle: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 13,
                                    color: Colors.grey),
                                border: InputBorder.none,
                              ),
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.send_rounded,
                              color: Color(0xFF0D47A1)),
                          onPressed: isLoading ? null : _sendMessage,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteSessionDialog(String sessionId, String userId) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n?.delete_session_title ?? 'Delete Chat Session',
            style: const TextStyle(
                fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
        content: Text(
            l10n?.delete_session_desc ??
                'Are you sure you want to completely delete this conversation from history?',
            style: const TextStyle(fontFamily: 'Cairo')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n?.cancel ?? 'Cancel',
                style:
                    const TextStyle(fontFamily: 'Cairo', color: Colors.grey)),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () {
              Provider.of<AiProvider>(context, listen: false)
                  .deleteSession(sessionId, userId);
              Navigator.pop(context);
            },
            child: Text(l10n?.delete_btn ?? 'Delete',
                style:
                    const TextStyle(fontFamily: 'Cairo', color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryDrawer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.userEmail.isNotEmpty
        ? authProvider.userEmail
        : 'patient_anonymous';

    return Drawer(
      child: Container(
        color: isDark ? const Color(0xFF13131A) : Colors.white,
        child: Column(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1A237E), const Color(0xFF0D47A1)]
                      : [const Color(0xFF3F51B5), const Color(0xFF2196F3)],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.history_edu_rounded,
                        color: Colors.white, size: 40),
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.of(context)?.medical_chat_history ??
                          'Medical Chat History',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ListTile(
              leading:
                  const Icon(Icons.add_comment_rounded, color: Colors.green),
              title: Text(
                AppLocalizations.of(context)?.start_new_chat ??
                    'Start New Chat',
                style: const TextStyle(
                    fontFamily: 'Cairo', fontWeight: FontWeight.bold),
              ),
              onTap: () {
                Navigator.pop(context);
                Provider.of<AiProvider>(context, listen: false)
                    .createNewChat(userId);
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: Consumer<AiProvider>(
                builder: (context, aiProvider, child) {
                  final l10n = AppLocalizations.of(context);
                  if (aiProvider.userSessions.isEmpty) {
                    return Center(
                      child: Text(
                        l10n?.no_past_chats ?? 'No past chats found',
                        style: const TextStyle(
                            fontFamily: 'Cairo', color: Colors.grey),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: aiProvider.userSessions.length,
                    itemBuilder: (context, index) {
                      final sessionId = aiProvider.userSessions[index];
                      final isActive = aiProvider.currentSessionId == sessionId;

                      final displayTitle =
                          aiProvider.getSessionTitle(sessionId, l10n) ??
                              (l10n?.chat_session_num(index + 1) ??
                                  'Chat Session #${index + 1}');

                      return ListTile(
                        leading: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: isActive ? Colors.blue : Colors.grey,
                        ),
                        title: Text(
                          displayTitle,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight:
                                isActive ? FontWeight.bold : FontWeight.normal,
                            color: isActive ? Colors.blue : null,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isActive)
                              const Icon(Icons.check_circle,
                                  color: Colors.green, size: 16),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
                              tooltip: AppLocalizations.of(context)
                                      ?.clear_chat_tooltip ??
                                  'Clear Chat',
                              onPressed: () {
                                _showDeleteSessionDialog(sessionId, userId);
                              },
                            ),
                          ],
                        ),
                        selected: isActive,
                        onTap: () {
                          Navigator.pop(context);
                          aiProvider.loadPastChat(sessionId).then((_) {
                            if (mounted) {
                              WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => _scrollToBottom());
                            }
                          });
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

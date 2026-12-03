import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../l10n/app_localizations.dart';
import '../core/services/api_service.dart';
import '../core/services/database_helper.dart';
// ignore: unused_import
import '../core/services/auth_service.dart';

class AiProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  bool _isLoading = false;
  List<Map<String, String>> _chatMessages = [];
  String? _visionAnalysisResult;
  String? _errorMessage;
  String? _currentSessionId;
  List<String> _userSessions = [];
  final Map<String, String> _sessionTitles = {};

  bool get isLoading => _isLoading;
  List<Map<String, String>> get chatMessages => _chatMessages;
  String? get visionAnalysisResult => _visionAnalysisResult;
  String? get errorMessage => _errorMessage;
  String? get currentSessionId => _currentSessionId;
  List<String> get userSessions => _userSessions;
  Map<String, String> get sessionTitles => _sessionTitles;

  Future<void> initUserSessions(String userId) async {
    debugPrint('[AiProvider] initUserSessions starting for userId: $userId');
    final prefs = await SharedPreferences.getInstance();

    // Load local sessions first
    _userSessions = prefs.getStringList('user_sessions_$userId') ?? [];
    debugPrint('[AiProvider] Loaded local sessions: $_userSessions');

    // If the active session does not belong to the current user, reset it
    final isLocalForCurrentUser = _currentSessionId != null &&
        _currentSessionId!.startsWith('session_${userId}_');
    final isRemoteForCurrentUser = _currentSessionId != null &&
        !_currentSessionId!.startsWith('session_') &&
        _userSessions.contains(_currentSessionId);

    if (_currentSessionId != null &&
        !isLocalForCurrentUser &&
        !isRemoteForCurrentUser) {
      debugPrint(
          '[AiProvider] Resetting currentSessionId $_currentSessionId (doesn\'t belong to $userId)');
      _currentSessionId = null;
      _chatMessages = [];
    }

    try {
      final token = await ApiService.getAuthToken();
      debugPrint(
          '[AiProvider] Token loaded: ${token != null && token.isNotEmpty ? "YES (starts with ${token.substring(0, token.length > 10 ? 10 : token.length)}...)" : "NO"}');

      // Sync sessions from remote backend
      debugPrint('[AiProvider] Calling getChatSessions()...');
      final remoteSessions = await _apiService.getChatSessions();
      if (remoteSessions != null) {
        debugPrint(
            '[AiProvider] getChatSessions returned ${remoteSessions.length} sessions');
        final List<String> remoteIds = [];
        for (var sess in remoteSessions) {
          final sId = sess['session_id'] as String?;
          if (sId != null && sId.isNotEmpty) {
            remoteIds.add(sId);
            if (sess['title'] != null) {
              _sessionTitles[sId] = sess['title'].toString();
            }
          }
        }

        // Retain local-only sessions (start with session_) and all remote sessions
        final merged = <String>{};
        merged.addAll(remoteIds);
        for (final localId in _userSessions) {
          if (localId.startsWith('session_')) {
            merged.add(localId);
          }
        }

        debugPrint('[AiProvider] Merged userSessions: ${merged.toList()}');
        _userSessions = merged.toList();
        _userSessions.sort((a, b) {
          final dateA = _extractDate(a);
          final dateB = _extractDate(b);
          if (dateA != null && dateB != null) {
            return dateB.compareTo(dateA);
          } else if (dateA != null) {
            return -1;
          } else if (dateB != null) {
            return 1;
          }
          return 0;
        });
        await _saveUserSessions(userId);
      } else {
        debugPrint(
            '[AiProvider] Failed to fetch remote sessions (network error). Keeping local cache.');
      }
    } catch (e) {
      debugPrint('[AiProvider] Sync sessions error: $e');
    }

    // Always start with a fresh new chat on app launch
    debugPrint('[AiProvider] Starting fresh new chat for $userId');
    createNewChat(userId);
  }

  void createNewChat(String userId) {
    _chatMessages = [];
    _errorMessage = null;
    _visionAnalysisResult = null;
    _currentSessionId =
        'session_${userId}_${DateTime.now().millisecondsSinceEpoch}';
    notifyListeners();
  }

  DateTime? _extractDate(String sessionId) {
    if (sessionId.contains('_')) {
      final parts = sessionId.split('_');
      if (parts.length >= 3) {
        try {
          return DateTime.fromMillisecondsSinceEpoch(int.parse(parts.last));
        } catch (_) {}
      }
    }
    final title = _sessionTitles[sessionId];
    if (title != null) {
      final regex = RegExp(r'(\d+)/(\d+) (\d+):(\d+)');
      final match = regex.firstMatch(title);
      if (match != null) {
        try {
          final day = int.parse(match.group(1)!);
          final month = int.parse(match.group(2)!);
          final hour = int.parse(match.group(3)!);
          final minute = int.parse(match.group(4)!);
          final now = DateTime.now();
          return DateTime(now.year, month, day, hour, minute);
        } catch (_) {}
      }
    }
    return null;
  }

  String? getSessionTitle(String sessionId, AppLocalizations? l10n) {
    if (_sessionTitles.containsKey(sessionId) &&
        _sessionTitles[sessionId]!.isNotEmpty) {
      return _sessionTitles[sessionId];
    }
    // Fallback parsing local session timestamp strings
    if (sessionId.contains('_')) {
      final parts = sessionId.split('_');
      if (parts.length >= 3) {
        try {
          final ts = int.parse(parts.last);
          final date = DateTime.fromMillisecondsSinceEpoch(ts);
          final dateStr =
              '${date.day}/${date.month} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
          return l10n?.chat_date_title(dateStr) ?? 'Chat: $dateStr';
        } catch (_) {}
      }
    }
    return null;
  }

  Future<void> loadPastChat(String sessionId) async {
    debugPrint('[AiProvider] loadPastChat starting for sessionId: $sessionId');
    _isLoading = true;
    _errorMessage = null;
    _visionAnalysisResult = null;
    _currentSessionId = sessionId;
    notifyListeners();

    bool remoteSuccess = false;
    if (!sessionId.startsWith('session_')) {
      try {
        debugPrint('[AiProvider] Session ID is remote, fetching messages...');
        final remoteMsgs = await _apiService.getChatMessages(sessionId);
        debugPrint(
            '[AiProvider] Remote getChatMessages returned ${remoteMsgs.length} messages: $remoteMsgs');
        if (remoteMsgs.isNotEmpty) {
          _chatMessages = remoteMsgs.map((m) {
            return {
              'sender': m['role'] == 'assistant' ? 'ai' : 'user',
              'text': m['content']?.toString() ?? '',
            };
          }).toList();

          await _saveChatHistory(sessionId, _chatMessages);
          remoteSuccess = true;
        } else {
          debugPrint('[AiProvider] Remote messages are empty.');
        }
      } catch (e) {
        debugPrint(
            '[AiProvider] Error fetching chat messages from backend: $e');
      }
    } else {
      debugPrint(
          '[AiProvider] Session ID is local (starts with session_). Skipping remote messages fetch.');
    }

    if (!remoteSuccess) {
      try {
        debugPrint(
            '[AiProvider] Loading session $sessionId from local SharedPreferences...');
        final prefs = await SharedPreferences.getInstance();
        final jsonStr = prefs.getString('chat_history_$sessionId');
        if (jsonStr != null) {
          final decoded = json.decode(jsonStr) as List;
          _chatMessages = decoded
              .map((item) => Map<String, String>.from(item as Map))
              .toList();
          debugPrint(
              '[AiProvider] Successfully loaded ${_chatMessages.length} messages from local SharedPreferences.');
        } else {
          _chatMessages = [];
          debugPrint(
              '[AiProvider] No local chat history found for $sessionId.');
        }
      } catch (e) {
        _errorMessage = 'Failed to load chat history: $e';
        debugPrint('[AiProvider] Local load error: $_errorMessage');
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> deleteSession(String sessionId, String userId) async {
    _userSessions.remove(sessionId);
    await _saveUserSessions(userId);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('chat_history_$sessionId');

    if (!sessionId.startsWith('session_')) {
      try {
        await _apiService.deleteChatSession(sessionId);
        debugPrint('[AiProvider] Deleted session $sessionId on backend');
      } catch (e) {
        debugPrint('[AiProvider] Error deleting session on backend: $e');
      }
    }

    if (_currentSessionId == sessionId) {
      createNewChat(userId);
    } else {
      notifyListeners();
    }
  }

  Future<String> _ensureBackendSession(String patientId) async {
    if (_currentSessionId != null &&
        _currentSessionId!.startsWith('session_')) {
      try {
        final tempId = _currentSessionId!;
        final title = getSessionTitle(tempId, null) ?? 'New Chat';
        final sessionData = await _apiService.createChatSession(title, 'GPT-4');
        if (sessionData != null) {
          final backendId =
              (sessionData['session_id'] ?? sessionData['id']) as String?;
          if (backendId != null && backendId.isNotEmpty) {
            final index = _userSessions.indexOf(tempId);
            if (index != -1) {
              _userSessions[index] = backendId;
            } else {
              _userSessions.insert(0, backendId);
            }

            final prefs = await SharedPreferences.getInstance();
            final localHistory = prefs.getString('chat_history_$tempId');
            if (localHistory != null) {
              await prefs.setString('chat_history_$backendId', localHistory);
              await prefs.remove('chat_history_$tempId');
            }

            _currentSessionId = backendId;
            _sessionTitles[backendId] = title;
            await _saveUserSessions(patientId);
          }
        }
      } catch (e) {
        print('[AiProvider] Error ensuring backend session: $e');
      }
    } else {
      if (_currentSessionId != null &&
          !_userSessions.contains(_currentSessionId!)) {
        _userSessions.insert(0, _currentSessionId!);
        _saveUserSessions(patientId);
      }
    }
    return _currentSessionId!;
  }

  Future<void> _syncMessageToBackend(
      String sessionId, Map<String, String> msg) async {
    if (sessionId.startsWith('session_')) return;
    try {
      final role = msg['sender'] == 'user' ? 'user' : 'assistant';
      final text = msg['text'] ?? '';
      if (text.isNotEmpty) {
        await _apiService.saveChatMessage(sessionId, text, role);
      }
    } catch (e) {
      print('[AiProvider] Error syncing message to backend: $e');
    }
  }

  Future<void> sendChat(String message, String patientId) async {
    if (_currentSessionId == null || _currentSessionId!.isEmpty) {
      createNewChat(patientId);
    }

    _isLoading = true;
    _errorMessage = null;
    final userMsg = {'sender': 'user', 'text': message};
    _chatMessages.add(userMsg);
    notifyListeners();

    // Ensure session is initialized on backend
    final String actualSessionId = await _ensureBackendSession(patientId);

    // Save history locally
    await _saveChatHistory(actualSessionId, _chatMessages);

    // Sync user message to backend
    await _syncMessageToBackend(actualSessionId, userMsg);

    try {
      final response = await _apiService.sendChatMessage(
        message: message,
        sessionId: actualSessionId,
      );

      if (response['success'] == true && response['data'] != null) {
        final rawData = response['data'];
        String reply = 'عذراً، لم أستطع فهم هذا الاستفسار.';

        if (rawData is String) {
          reply = rawData;
        } else if (rawData is Map) {
          reply = rawData['reply'] as String? ??
              rawData['response'] as String? ??
              rawData['message'] as String? ??
              rawData['content'] as String? ??
              rawData['text'] as String? ??
              rawData['ai_response'] as String? ??
              'عذراً، لم أستطع فهم هذا الاستفسار.';
        }

        final aiMsg = {'sender': 'ai', 'text': reply};
        _chatMessages.add(aiMsg);
        await _saveChatHistory(actualSessionId, _chatMessages);

        // Sync AI response to backend
        await _syncMessageToBackend(actualSessionId, aiMsg);
      } else {
        _errorMessage = response['message'] as String? ??
            'فشل الاتصال بخادم الذكاء الاصطناعي';
        _chatMessages.add({'sender': 'ai', 'text': _errorMessage!});
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _chatMessages.add({
        'sender': 'ai',
        'text': 'حدث خطأ أثناء إرسال الرسالة: $_errorMessage'
      });
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> analyzeDocument({
    required String filePath,
    required String patientId,
    required String fileName,
    required String message,
  }) async {
    if (_currentSessionId == null || _currentSessionId!.isEmpty) {
      createNewChat(patientId);
    }

    _isLoading = true;
    _errorMessage = null;
    _visionAnalysisResult = null;

    final userMsg = {
      'sender': 'user',
      'text': '📎 تم إرفاق ملف طبي للتحليل: $fileName${message.isNotEmpty ? '\n💬 الاستفسار: $message' : ''}'
    };
    _chatMessages.add(userMsg);
    notifyListeners();

    // Ensure session is initialized on backend
    final String actualSessionId = await _ensureBackendSession(patientId);
    await _saveChatHistory(actualSessionId, _chatMessages);
    await _syncMessageToBackend(actualSessionId, userMsg);

    try {
      final isPdf = fileName.toLowerCase().endsWith('.pdf') ||
          filePath.toLowerCase().endsWith('.pdf');

      if (isPdf) {
        // STEP 1: Client-Side PDF Text Extraction
        final bytes = await File(filePath).readAsBytes();
        final PdfDocument document = PdfDocument(inputBytes: bytes);
        final String extractedText = PdfTextExtractor(document).extractText();
        document.dispose();

        if (extractedText.trim().isEmpty) {
          throw Exception(
              'عذراً، لم نتمكن من استخراج النصوص من هذا الملف. قد يكون ملف PDF عبارة عن صور ممسوحة ضوئياً غير مدعومة بعد.');
        }

        // Query local SQLite for patient context (history & past reports)
        final dbHelper = DatabaseHelper();

        // 1. Fixed Medical History
        String historyContext = 'التاريخ الطبي الثابت للمريض:\n';
        try {
          final prefs = await SharedPreferences.getInstance();
          final userAge = prefs.getInt('user_age');
          if (userAge != null && userAge > 0) {
            historyContext += '- العمر: $userAge سنة\n';
          }

          final history = await dbHelper.getMedicalHistory(patientId);
          if (history != null) {
            if (history.gender != null && history.gender!.isNotEmpty) {
              historyContext +=
                  '- الجنس: ${history.gender == "male" ? "ذكر" : history.gender == "female" ? "أنثى" : history.gender}\n';
            }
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
        } catch (e) {
          historyContext += 'لا يوجد ملف طبي مسجل حالياً.\n';
        }

        // 2. Previous AI Reports
        String pastReportsContext = 'تقارير المريض السابقة كاملة:\n';
        try {
          final localReports = await dbHelper.getAiReports(patientId);
          if (localReports.isNotEmpty) {
            for (var r in localReports) {
              pastReportsContext +=
                  '--- تقرير بتاريخ ${r['created_at']} ---\n${r['report_text']}\n\n';
            }
          } else {
            pastReportsContext += 'لا توجد تقارير سابقة.\n';
          }
        } catch (e) {
          pastReportsContext += 'لا توجد تقارير سابقة.\n';
        }

        const baseInstructions =
            "الرجاء تحليل هذا الملف الطبي المرفوع واستخراج النتائج والتوصيات بدقة باللغة العربية.\n"
            "يرجى صياغة تقرير طبي ملخص (Mini Report) يوضح:\n"
            "1. التحليل الطبي للنتائج الموجودة في الملف مقارنةً بالقديمة وسياق المريض.\n"
            "2. تقييم مستوى الخطورة (low/medium/high/critical) بوضوح.\n"
            "3. توصيات محددة للمريض.\n"
            "يرجى كتابة التقرير بلغة طبية رصينة ومفهومة للمريض.";

        final userQuery = message.isNotEmpty
            ? "\n\nاستفسار المريض: $message\nيرجى الإجابة على الاستفسار بناءً على الملف المرفق."
            : "";

        final pdfContext =
            "\n--- محتوى الملف المرفق ($fileName) ---\n$extractedText\n--------------------------------\n";

        // This combines all context + extracted PDF + user query directly into the prompt without arbitrary truncation.
        final prompt =
            "$historyContext\n$pastReportsContext\n$baseInstructions$pdfContext$userQuery";

        // STEP 2: Send everything to the chat model
        final chatResponse = await _apiService.sendChatMessage(
          message: prompt,
          sessionId: _currentSessionId,
        );

        if (chatResponse['success'] == true && chatResponse['data'] != null) {
          final rawData = chatResponse['data'];
          String reply = 'عذراً، لم أستطع فهم هذا الاستفسار.';

          if (rawData is String) {
            reply = rawData;
          } else if (rawData is Map) {
            reply = rawData['reply'] as String? ??
                rawData['response'] as String? ??
                rawData['message'] as String? ??
                rawData['content'] as String? ??
                rawData['text'] as String? ??
                rawData['ai_response'] as String? ??
                'عذراً، لم أستطع فهم هذا الاستفسار.';
          }

          _visionAnalysisResult = reply;
          final aiMsg = {'sender': 'ai', 'text': reply};
          _chatMessages.add(aiMsg);
          await _saveChatHistory(_currentSessionId!, _chatMessages);
          await _syncMessageToBackend(_currentSessionId!, aiMsg);
        } else {
          _errorMessage =
              chatResponse['message'] as String? ?? 'فشل تحليل الملف الطبي';
          final errorMsg = {
            'sender': 'ai',
            'text': '❌ فشل تحليل الملف الطبي: $_errorMessage'
          };
          _chatMessages.add(errorMsg);
          await _saveChatHistory(_currentSessionId!, _chatMessages);
          await _syncMessageToBackend(_currentSessionId!, errorMsg);
        }
      } else {
        // Image Upload (Keep current logic completely intact)
        final response = await _apiService.uploadMedicalImage(
          filePath: filePath,
          patientId: patientId,
          message: message,
        );

        if (response['success'] == true && response['data'] != null) {
          final rawData = response['data'];
          if (rawData is String) {
            _visionAnalysisResult = rawData;
          } else if (rawData is Map) {
            _visionAnalysisResult = (rawData['analysis'] ??
                    rawData['refined'] ??
                    rawData['result'] ??
                    rawData)
                ?.toString();
          } else {
            _visionAnalysisResult = rawData.toString();
          }

          if (_visionAnalysisResult != null &&
              _visionAnalysisResult!.isNotEmpty) {
            final aiMsg = {'sender': 'ai', 'text': _visionAnalysisResult!};
            _chatMessages.add(aiMsg);
            await _saveChatHistory(_currentSessionId!, _chatMessages);
            await _syncMessageToBackend(_currentSessionId!, aiMsg);
          }
        } else {
          _errorMessage =
              response['message'] as String? ?? 'فشل تحليل الملف الطبي';
          final errorMsg = {
            'sender': 'ai',
            'text': '❌ فشل تحليل الملف الطبي: $_errorMessage'
          };
          _chatMessages.add(errorMsg);
          await _saveChatHistory(_currentSessionId!, _chatMessages);
          await _syncMessageToBackend(_currentSessionId!, errorMsg);
        }
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      final errorMsg = {
        'sender': 'ai',
        'text': '❌ حدث خطأ أثناء تحليل الملف: $_errorMessage'
      };
      _chatMessages.add(errorMsg);
      await _saveChatHistory(_currentSessionId!, _chatMessages);
      await _syncMessageToBackend(_currentSessionId!, errorMsg);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveUserSessions(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('user_sessions_$userId', _userSessions);
  }

  Future<void> _saveChatHistory(
      String sessionId, List<Map<String, String>> messages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('chat_history_$sessionId', json.encode(messages));
  }

  void clearChat() {
    _chatMessages.clear();
    _errorMessage = null;
    _visionAnalysisResult = null;
    if (_currentSessionId != null) {
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove('chat_history_$_currentSessionId');
      });
    }
    notifyListeners();
  }

  void clearAndReset() {
    _chatMessages = [];
    _errorMessage = null;
    _visionAnalysisResult = null;
    _currentSessionId = null;
    _userSessions = [];
    _sessionTitles.clear();
    notifyListeners();
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_filex/open_filex.dart';
import '../../models/vital_sign.dart';
import '../../models/medical_history.dart';

/// PDF Report Service - Arabic RTL Medical EHR Generator
///
/// Generates professional, RTL-supported Arabic PDF medical reports
/// with AI diagnostic summaries.
///
/// Features:
/// - Full Arabic RTL support with Cairo font
/// - Professional medical layout
/// - Vitals table with timestamps
/// - Medical history context
/// - AI diagnostic summary
/// - Direct share via WhatsApp/Email
///
/// Usage:
/// ```dart
/// await PdfReportService.generateAndShareEhrReport(
///   patientName: 'Ahmed Mohamed Abdallah',
///   patientAge: 41,
///   patientGender: 'Male',
///   patientId: 'patient_123',
///   vitals: vitalSignsList,
///   medicalHistory: history,
///   aiDiagnosticSummary: aiSummary,
/// );
/// ```
class PdfReportService {
  // Professional medical colors
  static const _primaryBlue = PdfColor.fromInt(0xFF005EB8); // NHS Blue
  static const _darkGrey = PdfColor.fromInt(0xFF333333);
  static const _mediumGrey = PdfColor.fromInt(0xFF666666);
  static const _lightGrey = PdfColor.fromInt(0xFFF5F5F5);
  static const _borderGrey = PdfColor.fromInt(0xFFE0E0E0);
  static const _white = PdfColors.white;

  /// Generate and share EHR PDF Report
  ///
  /// Parameters:
  /// - [patientName]: Patient full name (Arabic)
  /// - [patientAge]: Patient age
  /// - [patientGender]: Patient gender (Arabic)
  /// - [patientId]: Patient unique identifier
  /// - [vitals]: List of vital sign readings
  /// - [medicalHistory]: Patient medical history
  /// - [aiDiagnosticSummary]: AI-generated diagnostic summary (Arabic)
  static Future<void> generateAndShareEhrReport({
    required String patientName,
    required int patientAge,
    required String patientGender,
    required String patientId,
    required List<VitalSign> vitals,
    required MedicalHistory medicalHistory,
    required String aiDiagnosticSummary,
  }) async {
    try {
      debugPrint('[PdfReport] Generating EHR report for: $patientName');

      // Create PDF document
      final pdf = pw.Document();

      // Load Arabic font (Cairo)
      final arabicFont = await _loadArabicFont();
      final arabicFontBold = await _loadArabicFontBold();

      // Build PDF pages
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          textDirection: pw.TextDirection.rtl, // CRITICAL: RTL support
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                _buildHeader(arabicFontBold, patientId),

                pw.SizedBox(height: 20),

                // Patient Info Section
                _buildPatientInfoSection(
                  arabicFont,
                  arabicFontBold,
                  patientName,
                  patientAge,
                  patientGender,
                  patientId,
                ),

                pw.SizedBox(height: 20),

                // Vitals Table
                _buildVitalsTable(
                  arabicFont,
                  arabicFontBold,
                  vitals,
                ),

                pw.SizedBox(height: 20),

                // Medical Context
                _buildMedicalContextSection(
                  arabicFont,
                  arabicFontBold,
                  medicalHistory,
                ),

                pw.SizedBox(height: 20),

                // AI Diagnostic Summary
                _buildAiSummarySection(
                  arabicFont,
                  arabicFontBold,
                  aiDiagnosticSummary,
                ),

                pw.Spacer(),

                // Footer
                _buildFooter(arabicFont),
              ],
            );
          },
        ),
      );

      // Generate PDF bytes
      final bytes = await pdf.save();

      debugPrint(
          '[PdfReport] ✅ PDF generated successfully (${bytes.length} bytes)');

      // Share PDF directly (WhatsApp, Email, etc.)
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'EHR_Report_${patientId}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );

      debugPrint('[PdfReport] ✅ Share dialog opened');
    } catch (e, stackTrace) {
      debugPrint('[PdfReport] ❌ Error generating report: $e');
      debugPrint('[PdfReport] Stack trace: $stackTrace');
      rethrow;
    }
  }

  // ==================== PDF Sections ====================

  /// Build Report Header
  static pw.Widget _buildHeader(pw.Font font, String patientId) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Clinic Name and Info
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'مستوصف الذكاء الاصطناعي',
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 24,
                    color: _primaryBlue,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'تقرير طبي شامل',
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 14,
                    color: _mediumGrey,
                  ),
                ),
              ],
            ),
            // Logo placeholder
            pw.Container(
              width: 60,
              height: 60,
              decoration: pw.BoxDecoration(
                color: _primaryBlue,
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Center(
                child: pw.Text(
                  'AI',
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 18,
                    color: _white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),

        pw.SizedBox(height: 12),

        // Timestamp
        pw.Text(
          'تاريخ الإنشاء: ${_formatDateTime(DateTime.now())}',
          style: pw.TextStyle(
            font: font,
            fontSize: 11,
            color: _mediumGrey,
          ),
        ),

        pw.SizedBox(height: 8),

        // Divider
        pw.Container(
          height: 2,
          color: _primaryBlue,
        ),
      ],
    );
  }

  /// Build Patient Info Section
  static pw.Widget _buildPatientInfoSection(
    pw.Font font,
    pw.Font boldFont,
    String name,
    int age,
    String gender,
    String patientId,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Section Title
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          color: _primaryBlue,
          child: pw.Text(
            'معلومات المريض',
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 16,
              color: _white,
            ),
          ),
        ),

        pw.SizedBox(height: 12),

        // Info Grid
        pw.Table(
          border: pw.TableBorder.all(color: _borderGrey, width: 1),
          children: [
            _buildInfoRow(boldFont, font, 'الاسم الكامل', name),
            _buildInfoRow(boldFont, font, 'العمر', '$age سنة'),
            _buildInfoRow(boldFont, font, 'الجنس', gender),
            _buildInfoRow(boldFont, font, 'رقم المريض', patientId),
          ],
        ),
      ],
    );
  }

  /// Build Vitals Table
  static pw.Widget _buildVitalsTable(
    pw.Font font,
    pw.Font boldFont,
    List<VitalSign> vitals,
  ) {
    // Get latest vitals by type
    final latestVitals = <String, VitalSign>{};
    for (final vital in vitals) {
      final type = vital.type.toString();
      if (!latestVitals.containsKey(type) ||
          vital.timestamp.isAfter(latestVitals[type]!.timestamp)) {
        latestVitals[type] = vital;
      }
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Section Title
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          color: _primaryBlue,
          child: pw.Text(
            'القراءات الحيوية الأخيرة',
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 16,
              color: _white,
            ),
          ),
        ),

        pw.SizedBox(height: 12),

        // Table
        pw.Table(
          border: pw.TableBorder.all(color: _borderGrey, width: 1),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(2),
            2: const pw.FlexColumnWidth(3),
          },
          children: [
            // Header Row
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _lightGrey),
              children: [
                _buildTableCell('القيمة', boldFont, isHeader: true),
                _buildTableCell('النوع', boldFont, isHeader: true),
                _buildTableCell('الوقت', boldFont, isHeader: true),
              ],
            ),

            // Data Rows
            ...latestVitals.values.map((vital) {
              return pw.TableRow(
                children: [
                  _buildTableCell(_formatVitalValue(vital), font),
                  _buildTableCell(_getVitalTypeName(vital.type), font),
                  _buildTableCell(_formatTime(vital.timestamp), font),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }

  /// Build Medical Context Section
  static pw.Widget _buildMedicalContextSection(
    pw.Font font,
    pw.Font boldFont,
    MedicalHistory medicalHistory,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Section Title
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          color: _primaryBlue,
          child: pw.Text(
            'السياق الطبي',
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 16,
              color: _white,
            ),
          ),
        ),

        pw.SizedBox(height: 12),

        // Chronic Diseases
        if (medicalHistory.chronicDiseases.isNotEmpty) ...[
          pw.Text(
            'الأمراض المزمنة:',
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 13,
              color: _darkGrey,
            ),
          ),
          pw.SizedBox(height: 6),
          ...medicalHistory.chronicDiseases.map((disease) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4, right: 12),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('• ', style: pw.TextStyle(font: font, fontSize: 12)),
                  pw.Expanded(
                    child: pw.Text(
                      disease,
                      style: pw.TextStyle(font: font, fontSize: 12),
                    ),
                  ),
                ],
              ),
            );
          }),
          pw.SizedBox(height: 12),
        ],

        // Current Medications
        if (medicalHistory.currentMedications.isNotEmpty) ...[
          pw.Text(
            'الأدوية الحالية:',
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 13,
              color: _darkGrey,
            ),
          ),
          pw.SizedBox(height: 6),
          ...medicalHistory.currentMedications.map((medication) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4, right: 12),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('• ', style: pw.TextStyle(font: font, fontSize: 12)),
                  pw.Expanded(
                    child: pw.Text(
                      medication,
                      style: pw.TextStyle(font: font, fontSize: 12),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],

        // If no data
        if (medicalHistory.chronicDiseases.isEmpty &&
            medicalHistory.currentMedications.isEmpty)
          pw.Text(
            'لا توجد بيانات طبية مسجلة',
            style: pw.TextStyle(
              font: font,
              fontSize: 12,
              color: _mediumGrey,
              fontStyle: pw.FontStyle.italic,
            ),
          ),
      ],
    );
  }

  /// Build AI Diagnostic Summary Section
  static pw.Widget _buildAiSummarySection(
    pw.Font font,
    pw.Font boldFont,
    String summary,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Section Title
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          color: _primaryBlue,
          child: pw.Row(
            children: [
              pw.Text(
                '✨ ',
                style: pw.TextStyle(font: font, fontSize: 16),
              ),
              pw.Text(
                'ملخص الذكاء الاصطناعي التشخيصي',
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 16,
                  color: _white,
                ),
              ),
            ],
          ),
        ),

        pw.SizedBox(height: 12),

        // Summary Box
        pw.Container(
          padding: const pw.EdgeInsets.all(16),
          decoration: pw.BoxDecoration(
            color: _lightGrey,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: _primaryBlue, width: 2),
          ),
          child: pw.Text(
            summary,
            style: pw.TextStyle(
              font: font,
              fontSize: 13,
              color: _darkGrey,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }

  /// Build Footer
  static pw.Widget _buildFooter(pw.Font font) {
    return pw.Column(
      children: [
        // Divider
        pw.Container(
          height: 1,
          color: _borderGrey,
        ),

        pw.SizedBox(height: 8),

        // Disclaimer
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: PdfColors.red50,
            borderRadius: pw.BorderRadius.circular(6),
            border: pw.Border.all(color: PdfColors.red, width: 1),
          ),
          child: pw.Text(
            '⚠️ تنويه: هذا التقرير تم توليده بواسطة الذكاء الاصطناعي ويجب مراجعته من قبل طبيب مختص',
            style: pw.TextStyle(
              font: font,
              fontSize: 10,
              color: PdfColors.red900,
              height: 1.4,
            ),
            textAlign: pw.TextAlign.center,
          ),
        ),

        pw.SizedBox(height: 8),

        // Page info
        pw.Text(
          'صفحة 1 من 1',
          style: pw.TextStyle(
            font: font,
            fontSize: 9,
            color: _mediumGrey,
          ),
        ),
      ],
    );
  }

  // ==================== Helper Methods ====================

  /// Build info table row
  static pw.TableRow _buildInfoRow(
    pw.Font boldFont,
    pw.Font font,
    String label,
    String value,
  ) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(
            value,
            style: pw.TextStyle(font: font, fontSize: 12),
          ),
        ),
        pw.Container(
          color: _lightGrey,
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 12,
              color: _darkGrey,
            ),
          ),
        ),
      ],
    );
  }

  /// Build table cell
  static pw.Widget _buildTableCell(
    String text,
    pw.Font font, {
    bool isHeader = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontSize: isHeader ? 12 : 11,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }

  /// Format vital value
  static String _formatVitalValue(VitalSign vital) {
    if (vital.secondaryValue != null &&
        vital.type == VitalSignType.bloodPressure) {
      return '${vital.value.toInt()}/${vital.secondaryValue!.toInt()} mmHg';
    }

    final unit = _getVitalUnit(vital.type);
    return '${vital.value.toStringAsFixed(1)} $unit';
  }

  /// Get vital type name in Arabic
  static String _getVitalTypeName(VitalSignType type) {
    switch (type) {
      case VitalSignType.heartRate:
        return 'معدل ضربات القلب';
      case VitalSignType.spO2:
        return 'نسبة الأكسجين';
      case VitalSignType.bloodPressure:
        return 'ضغط الدم';
      case VitalSignType.temperature:
        return 'درجة الحرارة';
    }
  }

  /// Get vital unit
  static String _getVitalUnit(VitalSignType type) {
    switch (type) {
      case VitalSignType.heartRate:
        return 'نبضة/دقيقة';
      case VitalSignType.spO2:
        return '%';
      case VitalSignType.bloodPressure:
        return 'mmHg';
      case VitalSignType.temperature:
        return '°C';
    }
  }

  /// Format date time
  static String _formatDateTime(DateTime dateTime) {
    final formatter = DateFormat('yyyy/MM/dd - HH:mm', 'ar');
    return formatter.format(dateTime);
  }

  /// Format time
  static String _formatTime(DateTime dateTime) {
    final formatter = DateFormat('HH:mm', 'ar');
    return formatter.format(dateTime);
  }

  /// Load Arabic font (Cairo Regular)
  static Future<pw.Font> _loadArabicFont() async {
    final fontData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    return pw.Font.ttf(fontData);
  }

  /// Load Arabic font (Cairo Bold)
  static Future<pw.Font> _loadArabicFontBold() async {
    final fontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    return pw.Font.ttf(fontData);
  }

  /// Export Full Patient Profile PDF
  static Future<void> exportFullProfilePdf({
    required String patientName,
    required int patientAge,
    String? patientBirthDate,
    required String patientGender,
    required MedicalHistory? medicalHistory,
    required List<Map<String, dynamic>> aiReports,
    required List<Map<String, dynamic>> doctorReports,
  }) async {
    try {
      final pdf = pw.Document();
      final arabicFont = await _loadArabicFont();
      final arabicFontBold = await _loadArabicFontBold();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          textDirection: pw.TextDirection.rtl,
          build: (context) {
            return [
              _buildHeader(arabicFontBold, 'Patient Profile'),
              pw.SizedBox(height: 20),
              
              // Personal Data
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                color: _primaryBlue,
                child: pw.Text('البيانات الشخصية', style: pw.TextStyle(font: arabicFontBold, fontSize: 16, color: _white)),
              ),
              pw.SizedBox(height: 12),
              pw.Table(
                border: pw.TableBorder.all(color: _borderGrey, width: 1),
                children: [
                  _buildInfoRow(arabicFontBold, arabicFont, 'الاسم الكامل', patientName),
                  _buildInfoRow(arabicFontBold, arabicFont, 'العمر', '$patientAge سنة'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الجنس', patientGender),
                  _buildInfoRow(arabicFontBold, arabicFont, 'تاريخ الميلاد', patientBirthDate ?? 'غير محدد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'المهنة', medicalHistory?.occupation ?? 'غير محدد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الحالة الاجتماعية', medicalHistory?.maritalStatus ?? 'غير محدد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'جهة اتصال الطوارئ', '${medicalHistory?.emergencyContactName ?? ''} - ${medicalHistory?.emergencyContactPhone ?? ''} (${medicalHistory?.emergencyContactRelation ?? ''})'),
                ],
              ),
              pw.SizedBox(height: 20),

              // Physical & Medical History
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                color: _primaryBlue,
                child: pw.Text('القياسات الجسدية والتاريخ الطبي', style: pw.TextStyle(font: arabicFontBold, fontSize: 16, color: _white)),
              ),
              pw.SizedBox(height: 12),
              pw.Table(
                border: pw.TableBorder.all(color: _borderGrey, width: 1),
                children: [
                  _buildInfoRow(arabicFontBold, arabicFont, 'الطول', '${medicalHistory?.height ?? '-'} سم'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الوزن', '${medicalHistory?.weight ?? '-'} كجم'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'فصيلة الدم', medicalHistory?.bloodType ?? 'غير محدد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'مؤشر كتلة الجسم', medicalHistory?.bmi?.toStringAsFixed(1) ?? '-'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الأمراض المزمنة', medicalHistory?.chronicDiseases.join(', ') ?? 'لا يوجد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الحساسيات', medicalHistory?.allergies.join(', ') ?? 'لا يوجد'),
                  _buildInfoRow(arabicFontBold, arabicFont, 'الأدوية الحالية', medicalHistory?.currentMedications.join(', ') ?? 'لا يوجد'),
                ],
              ),
              pw.SizedBox(height: 20),

              // AI Reports
              if (aiReports.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  color: _primaryBlue,
                  child: pw.Text('تقارير الذكاء الاصطناعي السابقة', style: pw.TextStyle(font: arabicFontBold, fontSize: 16, color: _white)),
                ),
                pw.SizedBox(height: 12),
                ...aiReports.map((report) {
                  return pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 12),
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _borderGrey),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('التاريخ: ${report['created_at'] ?? ''}', style: pw.TextStyle(font: arabicFontBold, fontSize: 12)),
                        pw.SizedBox(height: 4),
                        pw.Text(report['report_text'] ?? '', style: pw.TextStyle(font: arabicFont, fontSize: 11)),
                      ],
                    ),
                  );
                }),
                pw.SizedBox(height: 20),
              ],

              // Doctor Diagnoses
              if (doctorReports.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  color: _primaryBlue,
                  child: pw.Text('تقارير الطبيب المعتمدة', style: pw.TextStyle(font: arabicFontBold, fontSize: 16, color: _white)),
                ),
                pw.SizedBox(height: 12),
                ...doctorReports.map((doc) {
                  return pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 12),
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _primaryBlue, width: 2),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('الطبيب: ${doc['doctor_name'] ?? ''} - التاريخ: ${doc['created_at'] ?? ''}', style: pw.TextStyle(font: arabicFontBold, fontSize: 12, color: _primaryBlue)),
                        pw.SizedBox(height: 4),
                        pw.Text('التشخيص: ${doc['diagnosis'] ?? ''}', style: pw.TextStyle(font: arabicFontBold, fontSize: 11)),
                        if (doc['notes'] != null && doc['notes'].toString().isNotEmpty) ...[
                          pw.SizedBox(height: 4),
                          pw.Text('ملاحظات: ${doc['notes']}', style: pw.TextStyle(font: arabicFont, fontSize: 11)),
                        ]
                      ],
                    ),
                  );
                }),
              ],
            ];
          },
          footer: (context) => _buildFooter(arabicFont),
        ),
      );

      final bytes = await pdf.save();
      final filename = 'Full_Profile_${patientName}_${DateTime.now().millisecondsSinceEpoch}.pdf';

      if (Platform.isAndroid) {
        var status = await Permission.storage.status;
        if (!status.isGranted) {
          await Permission.storage.request();
        }
        
        try {
          // Attempt to save directly to the public Downloads folder on Android
          final downloadDir = Directory('/storage/emulated/0/Download');
          if (!await downloadDir.exists()) {
            await downloadDir.create(recursive: true);
          }
          final file = File('${downloadDir.path}/$filename');
          await file.writeAsBytes(bytes);
          debugPrint('[PdfReport] Saved successfully to Downloads: ${file.path}');
          
          // Open the file so the user can view it immediately
          await OpenFilex.open(file.path);
        } catch (e) {
          debugPrint('[PdfReport] Failed to save to Downloads ($e), falling back to share sheet...');
          await Printing.sharePdf(bytes: bytes, filename: filename);
        }
      } else {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      }
    } catch (e) {
      debugPrint('[PdfReport] ❌ Error exporting full profile: $e');
      rethrow;
    }
  }
}

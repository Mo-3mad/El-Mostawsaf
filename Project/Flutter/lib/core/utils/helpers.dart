import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';

class CapitalizeWordsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    StringBuffer buffer = StringBuffer();
    bool capitalizeNext = true;
    for (int i = 0; i < newValue.text.length; i++) {
      String char = newValue.text[i];
      if (capitalizeNext && char.trim().isNotEmpty) {
        buffer.write(char.toUpperCase());
        capitalizeNext = false;
      } else {
        buffer.write(char);
      }
      if (char == ' ') {
        capitalizeNext = true;
      }
    }
    return TextEditingValue(
      text: buffer.toString(),
      selection: newValue.selection,
    );
  }
}

class CapitalizeSentencesFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    if (newValue.text.length == 1) {
      return TextEditingValue(
        text: newValue.text.toUpperCase(),
        selection: newValue.selection,
      );
    }
    return newValue; // Simplified for now, just auto-capitalize first letter of the input, but we can do full sentence.
  }
}


class Helpers {
  // Get localized specialty name
  static String getLocalizedSpecialty(BuildContext context, String specialty) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return specialty;
    
    switch (specialty.trim().toLowerCase()) {
      case 'cardiology':
        return l10n.cardiology;
      case 'general medicine':
        return l10n.general_medicine;
      case 'pediatrics':
        return l10n.pediatrics;
      case 'orthopedics':
        return l10n.orthopedics;
      case 'dermatology':
        return l10n.dermatology;
      case 'neurology':
        return l10n.neurology;
      case 'ophthalmology':
        return l10n.ophthalmology;
      case 'dentistry':
        return l10n.dentistry;
      case 'gynecology':
        return l10n.gynecology;
      case 'psychiatry':
        return l10n.psychiatry;
      case 'ent':
        return l10n.ent;
      case 'general surgery':
        return l10n.general_surgery;
      case 'urology':
        return l10n.urology;
      case 'pulmonology':
        return l10n.pulmonology;
      case 'endocrinology':
        return l10n.endocrinology;
      default:
        return specialty;
    }
  }

  // Get localized appointment status name
  static String getLocalizedStatus(BuildContext context, String status) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return status;
    switch (status.trim().toLowerCase()) {
      case 'pending':
        return l10n.status_pending;
      case 'confirmed':
        return l10n.status_confirmed;
      case 'scheduled':
        return l10n.status_scheduled;
      case 'completed':
        return l10n.status_completed;
      case 'cancelled':
        return l10n.status_cancelled;
      case 'ignored':
        return l10n.status_ignored;
      default:
        return status;
    }
  }

  // Get localized date
  static String getLocalizedDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).languageCode;
    if (locale == 'ar') {
      final monthsAr = [
        'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
        'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
      ];
      return '${date.day} ${monthsAr[date.month - 1]} ${date.year}';
    } else {
      final monthsEn = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${date.day} ${monthsEn[date.month - 1]} ${date.year}';
    }
  }

  // Get localized time
  static String getLocalizedTime(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).languageCode;
    final hour = date.hour;
    final minute = date.minute.toString().padLeft(2, '0');
    if (locale == 'ar') {
      final period = hour >= 12 ? 'م' : 'ص';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$displayHour:$minute $period';
    } else {
      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$displayHour:$minute $period';
    }
  }

  // Get localized availability status
  static String getLocalizedAvailability(BuildContext context, bool isAvailable) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return isAvailable ? 'Available' : 'Busy';
    return isAvailable ? l10n.available : l10n.busy;
  }
  // Format date
  static String formatDate(DateTime date) {
    // TODO: Replace with DateFormat when implementing intl package
    return '${date.day}/${date.month}/${date.year}';
  }
  
  // Format time
  static String formatTime(DateTime time) {
    // TODO: Replace with DateFormat when implementing intl package
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
  
  // Format date and time
  static String formatDateTime(DateTime dateTime) {
    // TODO: Replace with DateFormat when implementing intl package
    return '${formatDate(dateTime)} ${formatTime(dateTime)}';
  }
  
  // Format relative time
  static String formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
  
  // Format currency
  static String formatCurrency(double amount) {
    // TODO: Replace with NumberFormat when implementing intl package
    return '\$${amount.toStringAsFixed(2)}';
  }
  
  // Format percentage
  static String formatPercentage(double value) {
    return '${(value * 100).toStringAsFixed(1)}%';
  }
  
  // Get health status color
  static Color getHealthStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'excellent':
        return Colors.green;
      case 'good':
        return Colors.lightGreen;
      case 'fair':
        return Colors.orange;
      case 'needs attention':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
  
  // Get health status icon
  static IconData getHealthStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'excellent':
        return Icons.sentiment_very_satisfied;
      case 'good':
        return Icons.sentiment_satisfied;
      case 'fair':
        return Icons.sentiment_neutral;
      case 'needs attention':
        return Icons.sentiment_dissatisfied;
      default:
        return Icons.help_outline;
    }
  }
  
  // Calculate BMI
  static double calculateBMI(double weight, double height) {
    if (height <= 0) return 0;
    return weight / ((height / 100) * (height / 100));
  }
  
  // Get BMI category
  static String getBMICategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal';
    if (bmi < 30) return 'Overweight';
    return 'Obese';
  }
  
  // Get BMI color
  static Color getBMIColor(double bmi) {
    if (bmi < 18.5) return Colors.blue;
    if (bmi < 25) return Colors.green;
    if (bmi < 30) return Colors.orange;
    return Colors.red;
  }
  
  // Validate email format
  static bool isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }
  
  // Validate phone format
  static bool isValidPhone(String phone) {
    return RegExp(r'^\+?[1-9]\d{1,14}$').hasMatch(phone);
  }
  
  // Generate random ID
  static String generateId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }
  
  // Capitalize first letter
  static String capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1).toLowerCase();
  }
  
  // Get formatted doctor name (with Dr. prefix)
  static String getFormattedDoctorName(BuildContext context, String name) {
    if (name.toLowerCase().startsWith('dr. ') || name.startsWith('د. ')) {
      return name;
    }
    return 'Dr. $name';
  }

  // Truncate text
  static String truncateText(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength)}...';
  }
  
  // Get initials from name
  static String getInitials(String name) {
    final words = name.trim().split(' ');
    if (words.isEmpty) return '';
    if (words.length == 1) return words[0][0].toUpperCase();
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
  
  // Check if string is empty or null
  static bool isEmpty(String? text) {
    return text == null || text.trim().isEmpty;
  }
  
  // Safe parse int
  static int safeParseInt(String? text, {int defaultValue = 0}) {
    if (text == null || text.isEmpty) return defaultValue;
    return int.tryParse(text) ?? defaultValue;
  }
  
  // Safe parse double
  static double safeParseDouble(String? text, {double defaultValue = 0.0}) {
    if (text == null || text.isEmpty) return defaultValue;
    return double.tryParse(text) ?? defaultValue;
  }
  
  // Debounce function
  static void debounce(Duration delay, VoidCallback callback) {
    Future.delayed(delay, callback);
  }
  
  // Show snackbar
  static void showSnackBar(BuildContext context, String message, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
      ),
    );
  }
  
  // Show error snackbar
  static void showErrorSnackBar(BuildContext context, String message) {
    showSnackBar(context, message, color: Colors.red);
  }
  
  // Show success snackbar
  static void showSuccessSnackBar(BuildContext context, String message) {
    showSnackBar(context, message, color: Colors.green);
  }

  // Resolve Doctor Image URL
  static String resolveImageUrl(String url) {
    if (url.isEmpty) return '';
    final cleanUrl = url.trim();
    if (cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')) {
      return cleanUrl;
    }
    const baseDomain = 'https://el-mostawsaf-backend.vercel.app';
    if (cleanUrl.startsWith('/')) {
      return '$baseDomain$cleanUrl';
    }
    return '$baseDomain/$cleanUrl';
  }
}




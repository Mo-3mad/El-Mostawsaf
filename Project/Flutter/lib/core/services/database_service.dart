import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    String path = join(await getDatabasesPath(), 'ccep_health.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE health_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT,
            timestamp INTEGER NOT NULL,
            temperature REAL,
            steps INTEGER,
            heartRate INTEGER,
            hrv INTEGER,
            oxygenSaturation INTEGER,
            respRate INTEGER,
            sleepScore INTEGER,
            battery INTEGER,
            humidity INTEGER,
            status INTEGER
          )
        ''');
      },
    );
  }

  // Get current user ID - Mock implementation
  String? get currentUserId => 'default_user';

  // Health Records - SQLite implementation
  Future<void> saveHealthRecord(Map<String, dynamic> healthData) async {
    try {
      final db = await database;
      await db.insert(
        'health_records',
        {
          'userId': healthData['userId'] ?? currentUserId,
          'timestamp': healthData['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
          'temperature': healthData['temperature'],
          'steps': healthData['steps'],
          'heartRate': healthData['heartRate'],
          'hrv': healthData['hrv'],
          'oxygenSaturation': healthData['oxygenSaturation'],
          'respRate': healthData['respRate'],
          'sleepScore': healthData['sleepScore'],
          'battery': healthData['battery'],
          'humidity': healthData['humidity'],
          'status': healthData['status'],
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      debugPrint('[DB] Saved health record at ${DateTime.now()}');
    } catch (e) {
      debugPrint('[DB] Error saving health record: $e');
    }
  }

  // Clear all health records
  Future<void> clearHealthRecords() async {
    try {
      final db = await database;
      await db.delete('health_records');
      debugPrint('[DB] Cleared all health records');
    } catch (e) {
      debugPrint('[DB] Error clearing health records: $e');
    }
  }

  // Get health records - SQLite implementation
  Stream<List<Map<String, dynamic>>> getHealthRecords({
    DateTime? startDate,
    DateTime? endDate,
    int limit = 100,
  }) async* {
    final db = await database;
    String whereClause = '';
    List<dynamic> whereArgs = [];

    if (startDate != null && endDate != null) {
      whereClause = 'WHERE timestamp BETWEEN ? AND ?';
      whereArgs = [startDate.millisecondsSinceEpoch, endDate.millisecondsSinceEpoch];
    } else if (startDate != null) {
      whereClause = 'WHERE timestamp >= ?';
      whereArgs = [startDate.millisecondsSinceEpoch];
    } else if (endDate != null) {
      whereClause = 'WHERE timestamp <= ?';
      whereArgs = [endDate.millisecondsSinceEpoch];
    }

    final List<Map<String, dynamic>> maps = await db.query(
      'health_records',
      where: whereClause.isNotEmpty ? whereClause.replaceFirst('WHERE ', '') : null,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'timestamp DESC',
      limit: limit,
    );

    yield maps;
  }

  // Appointments - Mock implementation
  Future<void> bookAppointment(Map<String, dynamic> appointmentData) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }

  // Get user appointments - Mock implementation
  Stream<List<Map<String, dynamic>>> getUserAppointments() {
    return Stream.value([]);
  }

  // Get doctors - Mock implementation
  Stream<List<Map<String, dynamic>>> getDoctors({
    String? specialty,
    String? searchQuery,
  }) {
    return Stream.value([]);
  }

  // Get doctor by ID - Mock implementation
  Future<Map<String, dynamic>?> getDoctorById(String doctorId) async {
    return null;
  }

  // Chat messages - Mock implementation
  Future<void> saveChatMessage({
    required String message,
    required String sender,
    String? response,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  // Get chat messages - Mock implementation
  Stream<List<Map<String, dynamic>>> getChatMessages({int limit = 50}) {
    return Stream.value([]);
  }

  // Update user settings - Mock implementation
  Future<void> updateUserSettings(Map<String, dynamic> settings) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  // Get user settings - Mock implementation
  Future<Map<String, dynamic>?> getUserSettings() async {
    return null;
  }

  // Initialize sample data - Mock implementation
  Future<void> initializeSampleData() async {
    await Future.delayed(const Duration(milliseconds: 500));
  }
}

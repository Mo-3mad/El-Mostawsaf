import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../models/patient.dart';
import '../../models/vital_sign.dart';
import '../../models/medical_history.dart';

/// SQLite Database Helper for managing local patient data
/// ENCRYPTED with SQLCipher for HIPAA/GDPR compliance
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;
  static const _secureStorage = FlutterSecureStorage();
  static const _encryptionKeyKey = 'db_encryption_key';

  /// Override database instance for testing
  @visibleForTesting
  static void setTestDatabase(Database db) {
    _database = db;
  }

  /// Reset database instance for testing
  @visibleForTesting
  static void resetTestDatabase() {
    _database = null;
  }

  /// Get database instance
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initialize encrypted database
  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'el_mostawsaf.db');

    // Get or generate encryption key
    final encryptionKey = await _getOrCreateEncryptionKey();

    return await openDatabase(
      path,
      version: 11, // Updated to version 11
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: (db) async {
        // Ensure all tables exist in case any migration was missed or skipped
        await db.execute('''
          CREATE TABLE IF NOT EXISTS patients (
            uid TEXT PRIMARY KEY,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            phone TEXT,
            age INTEGER,
            gender TEXT,
            blood_type TEXT,
            last_login TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS vitals (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            patient_id TEXT NOT NULL,
            device_id TEXT NOT NULL,
            type TEXT NOT NULL,
            value REAL NOT NULL,
            secondary_value REAL,
            timestamp TEXT NOT NULL,
            quality REAL NOT NULL,
            is_synced INTEGER DEFAULT 0,
            last_updated TEXT DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (patient_id) REFERENCES patients (uid) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS medical_history (
            user_id TEXT PRIMARY KEY,
            chronic_diseases TEXT,
            allergies TEXT,
            current_medications TEXT,
            height REAL,
            weight REAL,
            blood_type TEXT,
            gender TEXT,
            occupation TEXT,
            marital_status TEXT,
            emergency_contact_name TEXT,
            emergency_contact_phone TEXT,
            emergency_contact_relation TEXT,
            insurance_provider TEXT,
            insurance_number TEXT,
            notes TEXT,
            created_at TEXT DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT DEFAULT CURRENT_TIMESTAMP
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS ai_reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL,
            report_text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            title TEXT,
            lab_values TEXT,
            risk_level TEXT,
            doctor_notes TEXT,
            backend_id INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS doctor_reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL,
            doctor_name TEXT,
            diagnosis TEXT,
            notes TEXT,
            backend_id INTEGER,
            created_at TEXT NOT NULL
          )
        ''');

        // Ensure all index constraints exist
        await db.execute('CREATE INDEX IF NOT EXISTS idx_patients_email ON patients(email)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_patients_full_name ON patients(full_name)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_vitals_patient_id ON vitals(patient_id)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_vitals_type ON vitals(type)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_vitals_timestamp ON vitals(timestamp)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_vitals_patient_type ON vitals(patient_id, type)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_vitals_synced ON vitals(is_synced)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_medical_history_user ON medical_history(user_id)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_ai_reports_user ON ai_reports(user_id)');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_doctor_reports_user ON doctor_reports(user_id)');
      },
      password: encryptionKey,
    );
  }

  /// Get existing encryption key or generate a new 256-bit key
  Future<String> _getOrCreateEncryptionKey() async {
    String? key = await _secureStorage.read(key: _encryptionKeyKey);

    if (key == null || key.isEmpty) {
      // Generate a cryptographically secure 256-bit key (32 bytes)
      final random = Random.secure();
      final randomBytes = List<int>.generate(32, (i) => random.nextInt(256));
      key = base64Encode(randomBytes);

      // Store securely
      await _secureStorage.write(key: _encryptionKeyKey, value: key);

      debugPrint('[DatabaseHelper] Generated new 256-bit encryption key');
    }

    return key;
  }

  /// Create tables when database is created
  @visibleForTesting
  Future<void> onCreateSchema(Database db, int version) =>
      _onCreate(db, version);

  Future<void> _onCreate(Database db, int version) async {
    // Create patients table
    await db.execute('''
      CREATE TABLE patients (
        uid TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        phone TEXT,
        age INTEGER,
        gender TEXT,
        blood_type TEXT,
        last_login TEXT
      )
    ''');

    // Create indexes for better performance
    await db.execute('CREATE INDEX idx_patients_email ON patients(email)');
    await db
        .execute('CREATE INDEX idx_patients_full_name ON patients(full_name)');

    // Create vitals table
    await _createVitalsTable(db);

    // Create medical_history table
    await _createMedicalHistoryTable(db);

    // Create report tables
    await _createAiReportsTable(db);
    await _createDoctorReportsTable(db);
  }

  /// Insert a new patient
  Future<int> insertPatient(PatientModel patient) async {
    final db = await database;
    return await db.insert(
      'patients',
      patient.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get patient by UID
  Future<PatientModel?> getPatientByUid(String uid) async {
    final db = await database;
    final maps = await db.query(
      'patients',
      where: 'uid = ?',
      whereArgs: [uid],
    );

    if (maps.isNotEmpty) {
      return PatientModel.fromMap(maps.first);
    }
    return null;
  }

  /// Get patient by email
  Future<PatientModel?> getPatientByEmail(String email) async {
    final db = await database;
    final maps = await db.query(
      'patients',
      where: 'email = ?',
      whereArgs: [email],
    );

    if (maps.isNotEmpty) {
      return PatientModel.fromMap(maps.first);
    }
    return null;
  }

  /// Get all patients
  Future<List<PatientModel>> getAllPatients() async {
    final db = await database;
    final maps = await db.query('patients');

    return List.generate(maps.length, (i) {
      return PatientModel.fromMap(maps[i]);
    });
  }

  /// Update patient
  Future<int> updatePatient(PatientModel patient) async {
    final db = await database;
    return await db.update(
      'patients',
      patient.toMap(),
      where: 'uid = ?',
      whereArgs: [patient.uid],
    );
  }

  /// Delete patient
  Future<int> deletePatient(String uid) async {
    final db = await database;
    return await db.delete(
      'patients',
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  /// Check if patient exists
  Future<bool> patientExists(String uid) async {
    final patient = await getPatientByUid(uid);
    return patient != null;
  }

  /// Close database
  Future<void> close() async {
    final db = await database;
    await db.close();
  }

  /// Clear all patients (for testing/debugging)
  Future<int> clearAllPatients() async {
    final db = await database;
    return await db.delete('patients');
  }

  /// Get patients count
  Future<int> getPatientsCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM patients');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Handle database upgrades
  @visibleForTesting
  Future<void> onUpgradeSchema(
          Database db, int oldVersion, int newVersion) =>
      _onUpgrade(db, oldVersion, newVersion);

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add vitals table in version 2
      await _createVitalsTable(db);
    }

    if (oldVersion < 3) {
      // Add last_login column in version 3
      await db.execute('ALTER TABLE patients ADD COLUMN last_login TEXT');
    }

    if (oldVersion < 4) {
      // Add medical_history table in version 4
      await _createMedicalHistoryTable(db);
    }

    if (oldVersion < 5) {
      // Add sync columns to vitals table in version 5
      await db
          .execute('ALTER TABLE vitals ADD COLUMN is_synced INTEGER DEFAULT 0');
      await db.execute(
          'ALTER TABLE vitals ADD COLUMN last_updated TEXT DEFAULT CURRENT_TIMESTAMP');

      // Create index for sync queries
      await db.execute('CREATE INDEX idx_vitals_synced ON vitals(is_synced)');

      debugPrint('[DatabaseHelper] Added sync columns to vitals table');
    }

    if (oldVersion < 6) {
      // Add ai_reports and doctor_reports tables in version 6
      await _createAiReportsTable(db);
      await _createDoctorReportsTable(db);
      debugPrint('[DatabaseHelper] Created ai_reports and doctor_reports tables in version 6');
    }

    if (oldVersion < 7) {
      // Add gender column to medical_history table in version 7
      try {
        await db.execute('ALTER TABLE medical_history ADD COLUMN gender TEXT');
        debugPrint('[DatabaseHelper] Added gender column to medical_history table in version 7');
      } catch (e) {
        debugPrint('[DatabaseHelper] Error altering medical_history: $e');
      }
    }

    if (oldVersion < 8) {
      // Add profile fields to medical_history table in version 8
      final newCols = [
        'occupation',
        'marital_status',
        'emergency_contact_name',
        'emergency_contact_phone',
        'emergency_contact_relation',
        'insurance_provider',
        'insurance_number',
        'notes'
      ];
      for (final col in newCols) {
        try {
          await db.execute('ALTER TABLE medical_history ADD COLUMN $col TEXT');
          debugPrint('[DatabaseHelper] Added $col column to medical_history table in version 8');
        } catch (e) {
          debugPrint('[DatabaseHelper] Error adding $col column to medical_history: $e');
        }
      }
    }

    if (oldVersion < 9) {
      try {
        await db.execute('ALTER TABLE ai_reports ADD COLUMN backend_id INTEGER');
        debugPrint('[DatabaseHelper] Added backend_id column to ai_reports table in version 9');
      } catch (e) {
        debugPrint('[DatabaseHelper] Error altering ai_reports: $e');
      }
    }

    if (oldVersion < 10) {
      try {
        await db.execute('ALTER TABLE doctor_reports ADD COLUMN backend_id INTEGER');
        debugPrint('[DatabaseHelper] Added backend_id column to doctor_reports table in version 10');
      } catch (e) {
        debugPrint('[DatabaseHelper] Error altering doctor_reports: $e');
      }
    }

    if (oldVersion < 11) {
      try {
        await db.execute('DROP TABLE IF EXISTS doctor_reports');
        await _createDoctorReportsTable(db);
        debugPrint('[DatabaseHelper] Recreated doctor_reports table in version 11 to ensure schema is perfect');
      } catch (e) {
        debugPrint('[DatabaseHelper] Error recreating doctor_reports: $e');
      }
    }
  }

  /// Create vitals table
  Future<void> _createVitalsTable(Database db) async {
    await db.execute('''
      CREATE TABLE vitals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id TEXT NOT NULL,
        device_id TEXT NOT NULL,
        type TEXT NOT NULL,
        value REAL NOT NULL,
        secondary_value REAL,
        timestamp TEXT NOT NULL,
        quality REAL NOT NULL,
        is_synced INTEGER DEFAULT 0,
        last_updated TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (patient_id) REFERENCES patients (uid) ON DELETE CASCADE
      )
    ''');

    // Create indexes for better performance
    await db
        .execute('CREATE INDEX idx_vitals_patient_id ON vitals(patient_id)');
    await db.execute('CREATE INDEX idx_vitals_type ON vitals(type)');
    await db.execute('CREATE INDEX idx_vitals_timestamp ON vitals(timestamp)');
    await db.execute(
        'CREATE INDEX idx_vitals_patient_type ON vitals(patient_id, type)');
    await db.execute('CREATE INDEX idx_vitals_synced ON vitals(is_synced)');
  }


  /// Insert a new vital sign reading
  Future<int> insertVitalSign(VitalSign vitalSign) async {
    final db = await database;
    return await db.insert(
      'vitals',
      vitalSign.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get vital sign history for a patient
  Future<List<VitalSign>> getVitalSignHistory(
    String patientId,
    String type, {
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await database;

    String whereClause = 'patient_id = ? AND type = ?';
    List<dynamic> whereArgs = [patientId, type];

    if (start != null) {
      whereClause += ' AND timestamp >= ?';
      whereArgs.add(start.toIso8601String());
    }

    if (end != null) {
      whereClause += ' AND timestamp <= ?';
      whereArgs.add(end.toIso8601String());
    }

    final maps = await db.query(
      'vitals',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'timestamp DESC',
    );

    return maps.map((map) => VitalSign.fromMap(map)).toList();
  }

  /// Get the latest vital sign reading for a patient and type
  Future<VitalSign?> getLatestVitalSign(String patientId, String type) async {
    final db = await database;
    final maps = await db.query(
      'vitals',
      where: 'patient_id = ? AND type = ?',
      whereArgs: [patientId, type],
      orderBy: 'timestamp DESC',
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return VitalSign.fromMap(maps.first);
    }
    return null;
  }

  /// Get all vital signs for a patient
  Future<List<VitalSign>> getAllVitalSignsForPatient(String patientId) async {
    final db = await database;
    final maps = await db.query(
      'vitals',
      where: 'patient_id = ?',
      whereArgs: [patientId],
      orderBy: 'timestamp DESC',
    );

    return maps.map((map) => VitalSign.fromMap(map)).toList();
  }

  /// Delete vital signs by patient ID
  Future<int> deleteVitalSignsByPatient(String patientId) async {
    final db = await database;
    return await db.delete(
      'vitals',
      where: 'patient_id = ?',
      whereArgs: [patientId],
    );
  }


  /// Update last login timestamp for a patient
  Future<void> updateLastLogin(String uid) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'patients',
      {'last_login': now},
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  /// Clear local session data without dropping tables
  Future<void> clearLocalSession() async {
    final db = await database;
    // Clear all patient data but keep table structure
    await db.delete('patients');
    // Optionally clear vitals as well for complete session cleanup
    await db.delete('vitals');
  }

  // ==================== Medical History Methods ====================

  /// Create medical history table
  Future<void> _createMedicalHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medical_history (
        user_id TEXT PRIMARY KEY,
        chronic_diseases TEXT,
        allergies TEXT,
        current_medications TEXT,
        height REAL,
        weight REAL,
        blood_type TEXT,
        gender TEXT,
        occupation TEXT,
        marital_status TEXT,
        emergency_contact_name TEXT,
        emergency_contact_phone TEXT,
        emergency_contact_relation TEXT,
        insurance_provider TEXT,
        insurance_number TEXT,
        notes TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_medical_history_user ON medical_history(user_id)');
  }

  /// Insert or update medical history
  Future<int> insertMedicalHistory(MedicalHistory history) async {
    final db = await database;
    return await db.insert(
      'medical_history',
      history.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get medical history by user ID
  Future<MedicalHistory?> getMedicalHistory(String userId) async {
    final db = await database;
    final maps = await db.query(
      'medical_history',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    if (maps.isNotEmpty) {
      return MedicalHistory.fromMap(maps.first);
    }
    return null;
  }

  /// Delete medical history
  Future<int> deleteMedicalHistory(String userId) async {
    final db = await database;
    return await db.delete(
      'medical_history',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  // ==================== Sync Methods ====================


  // ==================== Report Tables Creation ====================

  Future<void> _createAiReportsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        report_text TEXT NOT NULL,
        created_at TEXT NOT NULL,
        title TEXT,
        lab_values TEXT,
        risk_level TEXT,
        doctor_notes TEXT,
        backend_id INTEGER
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ai_reports_user ON ai_reports(user_id)');
  }

  Future<void> _createDoctorReportsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS doctor_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        doctor_name TEXT,
        diagnosis TEXT,
        notes TEXT,
        backend_id INTEGER,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_doctor_reports_user ON doctor_reports(user_id)');
  }

  // ==================== AI Reports CRUD ====================

  Future<int> insertAiReport(Map<String, dynamic> report) async {
    final db = await database;
    return await db.insert(
      'ai_reports',
      report,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getAiReports(String userId) async {
    final db = await database;
    return await db.query(
      'ai_reports',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> deleteAiReport(int id) async {
    final db = await database;
    return await db.delete(
      'ai_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== Doctor Reports CRUD ====================

  Future<int> insertDoctorReport(Map<String, dynamic> report) async {
    final db = await database;
    return await db.insert(
      'doctor_reports',
      report,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> deleteAllDoctorReports(String userId) async {
    final db = await database;
    return await db.delete(
      'doctor_reports',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<List<Map<String, dynamic>>> getDoctorReports(String userId) async {
    final db = await database;
    final result = await db.query(
      'doctor_reports',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    // Sqflite returns an unmodifiable list. Convert to modifiable list to prevent UI crashes.
    return List<Map<String, dynamic>>.from(result);
  }
}

# El-Mostawsaf (المستوصف) - The Intelligent AI-EHR Ecosystem

[![Flutter](https://img.shields.io/badge/Flutter-3.16+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?logo=dart)](https://dart.dev)
[![License](https://img.shields.io/badge/License-Proprietary-red)](#)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web-blue)](#)

A production-grade, enterprise-level telemedicine and health monitoring application built entirely with Flutter. El-Mostawsaf integrates real-time BLE vital sign monitoring, AI-powered contextual alerts, offline-first architecture, and explainable AI (XAI) to deliver a comprehensive medical ecosystem compliant with GDPR and HIPAA standards.

---

## 📋 Table of Contents

- [Core Architecture](#-core-architecture)
- [Key Features](#-key-features)
- [Security & Compliance](#-security--compliance)
- [Tech Stack](#-tech-stack)
- [Getting Started](#-getting-started)
- [Build Instructions](#-build-instructions)
- [Data Flow Diagram](#-data-flow-diagram)
- [Project Structure](#-project-structure)
- [Environment Configuration](#-environment-configuration)
- [Contributing](#-contributing)
- [License](#-license)

---

## 🏗 Core Architecture

El-Mostawsaf follows **Clean Architecture** principles with strict separation of concerns:

### Layered Architecture

```
┌─────────────────────────────────────────┐
│         Presentation Layer (UI)         │
│  Views / Widgets / Providers / Routes   │
└─────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────┐
│          Domain Layer (Business)        │
│   Models / Use Cases / Repositories     │
└─────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────┐
│           Data Layer (Infrastructure)   │
│  Services / API / Database / BLE        │
└─────────────────────────────────────────┘
```

### Enterprise Network Layer

The app implements a robust **Dio-based network layer** with a comprehensive interceptor stack:

1. **LoggingInterceptor** - Clean, formatted debug logging (debug mode only)
2. **SecurityHeadersInterceptor** - Injects security headers (X-Frame-Options, HSTS, XSS-Protection)
3. **AuthInterceptor** - Automatic Bearer token injection from FlutterSecureStorage
4. **RefreshInterceptor** - Seamless 401 handling with automatic token refresh and request retry

### Offline-First Architecture

- **Single Source of Truth (SSOT)**: Local encrypted SQLite database (SQLCipher)
- **Best-Effort Sync**: Automatic background synchronization when connectivity is restored
- **Repository Pattern**: Decouples UI from data source with `MedicalRepository`
- **Sync Manager**: Monitors connectivity via `connectivity_plus` and triggers sync operations

---

## ✨ Key Features

### 🔬 Real-Time BLE Health Monitoring
- Continuous vital sign monitoring via Bluetooth Low Energy devices
- Supports: Heart Rate, SpO2, Blood Pressure, Temperature
- Real-time data aggregation and buffering (100-reading capacity)
- 30-second AI analysis intervals to prevent API spam

### 🤖 AI-Powered Contextual Alerts
- Intelligent anomaly detection based on patient medical history
- Contextual alerts considering chronic conditions and medications
- Automatic local notifications with severity levels (Normal/Warning/Emergency)
- 15-minute alert cooldown to prevent notification fatigue

### 📴 Offline-First SSOT (Single Source of Truth)
- Full app functionality without internet connectivity
- Encrypted local database (SQLCipher AES-256)
- Automatic background sync when network becomes available
- Batch processing (50 records per sync operation)

### 🔍 Explainable AI (XAI) Transparency
- AI reasoning displayed for every diagnostic recommendation
- Interactive "How did you reach this conclusion?" chip in chat
- Professional bottom sheet with detailed medical explanations
- Builds trust between patients/doctors and AI system

### 📄 Arabic PDF EHR Export
- Professional medical report generation with full RTL support
- Cairo font for optimal Arabic text rendering
- Includes: Patient info, vitals table, medical history, AI summary
- Direct share via WhatsApp, Email, or cloud storage
- Medical disclaimer and page numbering

### 🎨 Accessibility-First Design
- High-contrast themes (WCAG AAA compliant)
- 48x48 minimum touch targets (Apple/Google standards)
- Adaptive text scaling (capped at 1.5x to prevent overflow)
- VoiceOver/TalkBack support with semantic labels
- Cairo font family for Arabic legibility

### 🌐 Multi-Microservice Architecture
- Separate base URLs for Auth and Medical services
- Environment-configured endpoints via `.env`
- Factory pattern for mock/real backend switching
- Ready for backend scaling with FastAPI + RabbitMQ

---

## 🔒 Security & Compliance

### GDPR/HIPAA Compliance

#### Pseudonymization (Not Pure Anonymization)
- System identifiers (`patient_id`, `device_id`, `uuid`) are **preserved** for AI historical tracking
- Real-world PII (`patient_name`, `phone`, `email`, `national_id`) is **masked** with `[REDACTED_PII]`
- Enables longitudinal AI analysis without exposing patient identity

```dart
// Before sanitization
{
  'patient_id': 'patient_123',      // ← PRESERVED (system ID)
  'patient_name': 'أحمد محمد',       // ← MASKED
  'heart_rate': 72,                  // ← KEPT (medical data)
}

// After DataSanitizer.maskPatientPII()
{
  'patient_id': 'patient_123',
  'patient_name': '[REDACTED_PII]',
  'heart_rate': 72,
}
```

#### Secure Storage
- **Authentication tokens**: FlutterSecureStorage (platform keychain/keystore)
- **Database encryption**: SQLCipher AES-256 with cryptographically secure key
- **Key generation**: `Random.secure()` 256-bit key on first launch

#### Network Security
- **Security Headers**: X-Frame-Options, HSTS, X-XSS-Protection, Cache-Control
- **Token refresh**: Automatic 401 handling without user interruption
- **Certificate pinning**: Ready for production implementation

---

## 🛠 Tech Stack

### Frontend (Flutter)
- **State Management**: Provider + BLoC
- **Networking**: Dio with custom interceptors
- **Local Database**: SQLCipher (encrypted SQLite)
- **Bluetooth**: flutter_blue_plus
- **Notifications**: flutter_local_notifications
- **PDF Generation**: pdf + printing + share_plus
- **Localization**: flutter_localizations (Arabic/English)
- **Charts**: fl_chart for data visualization

### Backend (Microservices)
- **API Gateway**: FastAPI (Python)
- **Message Queue**: RabbitMQ (health_data_queue)
- **AI Worker**: Async consumer with medical analysis
- **Database**: MongoDB (via motor driver)

### DevOps & Tools
- **Environment**: flutter_dotenv
- **Secure Storage**: flutter_secure_storage
- **Code Quality**: flutter_lints
- **Obfuscation**: --obfuscate flag for production builds

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK 3.0+ ([Install Guide](https://docs.flutter.dev/get-started/install))
- Dart SDK 3.0+
- Android Studio / VS Code
- Java JDK 17+
- Git

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/your-org/el-mostawsaf.git
   cd el-mostawsaf
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure environment**
   ```bash
   cp .env.example .env
   # Edit .env with your configuration
   ```

4. **Set up Firebase**
   ```bash
   flutterfire configure
   # Follow the prompts to link your Firebase project
   ```

5. **Generate launcher icons and splash screen**
   ```bash
   dart run flutter_launcher_icons
   dart run flutter_native_splash:create
   ```

6. **Run the app**
   ```bash
   flutter run
   ```

---

## 📦 Build Instructions

### Development Build
```bash
flutter run --debug
```

### Release Build (Android APK)
```bash
flutter build apk --release
```

### Release Build (Android App Bundle)
```bash
flutter build appbundle --release
```

### Production Build with Obfuscation ⚡

**Pro-Tip**: Always use obfuscation for production to protect sensitive code:

```bash
flutter build apk --obfuscate --split-debug-info=/el-mostawsaf/debug-info
```

This command:
- ✅ Obfuscates Dart code (prevents reverse engineering)
- ✅ Generates symbol files for stack trace decoding
- ✅ Reduces APK size
- ✅ Protects intellectual property

**To deobfuscate crash reports:**
```bash
symbolize --debug-info=/el-mostawsaf/debug-info --input=stack_trace.txt
```

### iOS Build
```bash
flutter build ios --release
# Then open Xcode to archive and submit to App Store
```

---

## 📊 Data Flow Diagram

```mermaid
graph TB
    A[BLE Medical Device] -->|Bluetooth Stream| B[Flutter App]
    B -->|Buffer 30s| C[Health Monitor Service]
    C -->|Aggregate Vitals| D[AI Analysis]
    D -->|AI Response| E{Status?}
    E -->|Normal| F[Log Results]
    E -->|Warning/Emergency| G[Contextual Alert Engine]
    G -->|Check Medical History| H[Enhance with Context]
    H -->|Trigger| I[Local Notification]
    C -->|30-min Batch| J[Medical Repository]
    J -->|Save Local DB| K[(SQLCipher Encrypted)]
    J -->|Sync Online| L[RabbitMQ Queue]
    L -->|Async Consumer| M[FastAPI Backend]
    M -->|AI Processing| N[ MongoDB]
    N -->|Results| O[Doctor Dashboard]
    
    style A fill:#e1f5ff
    style B fill:#fff3e0
    style C fill:#f3e5f5
    style D fill:#e8f5e9
    style G fill:#ffebee
    style I fill:#ff5252,color:#fff
    style K fill:#e0e0e0
    style L fill:#fff9c4
    style M fill:#e1f5ff
    style N fill:#f5f5f5
```

---

## 📁 Project Structure

```
lib/
├── core/
│   ├── alerts/              # Contextual alert engine
│   │   └── alert_engine.dart
│   ├── models/              # Core data models
│   │   ├── health_alert.dart
│   │   └── chat_message.dart
│   ├── network/             # Enterprise network layer
│   │   ├── api_client.dart
│   │   ├── exceptions.dart
│   │   └── interceptors/
│   ├── repositories/        # Data repositories
│   │   └── medical_repository.dart
│   ├── security/            # Privacy & encryption
│   │   └── data_sanitizer.dart
│   ├── services/            # Business logic services
│   │   ├── api_service.dart
│   │   ├── database_helper.dart
│   │   ├── health_monitor_service.dart
│   │   ├── notification_service.dart
│   │   └── pdf_report_service.dart
│   ├── sync/                # Offline sync manager
│   │   └── sync_manager.dart
│   ├── theme/               # App theming
│   │   └── app_theme.dart
│   └── utils/               # Utilities
│       └── app_navigator.dart
├── models/                  # Data models
├── providers/               # State management (Provider)
├── views/                   # UI screens
├── widgets/                 # Reusable components
├── l10n/                    # Localization (AR/EN)
└── main.dart                # App entry point

backend/
└── data-processing-microservice/
    ├── main.py              # FastAPI application
    ├── worker.py            # RabbitMQ consumer
    ├── services/
    │   └── queue_manager.py # RabbitMQ publisher
    └── requirements.txt     # Python dependencies
```

---

## ⚙️ Environment Configuration

Create a `.env` file in the project root:

```env
# API Base URLs
AUTH_BASE_URL=https://api.elmostawsaf.com/auth
MEDICAL_BASE_URL=https://api.elmostawsaf.com/medical
API_BASE_URL=https://api.elmostawsaf.com/api

# Backend Configuration
USE_MOCK_BACKEND=false

# Firebase (auto-generated by flutterfire configure)
# FIREBASE_API_KEY=...
```

---

## 🧪 Testing

### Run Unit Tests
```bash
flutter test
```

### Run with Coverage
```bash
flutter test --coverage
```

### Analyze Code
```bash
flutter analyze
```

---

## 📱 Supported Platforms

- ✅ **Android** (API 21+, SDK 33+)
- ✅ **iOS** (iOS 12.0+)
- ✅ **Web** (Chrome, Firefox, Safari, Edge)
- ⚠️ **Windows** (Partial support)
- ⚠️ **macOS** (Partial support)

---

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Code Standards
- Follow [Effective Dart](https://dart.dev/guides/language/effective-dart) guidelines
- Use `flutter analyze` before committing
- Write tests for new features
- Document public APIs

---

## 📄 License

This project is proprietary and confidential. All rights reserved.

**Unauthorized copying, distribution, or modification is strictly prohibited.**

---

## 👥 Team

Built with ❤️ by the El-Mostawsaf Engineering Team

---

## 📞 Support

For technical support or inquiries:
- 📧 Email: support@elmostawsaf.com
- 🌐 Website: https://elmostawsaf.com
- 📱 App Version: 1.0.0

---

<div align="center">

**El-Mostawsaf** - *Intelligent Healthcare, Powered by AI*

[⬆ Back to Top](#el-mostawsaf-المستوصف---the-intelligent-ai-ehr-ecosystem)

</div>

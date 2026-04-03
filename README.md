# 🪖 Smart Helmet — Flutter + Firebase + ESP32

A complete IoT-based accident detection and emergency alert system.  
The **ESP32** detects crashes using the MPU6050 accelerometer and pushes data to  
**Firebase Realtime Database**. The **Flutter app** monitors in real time and dispatches  
GPS-tagged emergency SMS alerts when a crash is detected.

---

## 📁 Project Structure

```
smart_helmet_app/
├── lib/
│   ├── main.dart                       # App entry point
│   ├── firebase_options.dart           # ⚠️ Replace with your own
│   ├── theme/
│   │   └── app_theme.dart              # Design system (colors, gradients, shadows)
│   ├── models/
│   │   ├── helmet_data.dart            # Firebase data model + SystemState enum
│   │   └── emergency_contact.dart      # Contact model
│   ├── services/
│   │   ├── firebase_service.dart       # Realtime DB stream & writes
│   │   ├── location_service.dart       # Geolocator wrapper
│   │   ├── emergency_service.dart      # SMS dispatch + call launcher
│   │   ├── contacts_service.dart       # SharedPreferences contact storage
│   │   └── notification_service.dart  # Local push notifications
│   ├── screens/
│   │   ├── splash_screen.dart          # Animated boot screen
│   │   ├── dashboard_screen.dart       # Main real-time monitoring view
│   │   ├── crash_alert_screen.dart     # Full-screen red crash alert
│   │   ├── emergency_contacts_screen.dart
│   │   └── settings_screen.dart
│   └── widgets/
│       ├── sensor_card.dart            # ax / ay / az display cards
│       ├── status_indicator.dart       # Pulsing status dots
│       └── acceleration_chart.dart     # fl_chart line chart
├── android/                            # Android native project
│   ├── app/
│   │   ├── build.gradle
│   │   └── src/main/
│   │       ├── AndroidManifest.xml
│   │       └── kotlin/.../MainActivity.kt
│   ├── build.gradle
│   └── settings.gradle
├── esp32_firmware/
│   └── smart_helmet_firmware.ino       # ESP32 Arduino sketch
└── pubspec.yaml
```

---

## 🚀 Setup Instructions

### Step 1 — Firebase Project

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Create a new project (e.g., `smart-helmet`)
3. Enable **Realtime Database** (Start in test mode)
4. Set database rules:

```json
{
  "rules": {
    "smart_helmet": {
      ".read": true,
      ".write": true
    }
  }
}
```

5. Register an **Android app** with package name: `com.example.smart_helmet_app`
6. Download `google-services.json` → place it at:
   ```
   android/app/google-services.json
   ```

### Step 2 — Flutter Firebase Options

Install the FlutterFire CLI and configure:

```bash
dart pub global activate flutterfire_cli
cd smart_helmet_app
flutterfire configure --project=YOUR_PROJECT_ID
```

This auto-generates `lib/firebase_options.dart` with your real credentials.  
**Replace the placeholder file already in the project.**

### Step 3 — Install Flutter Dependencies

```bash
flutter pub get
```

### Step 4 — Android Permissions

The `AndroidManifest.xml` already includes:
- `INTERNET` — Firebase connection
- `ACCESS_FINE_LOCATION` — GPS for crash location
- `SEND_SMS` — Emergency alerts
- `CALL_PHONE` — Direct calling
- `POST_NOTIFICATIONS` — Push alerts (Android 13+)
- `USE_FULL_SCREEN_INTENT` — Crash alert fullscreen

### Step 5 — Run on Android Device

```bash
flutter run --release
```
Or open in **Android Studio** → Run ▶

---

## 🔌 ESP32 Firmware Setup

### Hardware Connections

| Component     | ESP32 Pin |
|---------------|-----------|
| MPU6050 SDA   | GPIO 21   |
| MPU6050 SCL   | GPIO 22   |
| MPU6050 VCC   | 3.3V      |
| MPU6050 GND   | GND       |
| IR Sensor OUT | GPIO 34   |
| Buzzer +      | GPIO 25   |
| LED Green     | GPIO 26   |
| LED Red       | GPIO 27   |
| Push Button   | GPIO 32   |

### Arduino Library Dependencies

Install via Arduino Library Manager:
- `Firebase_ESP_Client` by Mobizt (v4.x)
- `MPU6050_light` by rfetick
- `ArduinoJson` by bblanchon

### Configure Firmware

Edit `esp32_firmware/smart_helmet_firmware.ino`:

```cpp
#define WIFI_SSID        "YOUR_WIFI_NAME"
#define WIFI_PASSWORD    "YOUR_WIFI_PASSWORD"
#define FIREBASE_HOST    "https://YOUR_PROJECT_ID-default-rtdb.firebaseio.com/"
#define FIREBASE_API_KEY "YOUR_WEB_API_KEY"
#define USER_EMAIL       "esp32@smarthelmet.com"
#define USER_PASSWORD    "your_password"
```

Create a Firebase user for the ESP32:
- Firebase Console → Authentication → Add User
- Use the same email/password configured above

### Upload Firmware

1. Open `smart_helmet_firmware.ino` in Arduino IDE
2. Select **Board**: ESP32 Dev Module
3. Select correct COM port
4. Upload ▶

---

## 📡 Firebase Realtime Database Schema

```
smart_helmet/
└── data/
    ├── ax              : -19.6 → 19.6   (float, m/s²)
    ├── ay              : -19.6 → 19.6   (float, m/s²)
    ├── az              : -19.6 → 19.6   (float, m/s²)
    ├── impact_force    : 0.0 → 40.0     (float, G)
    ├── helmet_worn     : true / false   (bool)
    ├── system_state    : "monitoring" | "impact_detected" | "crash_confirmed"
    ├── crash_detected  : true / false   (bool → triggers app alert)
    ├── esp32_online    : true / false   (bool → connection status)
    └── last_updated    : 1711234567890  (int, Unix ms)
```

**The Flutter app streams `/smart_helmet/data` in real time.**  
When `crash_detected` flips to `true`, the crash alert screen launches instantly.

---

## 📱 App Features

| Feature | Description |
|---------|-------------|
| 🔴 Real-time Dashboard | ax, ay, az, impact force, system state |
| 🛡️ Helmet Status | IR sensor → worn / not worn |
| 📡 ESP32 Status | Online / offline indicator |
| 🚨 Crash Alert Screen | Full-screen red UI with 30s countdown |
| 📍 GPS Location | Geolocator fetches live phone GPS on crash |
| 📱 SMS Alert | Sends location + Google Maps link to all contacts |
| 📞 Emergency Call | One-tap call to contacts or 112 |
| ✋ Cancel Alert | User can cancel within countdown window |
| 📊 Acceleration Chart | Live fl_chart line graph (40-point history) |
| 👥 Contact Management | Add/edit/delete emergency contacts |
| ⚙️ Settings | Permissions, countdown duration, notifications |
| 🧪 Test Mode | Simulate crash alert without real event |

---

## 🔧 Crash Detection Algorithm (ESP32)

```
G-force reading per loop:
  gMag = √(ax² + ay² + az²) / 9.81

State Machine:
  MONITORING      → if gMag ≥ 2.5G AND helmet worn  → IMPACT_DETECTED
  IMPACT_DETECTED → if gMag < 2.5G                  → MONITORING (false alarm)
  IMPACT_DETECTED → if persists ≥ 2000ms             → CRASH_CONFIRMED
  CRASH_CONFIRMED → Firebase crash_detected = true   → App alert fires
  CRASH_CONFIRMED → button press                      → reset to MONITORING
```

---

## 🏗️ Architecture

```
ESP32 Hardware
    │  (MPU6050, IR, Buzzer, LEDs)
    │  WiFi + Firebase SDK
    ▼
Firebase Realtime Database
    │  (smart_helmet/data node)
    │  StreamBuilder / onValue
    ▼
Flutter App (Android)
    ├─ FirebaseService     → real-time data stream
    ├─ DashboardScreen     → display sensor readings
    ├─ CrashAlertScreen   → red alert UI + countdown
    ├─ LocationService     → Geolocator GPS
    ├─ EmergencyService    → SMS + call dispatch
    └─ ContactsService     → SharedPreferences storage
```

---

## 📦 Flutter Dependencies

| Package | Purpose |
|---------|---------|
| `firebase_core` | Firebase initialization |
| `firebase_database` | Realtime Database stream |
| `geolocator` | Phone GPS location |
| `permission_handler` | Runtime permissions |
| `url_launcher` | SMS / phone call intents |
| `shared_preferences` | Local contact storage |
| `google_fonts` | Space Grotesk typography |
| `fl_chart` | Acceleration line chart |
| `flutter_local_notifications` | Local push notifications |
| `intl` | Date/time formatting |

---

## 🔮 Future Enhancements

- Firebase Cloud Messaging (FCM) for background push notifications
- Firebase Authentication for multi-user support  
- Crash history log with timeline view
- Helmet battery level monitoring (voltage divider)
- Speed tracking via phone GPS during ride
- Geofencing and route recording
- Wear detection via capacitive touch sensor
- BLE connection as backup to WiFi

---

## 📄 License

MIT License — Free to use and modify for personal and educational projects.

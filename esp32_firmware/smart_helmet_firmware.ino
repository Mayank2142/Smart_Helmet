// /*
//  * ============================================================
//  *  Smart Helmet ESP32 Firmware
//  *  Hardware: ESP32 + MPU6050 + IR Sensor + Buzzer + LED
//  *  Firebase Realtime Database Integration
//  *
//  *  Required Arduino Libraries:
//  *    - Firebase_ESP_Client (by Mobizt) v4.x
//  *    - MPU6050_light (by rfetick)
//  *    - ArduinoJson
//  *    - WiFi (built-in)
//  *
//  *  Firebase Database Structure:
//  *  smart_helmet/
//  *    data/
//  *      ax               : float   (accelerometer X, m/s²)
//  *      ay               : float   (accelerometer Y, m/s²)
//  *      az               : float   (accelerometer Z, m/s²)
//  *      impact_force     : float   (computed G-force magnitude)
//  *      helmet_worn      : bool    (IR sensor → true if helmet on head)
//  *      system_state     : string  ("monitoring" | "impact_detected" | "crash_confirmed")
//  *      crash_detected   : bool    (true triggers app crash alert)
//  *      esp32_online     : bool    (true while ESP32 alive)
//  *      last_updated     : int     (Unix timestamp ms)
//  *
//  * ============================================================
//  */

// #include <WiFi.h>
// #include <Firebase_ESP_Client.h>
// #include <addons/TokenHelper.h>
// #include <addons/RTDBHelper.h>
// #include <Wire.h>
// #include <MPU6050_light.h>

// // ── WiFi Credentials ──────────────────────────────────────────────────────────
// #define WIFI_SSID        "YOUR_WIFI_SSID"
// #define WIFI_PASSWORD    "YOUR_WIFI_PASSWORD"

// // ── Firebase Configuration ────────────────────────────────────────────────────
// #define FIREBASE_HOST    "https://YOUR_PROJECT_ID-default-rtdb.firebaseio.com/"
// #define FIREBASE_API_KEY "YOUR_FIREBASE_API_KEY"
// // For anonymous auth or email/password auth:
// #define USER_EMAIL       "esp32@smarthelmet.com"
// #define USER_PASSWORD    "your_firebase_password"

// // ── Pin Definitions ───────────────────────────────────────────────────────────
// #define IR_SENSOR_PIN    34   // IR sensor (helmet worn detection)
// #define BUZZER_PIN       25   // Active buzzer
// #define LED_GREEN_PIN    26   // Status LED (monitoring)
// #define LED_RED_PIN      27   // Alert LED (crash)
// #define BUTTON_PIN       32   // Manual reset / cancel button

// // ── Crash Detection Thresholds ────────────────────────────────────────────────
// #define IMPACT_THRESHOLD_G   2.5   // G-force to trigger impact detection
// #define CRASH_CONFIRM_MS    2000   // ms impact must persist for crash confirmation
// #define MAX_IMPACT_G        40.0   // Clamp for display

// // ── Firebase Objects ──────────────────────────────────────────────────────────
// FirebaseData   fbdo;
// FirebaseAuth   auth;
// FirebaseConfig config;

// // ── MPU6050 ───────────────────────────────────────────────────────────────────
// MPU6050 mpu(Wire);

// // ── State Machine ─────────────────────────────────────────────────────────────
// enum SystemState {
//   MONITORING,
//   IMPACT_DETECTED,
//   CRASH_CONFIRMED
// };

// SystemState currentState  = MONITORING;
// bool        crashDetected = false;
// bool        helmetWorn    = false;

// unsigned long impactStartMs  = 0;
// unsigned long lastUploadMs   = 0;
// unsigned long lastHeartbeatMs = 0;

// const unsigned long UPLOAD_INTERVAL_MS     = 300;   // 300ms = ~3 Hz sensor updates
// const unsigned long HEARTBEAT_INTERVAL_MS  = 5000;  // 5s ESP32 alive ping

// // ── Spike Detection Buffers ────────────────────────────────────────────────────
// #define SPIKE_WINDOW  5
// float   gHistory[SPIKE_WINDOW] = {0};
// uint8_t gIndex = 0;

// // ── Setup ─────────────────────────────────────────────────────────────────────
// void setup() {
//   Serial.begin(115200);
//   Serial.println("[SmartHelmet] Booting...");

//   // Pin modes
//   pinMode(IR_SENSOR_PIN,   INPUT);
//   pinMode(BUZZER_PIN,      OUTPUT);
//   pinMode(LED_GREEN_PIN,   OUTPUT);
//   pinMode(LED_RED_PIN,     OUTPUT);
//   pinMode(BUTTON_PIN,      INPUT_PULLUP);

//   digitalWrite(LED_GREEN_PIN, LOW);
//   digitalWrite(LED_RED_PIN,   LOW);
//   noTone(BUZZER_PIN);

//   // I2C + MPU6050
//   Wire.begin(21, 22);  // SDA=21, SCL=22 (default ESP32 I2C pins)
//   byte mpuStatus = mpu.begin();
//   if (mpuStatus != 0) {
//     Serial.printf("[MPU6050] Init failed, status=%d\n", mpuStatus);
//   } else {
//     Serial.println("[MPU6050] Initialised OK");
//     mpu.calcOffsets(true, true);  // Calibrate (keep ESP32 flat for 3s)
//   }

//   // WiFi
//   connectWiFi();

//   // Firebase
//   config.host      = FIREBASE_HOST;
//   config.api_key   = FIREBASE_API_KEY;
//   auth.user.email  = USER_EMAIL;
//   auth.user.password = USER_PASSWORD;
//   config.token_status_callback = tokenStatusCallback;
//   Firebase.begin(&config, &auth);
//   Firebase.reconnectWiFi(true);
//   fbdo.setBSSLBufferSize(4096, 1024);

//   Serial.println("[Firebase] Connected");

//   // Mark ESP32 online
//   Firebase.RTDB.setBool(&fbdo, "/smart_helmet/data/esp32_online", true);
//   Firebase.RTDB.setString(&fbdo, "/smart_helmet/data/system_state", "monitoring");
//   Firebase.RTDB.setBool(&fbdo, "/smart_helmet/data/crash_detected", false);

//   // Green LED = ready
//   digitalWrite(LED_GREEN_PIN, HIGH);
//   Serial.println("[SmartHelmet] Ready!");
// }

// // ── Main Loop ─────────────────────────────────────────────────────────────────
// void loop() {
//   unsigned long now = millis();

//   // Update MPU6050
//   mpu.update();

//   // Read raw acceleration (m/s²)
//   float ax = mpu.getAccX();
//   float ay = mpu.getAccY();
//   float az = mpu.getAccZ();

//   // Compute G-force magnitude
//   float gMag = sqrt(ax * ax + ay * ay + az * az) / 9.81;

//   // Push to spike history
//   gHistory[gIndex % SPIKE_WINDOW] = gMag;
//   gIndex++;

//   // Read IR sensor (LOW = helmet on head, adjust per hardware)
//   helmetWorn = (digitalRead(IR_SENSOR_PIN) == LOW);

//   // ── State machine ────────────────────────────────────────────────────────
//   switch (currentState) {
//     case MONITORING:
//       if (helmetWorn && gMag >= IMPACT_THRESHOLD_G) {
//         currentState = IMPACT_DETECTED;
//         impactStartMs = now;
//         Serial.printf("[IMPACT] G=%.2f — starting confirmation timer\n", gMag);
//       }
//       break;

//     case IMPACT_DETECTED:
//       if (gMag < IMPACT_THRESHOLD_G) {
//         // Spike resolved without confirmation
//         currentState = MONITORING;
//         Serial.println("[IMPACT] Resolved — not a crash");
//       } else if ((now - impactStartMs) >= CRASH_CONFIRM_MS) {
//         // Crash confirmed
//         currentState  = CRASH_CONFIRMED;
//         crashDetected = true;
//         Serial.println("[CRASH] CONFIRMED");
//         activateCrashAlerts();
//       }
//       break;

//     case CRASH_CONFIRMED:
//       // Poll for manual cancel (button press or app acknowledgement)
//       if (digitalRead(BUTTON_PIN) == LOW) {
//         resetCrashState();
//       }
//       break;
//   }

//   // ── Impact force for display ─────────────────────────────────────────────
//   float impactForce = constrain(gMag, 0, MAX_IMPACT_G);

//   // ── Upload sensor data at interval ───────────────────────────────────────
//   if (now - lastUploadMs >= UPLOAD_INTERVAL_MS) {
//     lastUploadMs = now;
//     uploadSensorData(ax, ay, az, impactForce);
//   }

//   // ── Heartbeat ─────────────────────────────────────────────────────────────
//   if (now - lastHeartbeatMs >= HEARTBEAT_INTERVAL_MS) {
//     lastHeartbeatMs = now;
//     Firebase.RTDB.setBool(&fbdo, "/smart_helmet/data/esp32_online", true);
//   }

//   // ── Status LEDs ───────────────────────────────────────────────────────────
//   updateStatusLEDs();

//   delay(10);
// }

// // ── Upload all sensor data to Firebase ───────────────────────────────────────
// void uploadSensorData(float ax, float ay, float az, float impactForce) {
//   if (!Firebase.ready()) return;

//   FirebaseJson json;
//   json.set("ax",             ax);
//   json.set("ay",             ay);
//   json.set("az",             az);
//   json.set("impact_force",   impactForce);
//   json.set("helmet_worn",    helmetWorn);
//   json.set("crash_detected", crashDetected);
//   json.set("esp32_online",   true);
//   json.set("system_state",   stateToString(currentState));
//   json.set("last_updated",   (int)(millis()));

//   Firebase.RTDB.updateNode(&fbdo, "/smart_helmet/data", &json);
// }

// // ── Activate crash alerts ─────────────────────────────────────────────────────
// void activateCrashAlerts() {
//   // Buzzer SOS pattern
//   for (int i = 0; i < 3; i++) {
//     tone(BUZZER_PIN, 1000, 200);
//     delay(300);
//   }
//   // Red LED on, green off
//   digitalWrite(LED_RED_PIN,   HIGH);
//   digitalWrite(LED_GREEN_PIN, LOW);

//   // Immediately push crash to Firebase
//   Firebase.RTDB.setBool(&fbdo,   "/smart_helmet/data/crash_detected", true);
//   Firebase.RTDB.setString(&fbdo, "/smart_helmet/data/system_state", "crash_confirmed");
// }

// // ── Reset crash state ─────────────────────────────────────────────────────────
// void resetCrashState() {
//   currentState  = MONITORING;
//   crashDetected = false;
//   noTone(BUZZER_PIN);
//   digitalWrite(LED_RED_PIN, LOW);
//   Firebase.RTDB.setBool(&fbdo,   "/smart_helmet/data/crash_detected", false);
//   Firebase.RTDB.setString(&fbdo, "/smart_helmet/data/system_state",   "monitoring");
//   Serial.println("[CRASH] State reset by button");
// }

// // ── Update LEDs based on state ────────────────────────────────────────────────
// void updateStatusLEDs() {
//   switch (currentState) {
//     case MONITORING:
//       // Slow blink green
//       digitalWrite(LED_GREEN_PIN,
//                    (millis() / 1000) % 2 == 0 ? HIGH : LOW);
//       digitalWrite(LED_RED_PIN, LOW);
//       break;
//     case IMPACT_DETECTED:
//       // Fast blink amber (both LEDs alternate)
//       {
//         bool fast = (millis() / 200) % 2 == 0;
//         digitalWrite(LED_GREEN_PIN, fast  ? HIGH : LOW);
//         digitalWrite(LED_RED_PIN,   !fast ? HIGH : LOW);
//       }
//       break;
//     case CRASH_CONFIRMED:
//       // Solid red
//       digitalWrite(LED_GREEN_PIN, LOW);
//       digitalWrite(LED_RED_PIN,   HIGH);
//       break;
//   }
// }

// // ── State to string ───────────────────────────────────────────────────────────
// String stateToString(SystemState s) {
//   switch (s) {
//     case IMPACT_DETECTED:  return "impact_detected";
//     case CRASH_CONFIRMED:  return "crash_confirmed";
//     default:               return "monitoring";
//   }
// }

// // ── WiFi connection ───────────────────────────────────────────────────────────
// void connectWiFi() {
//   WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
//   Serial.print("[WiFi] Connecting");
//   int attempts = 0;
//   while (WiFi.status() != WL_CONNECTED && attempts < 40) {
//     delay(500);
//     Serial.print(".");
//     attempts++;
//   }
//   if (WiFi.status() == WL_CONNECTED) {
//     Serial.printf("\n[WiFi] Connected — IP: %s\n",
//                   WiFi.localIP().toString().c_str());
//   } else {
//     Serial.println("\n[WiFi] Failed to connect!");
//   }
// }

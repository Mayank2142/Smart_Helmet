// ============================================================
//  Firebase options loaded from .env file
//  No API keys are hardcoded in source code.
//  See .env file for configuration values.
// ============================================================

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static FirebaseOptions get android => FirebaseOptions(
    apiKey: dotenv.env['FIREBASE_API_KEY'] ?? '',
    appId: dotenv.env['FIREBASE_APP_ID'] ?? '',
    messagingSenderId: dotenv.env['FIREBASE_MESSAGING_SENDER_ID'] ?? '',
    projectId: dotenv.env['FIREBASE_PROJECT_ID'] ?? '',
    databaseURL: dotenv.env['FIREBASE_DATABASE_URL'] ?? '',
    storageBucket: dotenv.env['FIREBASE_STORAGE_BUCKET'] ?? '',
  );

  static FirebaseOptions get ios => FirebaseOptions(
    apiKey: dotenv.env['IOS_FIREBASE_API_KEY'] ?? '',
    appId: dotenv.env['IOS_FIREBASE_APP_ID'] ?? '',
    messagingSenderId: dotenv.env['IOS_FIREBASE_MESSAGING_SENDER_ID'] ?? '',
    projectId: dotenv.env['IOS_FIREBASE_PROJECT_ID'] ?? '',
    databaseURL: dotenv.env['IOS_FIREBASE_DATABASE_URL'] ?? '',
    storageBucket: dotenv.env['IOS_FIREBASE_STORAGE_BUCKET'] ?? '',
    iosBundleId: dotenv.env['IOS_BUNDLE_ID'] ?? 'com.example.smartHelmetApp',
  );
}
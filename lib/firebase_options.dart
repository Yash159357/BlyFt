import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCZtxPv33ad8Mtsc32f674AyZRVuv85_Bg',
    appId: '1:174845136526:android:ffdbf5c0111b1daf6283df',
    messagingSenderId: '174845136526',
    projectId: 'blyft-6625b',
    storageBucket: 'blyft-6625b.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDRWWA7H2ZL7TLMH2Jxi7Z9hfHqYI5UEFA',
    appId: '1:174845136526:ios:af1612fce28b3b736283df',
    messagingSenderId: '174845136526',
    projectId: 'blyft-6625b',
    storageBucket: 'blyft-6625b.firebasestorage.app',
    iosClientId: '174845136526-vbam1db2o468esisk4uck5m6hlmj0o29.apps.googleusercontent.com',
    iosBundleId: 'com.example.newsai',
  );
}


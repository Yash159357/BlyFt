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
    apiKey: 'AIzaSyDsOHtSHC2ZgspQ0JBmTPdkToO2MgyUZ0w',
    appId: '1:1028748063703:android:1d547f38ca39d7099e9192',
    messagingSenderId: '1028748063703',
    projectId: 'blyft-31545',
    storageBucket: 'blyft-31545.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBEVwk-Cynijj3G3jXtzHfqqFvQbI55VIg',
    appId: '1:1028748063703:ios:9ade1b0134062ee39e9192',
    messagingSenderId: '1028748063703',
    projectId: 'blyft-31545',
    storageBucket: 'blyft-31545.firebasestorage.app',
    iosClientId: '1028748063703-ca8qaqrnhusoqi70qgivsl743c4agn6p.apps.googleusercontent.com',
    iosBundleId: 'com.example.newsai',
  );

}

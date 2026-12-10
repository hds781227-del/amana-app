// Configuration Firebase du projet amana-app-d24c0.
// Genere a partir de google-services.json et GoogleService-Info.plist.
// Ces cles identifient l'appli aupres de Firebase ; la securite des donnees
// repose sur les regles Firestore (firestore.rules), pas sur ces valeurs.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.iOS) return ios;
    return android;
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyDlxBfthRaI9FK7UuBzCRth_8x-UhrV_LE',
    appId: '1:1091055356149:android:728088fb7c5aa7b1a29dbc',
    messagingSenderId: '1091055356149',
    projectId: 'amana-app-d24c0',
    storageBucket: 'amana-app-d24c0.firebasestorage.app',
  );

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyBLnXemL_M31iXWX423gE3wH7BaLAaM-YU',
    appId: '1:1091055356149:ios:05c04cabebc5a43ea29dbc',
    messagingSenderId: '1091055356149',
    projectId: 'amana-app-d24c0',
    storageBucket: 'amana-app-d24c0.firebasestorage.app',
    iosBundleId: 'com.tappaulamana.amanaApp',
  );
}

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../firebase_options.dart';
import 'firestore_service.dart';

// Must be top-level — called by the OS when app is terminated
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class NotificationService {
  static final _fcm = FirebaseMessaging.instance;

  /// Call once after the user is authenticated to request permission and save token.
  static Future<void> init({
    required String userId,
    required FirestoreService firestore,
  }) async {
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      final token = await _fcm.getToken();
      if (token != null) {
        await firestore.saveFcmToken(userId, token);
      }

      _fcm.onTokenRefresh.listen((newToken) async {
        await firestore.saveFcmToken(userId, newToken);
      });
    }
  }

  /// Subscribe to message events that require navigation. Pass `_router.go` as [navigate].
  /// Call this from a widget that has a stable lifecycle (e.g. ScaffoldWithNavBar).
  static Future<void> setupNavigationHandlers(
    Future<void> Function(String route) navigate,
  ) async {
    // App in foreground — notification arrived
    FirebaseMessaging.onMessage.listen((_) => navigate('/notifications'));

    // App in background — user tapped notification
    FirebaseMessaging.onMessageOpenedApp.listen((_) => navigate('/notifications'));

    // App was terminated — user tapped notification that launched the app
    final initial = await _fcm.getInitialMessage();
    if (initial != null) {
      await navigate('/notifications');
    }
  }
}

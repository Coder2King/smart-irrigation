import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_constants.dart';
import '../firebase_options.dart';
import '../router/app_router.dart';
import 'auth_provider.dart';

const _alertsChannel = AndroidNotificationChannel(
  'alerts_channel',
  'Critical Alerts',
  description: 'Tank, leak and dry-well alerts from your irrigation system.',
  importance: Importance.high,
);

final _localNotifications = FlutterLocalNotificationsPlugin();

/// Top-level entry point required by [FirebaseMessaging.onBackgroundMessage].
/// Runs in a separate isolate when a push arrives while the app is
/// backgrounded or terminated — the OS already renders the notification
/// payload, so this just re-initializes Firebase for that isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Creates the Android notification channel and wires up tap handling.
/// Call once before `runApp`.
Future<void> initLocalNotifications() async {
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initSettings = InitializationSettings(android: androidInit);

  await _localNotifications.initialize(
    settings: initSettings,
    onDidReceiveNotificationResponse: (_) => _navigateToDashboard(),
  );

  await _localNotifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_alertsChannel);
}

void _navigateToDashboard() {
  rootNavigatorKey.currentContext?.go('/dashboard');
}

// ── Stream: whether push alerts are enabled (default true) ───────────────────
final pushNotificationsEnabledProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(currentUserProvider).uid;
  return FirebaseDatabase.instance
      .ref('${AppConstants.notificationPrefs(uid)}/push_enabled')
      .onValue
      .map((event) => event.snapshot.value != false);
});

// ── Service: registers the FCM token and shows foreground alerts ─────────────
class PushNotificationService {
  final Ref ref;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;

  PushNotificationService(this.ref);

  Future<void> init() async {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    final uid = ref.read(currentUserProvider).uid;
    final prefsSnap = await FirebaseDatabase.instance
        .ref('${AppConstants.notificationPrefs(uid)}/push_enabled')
        .get();
    final enabled = prefsSnap.value != false;

    if (enabled) {
      final token = await messaging.getToken();
      if (token != null) await _saveToken(token);
    }

    _tokenRefreshSub = messaging.onTokenRefresh.listen(_saveToken);
    _onMessageSub = FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    _onMessageOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((_) => _navigateToDashboard());

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) _navigateToDashboard();
  }

  Future<void> _saveToken(String token) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.fcmTokens(uid)}/$token')
        .set(ServerValue.timestamp);
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'alerts_channel',
          'Critical Alerts',
          channelDescription: 'Tank, leak and dry-well alerts from your irrigation system.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _onMessageSub?.cancel();
    _onMessageOpenedSub?.cancel();
  }
}

// ── Initializes the push service once per (authenticated) session ────────────
final pushNotificationInitProvider = FutureProvider<void>((ref) async {
  final service = PushNotificationService(ref);
  ref.onDispose(service.dispose);
  await service.init();
});

// ── Write: toggles push alerts and (de)registers this device's FCM token ─────
class PushNotificationNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> setEnabled(bool enabled) async {
    final uid = ref.read(currentUserProvider).uid;
    await FirebaseDatabase.instance
        .ref('${AppConstants.notificationPrefs(uid)}/push_enabled')
        .set(enabled);

    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;

    final tokenRef = FirebaseDatabase.instance.ref('${AppConstants.fcmTokens(uid)}/$token');
    if (enabled) {
      await tokenRef.set(ServerValue.timestamp);
    } else {
      await tokenRef.remove();
    }
  }
}

final pushNotificationNotifierProvider =
    NotifierProvider<PushNotificationNotifier, void>(PushNotificationNotifier.new);

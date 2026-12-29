import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_irrigation/firebase_options.dart';
import 'package:smart_irrigation/providers/push_notification_provider.dart';
import 'package:smart_irrigation/providers/theme_provider.dart';
import 'package:smart_irrigation/router/app_router.dart';
import 'package:smart_irrigation/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await initLocalNotifications();
  runApp(const ProviderScope(child: SmartIrrigationApp()));
}

class SmartIrrigationApp extends ConsumerWidget {
  const SmartIrrigationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router    = ref.watch(appRouterProvider);
    final isDark    = ref.watch(isDarkModeProvider);

    return MaterialApp.router(
      title: 'Aquora',
      debugShowCheckedModeBanner: false,
      theme:      AppTheme.lightTheme,
      darkTheme:  AppTheme.darkTheme,
      themeMode:  isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
    );
  }
}

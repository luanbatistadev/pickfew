import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'services/kept_media_service.dart';
import 'services/notification_service.dart';
import 'store/pro_store.dart';
import 'theme/app_layout.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  runZonedGuarded<Future<void>>(
    () async {
      final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
      FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

      unawaited(
        ProStore().configure().catchError(
          (Object error, StackTrace stack) =>
              FirebaseCrashlytics.instance.recordError(error, stack),
        ),
      );

      try {
        tz.initializeTimeZones();
        final String timezoneName = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(timezoneName));

        await Future.wait([
          KeptMediaService().init(),
          NotificationService().initialize(),
        ]);

        await NotificationService().scheduleRecurringNotifications();
      } catch (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack);
      }

      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);

      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      );

      runApp(const SwipeCleanerApp());
    },
    (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    },
  );
}

class SwipeCleanerApp extends StatelessWidget {
  const SwipeCleanerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pickfew',
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return AppLayout.clearWindowControls(context, child!);
      },
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: SplashScreen(next: (_) => const HomeScreen()),
    );
  }
}

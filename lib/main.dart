import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_constants.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/router/app_router.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global hata yakalayıcılar: Beklenmedik hatalarda uygulamanın açılışta çökmesini önler
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('PlatformError: $error');
    return true;
  };

  // .env dosyasını yükle
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('.env yükleme uyarısı: $e');
  }

  // Türkçe tarih formatı
  try {
    await initializeDateFormatting('tr_TR', null);
  } catch (e) {
    debugPrint('Date formatting init error: $e');
  }

  // Firebase Başlatma (zaman aşımı korumalı)
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 5));
    debugPrint('Firebase başarıyla başlatıldı.');
  } catch (e) {
    debugPrint('Firebase başlatma uyarısı: $e');
  }

  // Supabase Başlatma (zaman aşımı korumalı)
  try {
    final supabaseUrl = AppConstants.supabaseUrl;
    final supabaseAnonKey = AppConstants.supabaseAnonKey;
    if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      ).timeout(const Duration(seconds: 5));
      debugPrint('Supabase Storage başarıyla başlatıldı.');
    } else {
      debugPrint('Supabase .env bilgileri eksik.');
    }
  } catch (e) {
    debugPrint('Supabase başlatma hatası: $e');
  }

  // SharedPreferences başlatma (hata durumunda uygulama çökmesin)
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('SharedPreferences başlatma uyarısı: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const NrtApp(),
    ),
  );

  // İlk frame çizildikten sonra lokal bildirim servisini arka planda başlat (açılışı bloklamaz)
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(NotificationService.instance.init(requestPermission: true));
  });
}

class NrtApp extends ConsumerWidget {
  const NrtApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('tr', 'TR'),
        Locale('en', 'US'),
      ],
      locale: const Locale('tr', 'TR'),
    );
  }
}

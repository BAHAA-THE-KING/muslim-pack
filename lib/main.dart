import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'core/constants/arabic_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/local/app_database.dart';
import 'data/repositories/settings_repository.dart';
import 'domain/models/app_settings.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/main_shell.dart';
import 'providers/app_providers.dart';
import 'services/auto_backup_scheduler.dart';
import 'services/background_workers.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz_data.initializeTimeZones();
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } catch (_) {
    // Keep the timezone package default.
  }
  await initializeDateFormatting('ar');

  // Opens the existing DB (or creates it once). Schema upgrades are additive
  // only — prayer history, Qada, and settings survive normal APK updates.
  await AppDatabase.instance.initMain();
  // Insert any newly added settings keys without overwriting user values.
  await SettingsRepository().ensureDefaults();
  await NotificationService.instance.init();
  try {
    await Alarm.init();
  } catch (_) {
    // Alarm initialization is best-effort on unsupported hosts.
  }

  runApp(
    const ProviderScope(
      child: _DeferredStartup(child: MuslimPackApp()),
    ),
  );
}

Future<void> _initDeferredServices() async {
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      kReplenishUniqueName,
      kReplenishTaskName,
      frequency: const Duration(hours: 12),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (_) {
    // Background replenishment is best-effort after the first frame.
  }

  try {
    await AndroidAlarmManager.initialize();
    await AutoBackupScheduler().sync();
  } catch (_) {
    // Exact midnight scheduling is best-effort during startup.
  }
}

class _DeferredStartup extends StatefulWidget {
  const _DeferredStartup({required this.child});

  final Widget child;

  @override
  State<_DeferredStartup> createState() => _DeferredStartupState();
}

class _DeferredStartupState extends State<_DeferredStartup> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initDeferredServices());
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MuslimPackApp extends ConsumerWidget {
  const MuslimPackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final settings = settingsAsync.value ?? AppSettings.defaults();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: ArabicStrings.appName,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: settings.materialThemeMode,
      theme: AppTheme.build(settings.seedColor, Brightness.light),
      darkTheme: AppTheme.build(settings.seedColor, Brightness.dark),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      // Keys keep Element identity stable across theme-only settings rebuilds
      // and make the onboarded→MainShell swap explicit.
      home: settingsAsync.isLoading
          ? const _SplashScreen(key: ValueKey('splash'))
          : settingsAsync.hasError
          ? _BootstrapError(
              key: const ValueKey('bootstrap-error'),
              error: settingsAsync.error!,
            )
          : settings.onboarded
          ? const MainShell(key: ValueKey('main-shell'))
          : const OnboardingScreen(key: ValueKey('onboarding')),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mosque_rounded, size: 64),
            const SizedBox(height: 16),
            Text(
              ArabicStrings.appName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _BootstrapError extends ConsumerWidget {
  const _BootstrapError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48),
              const SizedBox(height: 16),
              const Text(ArabicStrings.errorGeneric, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => ref.invalidate(settingsProvider),
                child: const Text(ArabicStrings.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

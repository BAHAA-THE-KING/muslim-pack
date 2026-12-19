import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';
import '../../domain/models/backup_models.dart';
import '../../features/alarms/alarm_ring_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/qada/qada_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/today/today_screen.dart';
import '../../providers/app_providers.dart';
import '../../services/notification_service.dart';
import '../../services/prayer_widget_service.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _index = 0;
  final Set<int> _visitedTabs = <int>{0};
  bool _alarmRouteOpen = false;
  bool _permissionPromptOpen = false;
  bool _bootstrapping = false;
  Timer? _minuteTimer;
  Timer? _widgetSyncDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.onActionHandled = _refreshAfterNotificationAction;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumeWidgetOpen();
      _scheduleWidgetSync();
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) unawaited(_bootstrap());
      });
    });
    _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      ref.read(todayProvider.notifier).refresh();
    });
  }

  void _scheduleWidgetSync() {
    _widgetSyncDebounce?.cancel();
    _widgetSyncDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      unawaited(_syncWidget());
    });
  }

  Future<void> _syncWidget() async {
    final state = ref.read(todayProvider).value;
    if (state != null) await PrayerWidgetService.sync(state);
  }

  Future<void> _consumeWidgetOpen() async {
    if (!await PrayerWidgetService.consumeTodayOpen()) return;
    if (!mounted) return;
    setState(() => _index = 0);
  }

  @override
  void dispose() {
    _minuteTimer?.cancel();
    _widgetSyncDebounce?.cancel();
    NotificationService.onActionHandled = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _refreshAfterNotificationAction() {
    if (!mounted) return;
    ref.read(todayProvider.notifier).refresh();
    if (_visitedTabs.contains(1)) {
      ref.read(calendarProvider.notifier).refresh();
    }
    if (_visitedTabs.contains(2)) {
      ref.read(qadaProvider.notifier).refresh();
    }
    final now = DateTime.now();
    ref.invalidate(sunnahEntriesForDateProvider(DateKeys.todayKey(now)));
    ref.invalidate(
      sunnahEntriesForDateProvider(
        DateKeys.toDateKey(
          DateKeys.normalizeDay(now).subtract(const Duration(days: 1)),
        ),
      ),
    );
  }

  Future<void> _bootstrap() async {
    if (_bootstrapping) return;
    _bootstrapping = true;
    try {
      try {
        await ref.read(reconciliationServiceProvider).reconcile();
        await ref.read(reminderSchedulerProvider).rescheduleAll();
      } catch (_) {
        // The UI still works without scheduling privileges.
      }
      try {
        final result = await ref
            .read(autoBackupServiceProvider)
            .ensureDailyBackup();
        await ref.read(autoBackupSchedulerProvider).sync();
        if (result.status == AutoBackupStatus.created) {
          await ref.read(settingsProvider.notifier).refresh();
          ref.invalidate(autoBackupFilesProvider);
        }
      } catch (_) {
        // Automatic backups are best-effort on resume.
      }
      try {
        await ref.read(permissionHealthProvider.notifier).refresh();
      } catch (_) {
        // Permission health is also shown on demand in Settings.
      }
      if (!mounted) return;
      ref.read(todayProvider.notifier).refresh();
      if (_visitedTabs.contains(1)) {
        ref.read(calendarProvider.notifier).refresh();
      }
      if (_visitedTabs.contains(2)) {
        ref.read(qadaProvider.notifier).refresh();
      }
      ref.invalidate(sunnahEntriesForDateProvider(DateKeys.todayKey()));
      await _maybePromptAutoBackupPermission();
    } finally {
      _bootstrapping = false;
    }
  }

  Future<void> _maybePromptAutoBackupPermission() async {
    if (!mounted || _permissionPromptOpen || _alarmRouteOpen) return;
    try {
      final settings = await ref.read(settingsRepositoryProvider).getSettings();
      if (!settings.onboarded ||
          !settings.autoBackupEnabled ||
          settings.autoBackupPermissionPromptShown) {
        return;
      }
      final storage = ref.read(storageAccessServiceProvider);
      if (await storage.isGranted()) return;
      if (!mounted || _permissionPromptOpen || _alarmRouteOpen) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

      _permissionPromptOpen = true;
      final messenger = ScaffoldMessenger.of(context);
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(ArabicStrings.autoBackupPromptTitle),
          content: const Text(ArabicStrings.autoBackupPromptBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('later'),
              child: const Text(ArabicStrings.autoBackupPromptLater),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('grant'),
              child: const Text(ArabicStrings.autoBackupGrantPermission),
            ),
          ],
        ),
      );
      if (!mounted) return;
      try {
        await ref
            .read(settingsProvider.notifier)
            .setAutoBackupPermissionPromptShown(true);
      } catch (_) {
        // Prompt state is best-effort.
      }
      if (action == 'grant' && mounted) {
        final granted = await storage.request();
        if (!mounted) return;
        if (granted) {
          try {
            final result = await ref
                .read(autoBackupServiceProvider)
                .ensureDailyBackup();
            await ref.read(autoBackupSchedulerProvider).sync();
            if (result.status == AutoBackupStatus.created) {
              await ref.read(settingsProvider.notifier).refresh();
            }
            ref.invalidate(autoBackupFilesProvider);
          } catch (_) {
            // The backup page exposes manual retry and status details.
          }
          try {
            await ref.read(permissionHealthProvider.notifier).refresh();
          } catch (_) {
            // Ignore health refresh failures.
          }
        } else {
          messenger.showSnackBar(
            const SnackBar(
              content: Text(ArabicStrings.autoBackupPermissionDenied),
            ),
          );
        }
      }
    } catch (_) {
      // Never block app startup on backup permission prompting.
    } finally {
      _permissionPromptOpen = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _bootstrap();
      _consumeWidgetOpen();
      _scheduleWidgetSync();
    }
  }

  void _openAlarm(AlarmSettings alarm) {
    if (_alarmRouteOpen) return;
    _alarmRouteOpen = true;
    // The ringing provider can update while the tree is building; defer the
    // navigation so we never mutate the navigator during a build scope.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _alarmRouteOpen = false;
        return;
      }
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => AlarmRingScreen(alarm: alarm),
            ),
          )
          .whenComplete(() => _alarmRouteOpen = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(todayProvider, (previous, next) {
      if (next.value != null) _scheduleWidgetSync();
    });
    ref.listen(alarmRingingProvider, (previous, next) {
      final set = next.value;
      if (set == null || set.alarms.isEmpty) return;
      // Never mutate the navigator synchronously from a listen callback —
      // that triggers "Tried to build dirty widget in the wrong build scope".
      final alarm = set.alarms.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openAlarm(alarm);
      });
    });

    final screens = <Widget>[
      TickerMode(
        enabled: _index == 0,
        child: const TodayScreen(),
      ),
      _visitedTabs.contains(1)
          ? const CalendarScreen()
          : const SizedBox.shrink(),
      _visitedTabs.contains(2) ? const QadaScreen() : const SizedBox.shrink(),
      _visitedTabs.contains(3)
          ? SettingsScreen(isActive: _index == 3)
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() {
          _index = value;
          _visitedTabs.add(value);
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            selectedIcon: Icon(Icons.mosque_rounded),
            label: ArabicStrings.tabToday,
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: ArabicStrings.tabCalendar,
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check_rounded),
            label: ArabicStrings.tabQada,
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: ArabicStrings.tabSettings,
          ),
        ],
      ),
    );
  }
}

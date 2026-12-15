import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../features/alarms/alarm_ring_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/qada/qada_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/today/today_screen.dart';
import '../../providers/app_providers.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _alarmRouteOpen = false;
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
    _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      ref.read(todayProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _minuteTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      await ref.read(reconciliationServiceProvider).reconcile();
      await ref.read(reminderSchedulerProvider).rescheduleAll();
    } catch (_) {
      // The UI still works without scheduling privileges.
    }
    if (!mounted) return;
    ref.read(todayProvider.notifier).refresh();
    ref.read(calendarProvider.notifier).refresh();
    ref.read(qadaProvider.notifier).refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _bootstrap();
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
      const TodayScreen(),
      const CalendarScreen(),
      const QadaScreen(),
      SettingsScreen(isActive: _index == 3),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/constants/preset_cities.dart';
import '../../core/theme/theme_presets.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';
import '../../services/permission_health_service.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _saving = false;

  late final AppSettings _base;

  // Step 1
  late String _locationName;
  late double _latitude;
  late double _longitude;
  late String _method;
  late String _madhab;
  late String _seedHex;
  late String _presetId;

  // Step 2
  PermissionHealth _health = PermissionHealth.unknown;
  bool _healthLoading = true;

  // Step 3
  bool _hasPreviousQada = false;
  final Map<PrayerType, int> _counts = {
    for (final prayer in PrayerType.values) prayer: 0,
  };
  final _years = TextEditingController();
  final _months = TextEditingController();
  final _days = TextEditingController();

  @override
  void initState() {
    super.initState();
    _base = ref.read(settingsProvider).value ?? AppSettings.defaults();
    _locationName = _base.locationName;
    _latitude = _base.latitude;
    _longitude = _base.longitude;
    _method = _base.calculationMethod;
    _madhab = _base.madhab;
    _seedHex = _base.themeSeedHex;
    _presetId = _base.themePresetId;
    _refreshHealth();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _years.dispose();
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _refreshHealth() async {
    setState(() => _healthLoading = true);
    final health = await ref.read(permissionHealthServiceProvider).check();
    if (!mounted) return;
    setState(() {
      _health = health;
      _healthLoading = false;
    });
  }

  Future<void> _detectLocation() async {
    final position = await ref
        .read(permissionHealthServiceProvider)
        .currentPosition();
    if (!mounted) return;
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(ArabicStrings.locationPermissionDenied)),
      );
      return;
    }
    setState(() {
      _latitude = position.latitude;
      _longitude = position.longitude;
      _locationName = 'موقعي الحالي';
    });
    await _refreshHealth();
  }

  Future<void> _pickCity() async {
    final city = await showModalBottomSheet<CityPreset>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        builder: (context, controller) => ListView.builder(
          controller: controller,
          itemCount: PresetCities.all.length,
          itemBuilder: (context, index) {
            final preset = PresetCities.all[index];
            return ListTile(
              leading: const Icon(Icons.location_city_rounded),
              title: Text(preset.nameAr),
              subtitle: Text(preset.countryAr),
              onTap: () => Navigator.of(context).pop(preset),
            );
          },
        ),
      ),
    );
    if (city == null) return;
    setState(() {
      _locationName = city.nameAr;
      _latitude = city.latitude;
      _longitude = city.longitude;
      _method = city.defaultMethodKey;
    });
  }

  Future<void> _showManualCoordinates() async {
    final latController = TextEditingController(text: _latitude.toString());
    final lonController = TextEditingController(text: _longitude.toString());
    final nameController = TextEditingController(text: _locationName);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(ArabicStrings.enterCoordinatesManually),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: ArabicStrings.locationName),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: latController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: ArabicStrings.latitude),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: lonController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: ArabicStrings.longitude),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(ArabicStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(ArabicStrings.save),
          ),
        ],
      ),
    );
    if (result == true) {
      final lat = double.tryParse(latController.text.trim());
      final lon = double.tryParse(lonController.text.trim());
      if (lat != null && lon != null && lat.abs() <= 90 && lon.abs() <= 180) {
        setState(() {
          _latitude = lat;
          _longitude = lon;
          if (nameController.text.trim().isNotEmpty) {
            _locationName = nameController.text.trim();
          }
        });
      }
    }
    latController.dispose();
    lonController.dispose();
    nameController.dispose();
  }

  Future<void> _requestPermission(String kind) async {
    final service = ref.read(permissionHealthServiceProvider);
    switch (kind) {
      case 'notifications':
        await service.requestNotifications();
      case 'exact':
        await service.requestExactAlarms();
      case 'battery':
        await service.requestBatteryUnrestricted();
      case 'fullscreen':
        await service.requestNotifications();
      case 'location':
        await service.requestLocation();
    }
    await _refreshHealth();
  }

  void _applyBulkEstimate() {
    final total =
        (int.tryParse(_years.text) ?? 0) * 365 +
        (int.tryParse(_months.text) ?? 0) * 30 +
        (int.tryParse(_days.text) ?? 0);
    if (total <= 0) return;
    setState(() {
      for (final prayer in PrayerType.values) {
        _counts[prayer] = total;
      }
    });
  }

  void _next() {
    if (_page == 0) {
      if (_locationName.trim().isEmpty ||
          _latitude.abs() > 90 ||
          _longitude.abs() > 180) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(ArabicStrings.locationPermissionDenied)),
        );
        return;
      }
    }
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final next = _base.copyWith(
        locationName: _locationName.trim(),
        latitude: _latitude,
        longitude: _longitude,
        calculationMethod: _method,
        madhab: _madhab,
        themeSeedHex: _seedHex,
        themePresetId: _presetId,
      );
      for (final prayer in PrayerType.values) {
        await ref
            .read(qadaRepositoryProvider)
            .setCustomDebt(prayer, _hasPreviousQada ? _counts[prayer]! : 0);
      }
      await ref.read(settingsProvider.notifier).completeOnboarding(next);
      try {
        await ref.read(reconciliationServiceProvider).reconcile();
      } catch (_) {
        // Non-fatal; reconciliation retries on resume.
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${ArabicStrings.errorGeneric}\n$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  const Icon(Icons.mosque_rounded, size: 28),
                  const SizedBox(width: 8),
                  Text(
                    ArabicStrings.appName,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_page + 1} / 3',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: (_page + 1) / 3),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (value) => setState(() => _page = value),
                children: [
                  _stepLocation(theme),
                  _stepPermissions(theme),
                  _stepQada(theme),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  if (_page > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pageController.previousPage(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                        ),
                        child: const Text(ArabicStrings.previous),
                      ),
                    ),
                  if (_page > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _page == 2
                                  ? ArabicStrings.startNow
                                  : ArabicStrings.next,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepLocation(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          ArabicStrings.stepOneTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.place_rounded),
                  title: Text(_locationName),
                  subtitle: Text(
                    '${_latitude.toStringAsFixed(4)}, ${_longitude.toStringAsFixed(4)}',
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: _detectLocation,
                    icon: const Icon(Icons.my_location_rounded),
                    label: const Text(ArabicStrings.detectLocation),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickCity,
                        icon: const Icon(Icons.location_city_rounded),
                        label: const Text(ArabicStrings.chooseCityManually),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: ArabicStrings.enterCoordinatesManually,
                      onPressed: _showManualCoordinates,
                      icon: const Icon(Icons.edit_location_alt_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _method,
          decoration: const InputDecoration(labelText: ArabicStrings.calculationMethod),
          items: const [
            DropdownMenuItem(value: 'umm_al_qura', child: Text('أم القرى')),
            DropdownMenuItem(value: 'muslim_world_league', child: Text('رابطة العالم الإسلامي')),
            DropdownMenuItem(value: 'egyptian', child: Text('الهيئة المصرية')),
            DropdownMenuItem(value: 'karachi', child: Text('كراتشي')),
            DropdownMenuItem(value: 'dubai', child: Text('دبي')),
            DropdownMenuItem(value: 'qatar', child: Text('قطر')),
            DropdownMenuItem(value: 'kuwait', child: Text('الكويت')),
            DropdownMenuItem(value: 'turkey', child: Text('تركيا')),
            DropdownMenuItem(value: 'north_america', child: Text('أمريكا الشمالية')),
            DropdownMenuItem(value: 'singapore', child: Text('سنغافورة')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _method = value);
          },
        ),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'shafi', label: Text(ArabicStrings.madhabShafi)),
            ButtonSegment(value: 'hanafi', label: Text(ArabicStrings.madhabHanafi)),
          ],
          selected: {_madhab},
          onSelectionChanged: (value) => setState(() => _madhab = value.first),
        ),
        const SizedBox(height: 20),
        Text(
          ArabicStrings.themeColor,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final preset in ThemePresets.all)
              _ColorDot(
                color: preset.seedColor,
                selected: _presetId == preset.id,
                onTap: () => setState(() {
                  _presetId = preset.id;
                  _seedHex = ThemePresets.colorToHex(preset.seedColor);
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _stepPermissions(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          ArabicStrings.stepTwoTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          ArabicStrings.permissionsIntro,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (_healthLoading)
          const Center(child: CircularProgressIndicator())
        else ...[
          _PermissionCard(
            icon: Icons.notifications_active_rounded,
            title: ArabicStrings.permissionNotifications,
            description: ArabicStrings.permissionNotificationsDesc,
            granted: _health.notifications,
            onRequest: () => _requestPermission('notifications'),
          ),
          _PermissionCard(
            icon: Icons.alarm_rounded,
            title: ArabicStrings.permissionExactAlarms,
            description: ArabicStrings.permissionExactAlarmsDesc,
            granted: _health.exactAlarms,
            onRequest: () => _requestPermission('exact'),
          ),
          _PermissionCard(
            icon: Icons.battery_charging_full_rounded,
            title: ArabicStrings.permissionBattery,
            description: ArabicStrings.permissionBatteryDesc,
            granted: _health.batteryUnrestricted,
            onRequest: () => _requestPermission('battery'),
          ),
          _PermissionCard(
            icon: Icons.fullscreen_rounded,
            title: ArabicStrings.permissionFullScreen,
            description: ArabicStrings.permissionFullScreenDesc,
            granted: _health.fullScreenIntent,
            onRequest: () => _requestPermission('fullscreen'),
          ),
          _PermissionCard(
            icon: Icons.place_rounded,
            title: ArabicStrings.healthLocation,
            description: ArabicStrings.detectLocation,
            granted: _health.location,
            onRequest: () => _requestPermission('location'),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _refreshHealth,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text(ArabicStrings.refreshHealth),
        ),
      ],
    );
  }

  Widget _stepQada(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          ArabicStrings.stepThreeTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text(ArabicStrings.noPreviousQada)),
            ButtonSegment(value: true, label: Text(ArabicStrings.havePreviousQada)),
          ],
          selected: {_hasPreviousQada},
          onSelectionChanged: (value) =>
              setState(() => _hasPreviousQada = value.first),
        ),
        if (_hasPreviousQada) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ArabicStrings.bulkEstimator,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _estimateField(_years, ArabicStrings.years)),
                      const SizedBox(width: 8),
                      Expanded(child: _estimateField(_months, ArabicStrings.months)),
                      const SizedBox(width: 8),
                      Expanded(child: _estimateField(_days, ArabicStrings.days)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _applyBulkEstimate,
                      icon: const Icon(Icons.calculate_rounded),
                      label: const Text(ArabicStrings.applyToAll),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            ArabicStrings.customQadaCounts,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          for (final prayer in PrayerType.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      prayer.nameAr,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _counts[prayer] = ((_counts[prayer] ?? 0) - 1).clamp(0, 999999);
                    }),
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_counts[prayer] ?? 0}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _counts[prayer] = ((_counts[prayer] ?? 0) + 1).clamp(0, 999999);
                    }),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _estimateField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(
                  color: Theme.of(context).colorScheme.onSurface,
                  width: 3,
                )
              : null,
        ),
        child: selected
            ? const Icon(Icons.check_rounded, color: Colors.white)
            : null,
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
    required this.onRequest,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = granted ? Colors.green : theme.colorScheme.error;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            granted
                ? Icon(Icons.check_circle_rounded, color: color)
                : TextButton(
                    onPressed: onRequest,
                    child: const Text(ArabicStrings.permissionEnable),
                  ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../domain/models/app_settings.dart';
import '../../../domain/models/sunnah_models.dart';
import '../../../providers/app_providers.dart';
import '../widgets/settings_shared.dart';

class SunnahSettingsPage extends ConsumerWidget {
  const SunnahSettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => ref.read(settingsProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsSectionCard(
            children: [_SunnahSettingsSection(settings: settings)],
          ),
        ],
      ),
    );
  }
}

class _SunnahSettingsSection extends ConsumerWidget {
  const _SunnahSettingsSection({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.sunnahSubtitleNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(ArabicStrings.sunnahEnableTracking),
          value: settings.sunnahEnabled,
          onChanged: notifier.setSunnahEnabled,
        ),
        if (settings.sunnahEnabled) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowNonConfirmed),
            subtitle: const Text(ArabicStrings.sunnahShowNonConfirmedDesc),
            value: settings.sunnahShowNonConfirmed,
            onChanged: notifier.setSunnahShowNonConfirmed,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowDailyCard),
            subtitle: const Text(ArabicStrings.sunnahShowDailyCardDesc),
            value: settings.sunnahShowDailyNawafilCard,
            onChanged: notifier.setSunnahShowDailyNawafilCard,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowWitrAfterIsha),
            value: settings.sunnahShowWitrAfterIsha,
            onChanged: notifier.setSunnahShowWitrAfterIsha,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Text(
              ArabicStrings.sunnahTimedRemindersSection,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahRemindDuha),
            subtitle: const Text(ArabicStrings.sunnahRemindDuhaWindow),
            value: settings.sunnahRemindDuha,
            onChanged: notifier.setSunnahRemindDuha,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahRemindWitr),
            subtitle: const Text(ArabicStrings.sunnahRemindWitrWindow),
            value: settings.sunnahRemindWitr,
            onChanged: notifier.setSunnahRemindWitr,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahRemindQiyam),
            subtitle: const Text(ArabicStrings.sunnahRemindQiyamWindow),
            value: settings.sunnahRemindQiyam,
            onChanged: notifier.setSunnahRemindQiyam,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahReminderAlarm),
            subtitle: const Text(ArabicStrings.sunnahReminderAlarmDesc),
            value: settings.sunnahReminderAlarm,
            onChanged: notifier.setSunnahReminderAlarm,
          ),
          const SizedBox(height: 4),
          Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 6),
              leading: Icon(
                Icons.tune_rounded,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                ArabicStrings.sunnahCustomize,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              children: [
                for (final category in [
                  SunnahCategory.rawatibConfirmed,
                  SunnahCategory.rawatibNonConfirmed,
                  SunnahCategory.dailyNawafil,
                ]) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      child: Text(
                        category.nameAr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  for (final type in SunnahCatalog.byCategory(category))
                    _SunnahSettingRow(
                      type: type,
                      settings: settings,
                      notifier: notifier,
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SunnahSettingRow extends StatelessWidget {
  const _SunnahSettingRow({
    required this.type,
    required this.settings,
    required this.notifier,
  });

  final SunnahType type;
  final AppSettings settings;
  final SettingsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = !settings.sunnahDisabledKeys.contains(type.dbKey);
    final rakahs =
        settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              type.nameAr,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (type.isFlexible && enabled)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: rakahs - type.rakahStep >= type.minRakahs
                  ? () => notifier.setSunnahDefaultRakahs(
                      type,
                      rakahs - type.rakahStep,
                    )
                  : null,
              icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
            ),
          if (type.isFlexible && enabled)
            SizedBox(
              width: 26,
              child: Text(
                '$rakahs',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (type.isFlexible && enabled)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: rakahs + type.rakahStep <= type.maxRakahs
                  ? () => notifier.setSunnahDefaultRakahs(
                      type,
                      rakahs + type.rakahStep,
                    )
                  : null,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
            ),
          Switch(
            value: enabled,
            onChanged: (value) => notifier.setSunnahEnabledKey(type, value),
          ),
        ],
      ),
    );
  }
}

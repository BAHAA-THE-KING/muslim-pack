import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';
import '../../core/utils/month_names.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/daily_prayer_entry.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/qada_models.dart';
import '../../providers/app_providers.dart';
import 'bulk_qada_sheet.dart';

enum _QadaListSort { byType, oldestFirst }

class QadaScreen extends ConsumerWidget {
  const QadaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(qadaProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 44),
              const SizedBox(height: 12),
              Text('${ArabicStrings.errorGeneric}\n$error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(qadaProvider),
                child: const Text(ArabicStrings.retry),
              ),
            ],
          ),
        ),
      ),
      data: (summary) => _QadaBody(
        summary: summary,
        settings: ref.watch(settingsProvider).value ?? AppSettings.defaults(),
      ),
    );
  }
}

class _QadaBody extends ConsumerStatefulWidget {
  const _QadaBody({required this.summary, required this.settings});

  final QadaGlobalSummary summary;
  final AppSettings settings;

  @override
  ConsumerState<_QadaBody> createState() => _QadaBodyState();
}

class _QadaBodyState extends ConsumerState<_QadaBody> {
  _QadaListSort _sort = _QadaListSort.byType;

  QadaGlobalSummary get summary => widget.summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Text(
              ArabicStrings.qadaTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: ArabicStrings.undoLastQada,
              onPressed: () => _undo(context, ref),
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: ArabicStrings.qadaCalculator,
              onPressed: () => showBulkQadaSheet(context),
              icon: const Icon(Icons.calculate_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ArabicStrings.qadaSummaryTitle,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${summary.totalRemaining}',
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _BreakdownPill(
                      label: ArabicStrings.qadaCustomPart,
                      value: summary.totalCustomCount,
                    ),
                    const SizedBox(width: 8),
                    _BreakdownPill(
                      label: ArabicStrings.qadaCalendarPart,
                      value: summary.totalCalendarMissedCount,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: summary.progress,
                    minHeight: 10,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${ArabicStrings.qadaProgress}: '
                  '${(summary.progress * 100).round()}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (summary.totalRemaining > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    ArabicStrings.qadaPace
                        .replaceFirst(
                          '%s',
                          (summary.recentDailyPace <= 0 ? 1 : summary.recentDailyPace)
                              .toString(),
                        )
                        .replaceFirst(
                          '%s',
                          (summary.estimatedDaysToClear ?? 0).toString(),
                        ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                ArabicStrings.qadaListTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            PopupMenuButton<_QadaListSort>(
              tooltip: ArabicStrings.qadaSort,
              initialValue: _sort,
              onSelected: (value) => setState(() => _sort = value),
              itemBuilder: (context) => [
                CheckedPopupMenuItem(
                  value: _QadaListSort.byType,
                  checked: _sort == _QadaListSort.byType,
                  child: const Text(ArabicStrings.qadaSortByType),
                ),
                CheckedPopupMenuItem(
                  value: _QadaListSort.oldestFirst,
                  checked: _sort == _QadaListSort.oldestFirst,
                  child: const Text(ArabicStrings.qadaSortOldest),
                ),
              ],
              icon: const Icon(Icons.sort_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_sort == _QadaListSort.byType)
          for (final prayer in PrayerType.values)
            _PrayerQadaCard(
              item: summary.forPrayer(prayer),
              onPay: () => _pay(context, ref, prayer),
              onEdit: () => _editCustomDebt(context, ref, prayer, summary),
            )
        else ...[
          for (final prayer in PrayerType.values)
            if (summary.forPrayer(prayer).customCount > 0)
              _PrayerQadaCard(
                item: PrayerDebtItem(
                  prayer: prayer,
                  customCount: summary.forPrayer(prayer).customCount,
                  calendarMissedCount: 0,
                ),
                onPay: () => _pay(context, ref, prayer),
                onEdit: () => _editCustomDebt(context, ref, prayer, summary),
              ),
          for (final entry in summary.missedEntries)
            _DatedQadaCard(
              entry: entry,
              useShamiMonthNames: widget.settings.useShamiMonthNames,
              onPay: () => _payDated(context, ref, entry),
            ),
        ],
        if (!summary.hasDebt)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                ArabicStrings.nothingRemaining,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _payDated(
    BuildContext context,
    WidgetRef ref,
    DailyPrayerEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref.read(qadaProvider.notifier).payCalendarMissed(
      dateKey: entry.dateKey,
      prayer: entry.prayer,
    );
    if (!context.mounted) return;
    if (!result.paid) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ArabicStrings.noRemainingDebt.replaceFirst(
              '%s',
              entry.prayer.nameForDateKey(entry.dateKey),
            ),
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ArabicStrings.qadaHealedCalendar
              .replaceFirst('%s', entry.prayer.nameForDateKey(entry.dateKey))
              .replaceFirst('%s', entry.dateKey),
        ),
        action: SnackBarAction(
          label: ArabicStrings.undo,
          onPressed: () => ref.read(qadaProvider.notifier).undo(
            filterPrayer: entry.prayer,
          ),
        ),
      ),
    );
  }

  Future<void> _pay(BuildContext context, WidgetRef ref, PrayerType prayer) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref.read(qadaProvider.notifier).payOne(prayer);
    if (!context.mounted) return;
    if (!result.paid) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ArabicStrings.noRemainingDebt.replaceFirst('%s', prayer.nameAr),
          ),
        ),
      );
      return;
    }
    final message = result.healedDateKey != null
        ? ArabicStrings.qadaHealedCalendar
              .replaceFirst('%s', prayer.nameAr)
              .replaceFirst('%s', result.healedDateKey!)
        : ArabicStrings.qadaPaidCustom.replaceFirst('%s', prayer.nameAr);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: ArabicStrings.undo,
          onPressed: () => ref.read(qadaProvider.notifier).undo(
            filterPrayer: prayer,
          ),
        ),
      ),
    );
  }

  Future<void> _undo(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref.read(qadaProvider.notifier).undo();
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? ArabicStrings.qadaUndone : ArabicStrings.noQadaToUndo,
        ),
      ),
    );
  }

  Future<void> _editCustomDebt(
    BuildContext context,
    WidgetRef ref,
    PrayerType prayer,
    QadaGlobalSummary summary,
  ) async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => _CustomDebtDialog(
        prayer: prayer,
        initialCount: summary.forPrayer(prayer).customCount,
      ),
    );
    if (result == null) return;
    if (!context.mounted) return;
    await ref.read(qadaProvider.notifier).setCustomDebt(prayer, result);
  }
}

class _BreakdownPill extends StatelessWidget {
  const _BreakdownPill({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$label: $value',
          style: theme.textTheme.labelSmall,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _PrayerQadaCard extends StatelessWidget {
  const _PrayerQadaCard({
    required this.item,
    required this.onPay,
    required this.onEdit,
  });

  final PrayerDebtItem item;
  final VoidCallback onPay;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  item.prayer.nameAr,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.prayer.rakahLabel,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${item.totalCount}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _MiniPill(
                  label: '${ArabicStrings.customBalance}: ${item.customCount}',
                ),
                _MiniPill(
                  label: '${ArabicStrings.calendarMissed}: ${item.calendarMissedCount}',
                ),
              ],
            ),
            if (item.onlyCalendarDebt) ...[
              const SizedBox(height: 6),
              Text(
                ArabicStrings.calendarHealingHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.tertiary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: item.totalCount > 0 ? onPay : null,
                    child: Text(
                      ArabicStrings.payOneQada.replaceFirst(
                        '%s',
                        item.prayer.nameAr,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: onEdit,
                  tooltip: ArabicStrings.editCustomQada,
                  icon: const Icon(Icons.edit_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DatedQadaCard extends StatelessWidget {
  const _DatedQadaCard({
    required this.entry,
    required this.useShamiMonthNames,
    required this.onPay,
  });

  final DailyPrayerEntry entry;
  final bool useShamiMonthNames;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateKeys.fromDateKey(entry.dateKey);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.prayer.nameForDateKey(entry.dateKey),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              GregorianMonthNames.formatFullDate(
                date,
                useShamiNames: useShamiMonthNames,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: onPay,
                child: const Text(ArabicStrings.payThisQada),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }
}

class _CustomDebtDialog extends StatefulWidget {
  const _CustomDebtDialog({
    required this.prayer,
    required this.initialCount,
  });

  final PrayerType prayer;
  final int initialCount;

  @override
  State<_CustomDebtDialog> createState() => _CustomDebtDialogState();
}

class _CustomDebtDialogState extends State<_CustomDebtDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialCount.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 0) {
      setState(() => _error = ArabicStrings.qadaCountNegative);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '${ArabicStrings.editCustomQada} - ${widget.prayer.nameAr}',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: ArabicStrings.customBalance,
            ),
            onSubmitted: (_) => _save(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(ArabicStrings.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text(ArabicStrings.save),
        ),
      ],
    );
  }
}

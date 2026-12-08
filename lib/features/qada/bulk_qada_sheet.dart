import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';

Future<void> showBulkQadaSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const BulkQadaSheet(),
  );
}

class BulkQadaSheet extends ConsumerStatefulWidget {
  const BulkQadaSheet({super.key});

  @override
  ConsumerState<BulkQadaSheet> createState() => _BulkQadaSheetState();
}

class _BulkQadaSheetState extends ConsumerState<BulkQadaSheet> {
  late final Map<PrayerType, TextEditingController> _controllers;
  final _years = TextEditingController();
  final _months = TextEditingController();
  final _days = TextEditingController();

  @override
  void initState() {
    super.initState();
    final summary = ref.read(qadaProvider).value;
    _controllers = {
      for (final prayer in PrayerType.values)
        prayer: TextEditingController(
          text: (summary?.forPrayer(prayer).customCount ?? 0).toString(),
        ),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _years.dispose();
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  int _estimateTotal() {
    final years = int.tryParse(_years.text) ?? 0;
    final months = int.tryParse(_months.text) ?? 0;
    final days = int.tryParse(_days.text) ?? 0;
    return years * 365 + months * 30 + days;
  }

  void _applyEstimateToAll() {
    final total = _estimateTotal();
    if (total <= 0) return;
    for (final controller in _controllers.values) {
      controller.text = total.toString();
    }
    setState(() {});
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final values = <PrayerType, int>{
      for (final prayer in PrayerType.values)
        prayer: (int.tryParse(_controllers[prayer]!.text.trim()) ?? 0)
            .clamp(0, 999999),
    };

    // Release editable focus before async provider rebuilds dispose this sheet.
    FocusManager.instance.primaryFocus?.unfocus();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    await ref.read(qadaProvider.notifier).setAllCustomDebts(values);
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text(ArabicStrings.qadaPaidCustom)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ArabicStrings.qadaCalculator,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              ArabicStrings.bulkEstimator,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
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
                onPressed: _applyEstimateToAll,
                icon: const Icon(Icons.calculate_rounded),
                label: const Text(ArabicStrings.applyToAll),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              ArabicStrings.customQadaCounts,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            for (final prayer in PrayerType.values)
              _PerPrayerEditor(
                prayer: prayer,
                controller: _controllers[prayer]!,
                onChanged: () => setState(() {}),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_rounded),
                label: const Text(ArabicStrings.save),
              ),
            ),
          ],
        ),
      ),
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

class _PerPrayerEditor extends StatelessWidget {
  const _PerPrayerEditor({
    required this.prayer,
    required this.controller,
    required this.onChanged,
  });

  final PrayerType prayer;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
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
            visualDensity: VisualDensity.compact,
            onPressed: () {
              final value = int.tryParse(controller.text) ?? 0;
              controller.text = (value - 1).clamp(0, 999999).toString();
              onChanged();
            },
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => onChanged(),
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () {
              final value = int.tryParse(controller.text) ?? 0;
              controller.text = (value + 1).clamp(0, 999999).toString();
              onChanged();
            },
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}

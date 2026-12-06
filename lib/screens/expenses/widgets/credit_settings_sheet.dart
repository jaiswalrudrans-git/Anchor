import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/dimens.dart';
import '../../../core/constants/theme.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/utils/responsive.dart';
import '../../../providers/expenses_providers.dart';

Future<void> showCreditSettingsSheet(BuildContext context) {
  return CreditSettingsSheet.show(context);
}

class CreditSettingsSheet extends ConsumerStatefulWidget {
  const CreditSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    final isDesktop = !Breakpoints.isCompact(context);
    if (isDesktop) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Theme.of(ctx).colorScheme.surface,
          shape: RoundedRectangleBorder(borderRadius: AppDimens.borderRadiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Breakpoints.maxSheetDialogWidth,
            ),
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(24.0),
              child: CreditSettingsSheet(),
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusLg),
        ),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: const SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: CreditSettingsSheet(),
        ),
      ),
    );
  }

  @override
  ConsumerState<CreditSettingsSheet> createState() =>
      _CreditSettingsSheetState();
}

class _CreditSettingsSheetState extends ConsumerState<CreditSettingsSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  late final TextEditingController _dueDayController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(creditSettingsProvider).value;
    final limitVal = existing?.creditLimit;
    final dueDayVal = existing?.billDueDay;

    _limitController = TextEditingController(
      text: limitVal != null && limitVal > 0
          ? MoneyFormat.formatIndianString(
              limitVal == limitVal.roundToDouble()
                  ? limitVal.toStringAsFixed(0)
                  : limitVal.toStringAsFixed(2),
            )
          : '',
    );
    _dueDayController = TextEditingController(
      text: dueDayVal != null ? dueDayVal.toString() : '',
    );
  }

  @override
  void dispose() {
    _limitController.dispose();
    _dueDayController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    final rawLimit = _limitController.text.replaceAll(',', '').trim();
    final rawDue = _dueDayController.text.trim();

    final double? creditLimit =
        rawLimit.isEmpty ? null : double.tryParse(rawLimit);
    final int? billDueDay = rawDue.isEmpty ? null : int.tryParse(rawDue);

    setState(() => _isSaving = true);
    try {
      await ref.read(creditSettingsProvider.notifier).saveSettings(
            creditLimit: creditLimit,
            billDueDay: billDueDay,
          );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Credit settings saved.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Form(
      key: _formKey,
      child: Column(
        key: const Key('credit_settings_sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Credit settings',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, size: 20, color: palette.textSecondary),
                splashRadius: 18,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Optional settings to track utilization and bill due dates. Leave empty to hide.',
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          TextFormField(
            key: const Key('credit_limit_field'),
            controller: _limitController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [IndianGroupingInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Credit limit (optional)',
              prefixText: '₹ ',
              hintText: 'e.g. 20,000',
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return null;
              final clean = val.replaceAll(',', '').trim();
              final parsed = double.tryParse(clean);
              if (parsed == null || parsed <= 0) {
                return 'Credit limit must be greater than 0';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          TextFormField(
            key: const Key('bill_due_day_field'),
            controller: _dueDayController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            decoration: const InputDecoration(
              labelText: 'Bill due day (1–31, optional)',
              hintText: 'e.g. 15',
              helperText: 'Short months use the last day of the month.',
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return null;
              final parsed = int.tryParse(val.trim());
              if (parsed == null || parsed < 1 || parsed > 31) {
                return 'Enter a day between 1 and 31';
              }
              return null;
            },
          ),
          const SizedBox(height: 22),

          SizedBox(
            height: 46,
            child: ElevatedButton(
              key: const Key('save_credit_settings_button'),
              onPressed: _isSaving ? null : _handleSave,
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: _isSaving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onAccent,
                      ),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

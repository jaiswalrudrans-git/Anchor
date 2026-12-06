import 'package:flutter/services.dart';

/// Utilities for Indian currency formatting, compact representations,
/// and digit grouping while typing.
class MoneyFormat {
  MoneyFormat._();

  /// Formats an amount into a compact Indian representation.
  /// E.g. 50 -> ₹50, 1200 -> ₹1.2k, 150000 -> ₹1.5L, 20000000 -> ₹2Cr.
  static String formatCompact(double amount) {
    if (amount == 0) return '₹0';
    final isNegative = amount < 0;
    final absAmount = amount.abs();

    String result;
    if (absAmount >= 10000000) {
      final val = absAmount / 10000000;
      result = '${_formatTrimmed(val)}Cr';
    } else if (absAmount >= 100000) {
      final val = absAmount / 100000;
      result = '${_formatTrimmed(val)}L';
    } else if (absAmount >= 1000) {
      final val = absAmount / 1000;
      result = '${_formatTrimmed(val)}k';
    } else {
      result = _formatTrimmed(absAmount);
    }

    return isNegative ? '-₹$result' : '₹$result';
  }

  static String _formatTrimmed(double val) {
    if (val == val.roundToDouble()) {
      return val.toInt().toString();
    }
    final formatted = val.toStringAsFixed(1);
    if (formatted.endsWith('.0')) {
      return formatted.substring(0, formatted.length - 2);
    }
    return formatted;
  }

  /// Groups integer string in Indian numbering system: 12,34,567
  static String formatIndianDigits(String rawInteger) {
    if (rawInteger.length <= 3) return rawInteger;
    final last3 = rawInteger.substring(rawInteger.length - 3);
    final rest = rawInteger.substring(0, rawInteger.length - 3);

    final buffer = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      if (i > 0 && (rest.length - i) % 2 == 0) {
        buffer.write(',');
      }
      buffer.write(rest[i]);
    }
    buffer.write(',');
    buffer.write(last3);
    return buffer.toString();
  }

  /// Formats a complete numeric string (with optional decimals) using Indian grouping.
  static String formatIndianString(String input) {
    if (input.isEmpty) return '';
    final parts = input.split('.');
    final integerPart = parts[0].replaceAll(RegExp(r'\D'), '');
    final grouped = formatIndianDigits(integerPart);
    if (parts.length > 1) {
      final decimalPart = parts[1].replaceAll(RegExp(r'\D'), '');
      final truncatedDecimal = decimalPart.length > 2
          ? decimalPart.substring(0, 2)
          : decimalPart;
      return '$grouped.$truncatedDecimal';
    }
    return input.endsWith('.') ? '$grouped.' : grouped;
  }
}

/// Text input formatter applying Indian digit grouping live as the user types,
/// allowing at most 2 decimal places.
class IndianGroupingInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) {
      return newValue;
    }

    // Allow digits and at most one decimal point
    final clean = text.replaceAll(',', '');
    if (!RegExp(r'^\d*\.?\d*$').hasMatch(clean)) {
      return oldValue;
    }

    // Check decimal places max 2
    if (clean.contains('.')) {
      final decimalIndex = clean.indexOf('.');
      if (clean.length - 1 - decimalIndex > 2) {
        return oldValue;
      }
    }

    final formatted = MoneyFormat.formatIndianString(clean);

    // Calculate cursor position
    final cursor = newValue.selection.end;
    final oldCharsBeforeCursor =
        oldValue.text.substring(0, oldValue.selection.end.clamp(0, oldValue.text.length));
    final oldCommasBefore = ','.allMatches(oldCharsBeforeCursor).length;
    final cleanCharsBeforeCursor =
        clean.substring(0, (cursor - oldCommasBefore).clamp(0, clean.length));

    // Count position in formatted text matching cleanCharsBeforeCursor
    int newCursor = 0;
    int cleanCount = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (formatted[i] != ',') {
        cleanCount++;
      }
      if (cleanCount == cleanCharsBeforeCursor.length) {
        newCursor = i + 1;
        break;
      }
    }
    if (cleanCharsBeforeCursor.isEmpty) newCursor = 0;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: newCursor.clamp(0, formatted.length),
      ),
    );
  }
}

import '../../models/expense_transaction.dart';
import '../constants/category_keywords.dart';

class CategoryGuessResult {
  final String? category;
  final bool isAuto;
  final bool isMixed;
  final String? hint;

  const CategoryGuessResult({
    this.category,
    this.isAuto = false,
    this.isMixed = false,
    this.hint,
  });

  static const empty = CategoryGuessResult();
}

/// Smart Category Guesser that analyzes transaction titles:
/// 1. User's own history (exact match, then token match; frequency tie-break)
/// 2. Built-in keyword map (case-insensitive, Indian items)
/// 3. Multi-item parsing (commas / "and"): consistent category or mixed warning
class CategoryGuesser {
  CategoryGuesser._();

  static String normalize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> tokenize(String text) {
    final norm = normalize(text);
    if (norm.isEmpty) return const [];
    return norm.split(' ').where((t) => t.isNotEmpty).toList();
  }

  /// Guesses category for a given [title] taking into account [history] transactions.
  static CategoryGuessResult guess({
    required String title,
    List<ExpenseTransaction> history = const [],
  }) {
    final raw = title.trim();
    if (raw.isEmpty) {
      return CategoryGuessResult.empty;
    }

    // 1. Check for multiple items separated by commas or 'and' / '&'
    final segments = _splitItems(raw);
    if (segments.length > 1) {
      final detectedCategories = <String>{};
      for (final segment in segments) {
        final singleResult = _guessSingle(segment, history);
        if (singleResult != null) {
          detectedCategories.add(singleResult);
        }
      }

      if (detectedCategories.length == 1) {
        return CategoryGuessResult(
          category: detectedCategories.first,
          isAuto: true,
        );
      } else if (detectedCategories.length > 1) {
        return const CategoryGuessResult(
          category: null,
          isAuto: false,
          isMixed: true,
          hint: 'Mixed items, pick a category',
        );
      }
    }

    final singleMatch = _guessSingle(raw, history);
    if (singleMatch != null) {
      return CategoryGuessResult(category: singleMatch, isAuto: true);
    }

    return CategoryGuessResult.empty;
  }

  static List<String> _splitItems(String text) {
    final parts = text.split(RegExp(r',|\band\b|&', caseSensitive: false));
    return parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  }

  static String? _guessSingle(String text, List<ExpenseTransaction> history) {
    final normalized = normalize(text);
    if (normalized.isEmpty) return null;

    // (a) User's own history: Exact match
    final exactMatches = <String, int>{};
    for (final tx in history) {
      if (normalize(tx.title) == normalized && tx.category.isNotEmpty) {
        exactMatches[tx.category] = (exactMatches[tx.category] ?? 0) + 1;
      }
    }
    if (exactMatches.isNotEmpty) {
      return _mostFrequentCategory(exactMatches);
    }

    // (a.2) Token match in user's history
    final tokens = tokenize(normalized);
    final tokenMatches = <String, int>{};
    for (final tx in history) {
      if (tx.category.isEmpty) continue;
      final txTokens = tokenize(tx.title);
      for (final t in tokens) {
        if (t.length >= 3 && txTokens.contains(t)) {
          tokenMatches[tx.category] = (tokenMatches[tx.category] ?? 0) + 1;
        }
      }
    }
    if (tokenMatches.isNotEmpty) {
      return _mostFrequentCategory(tokenMatches);
    }

    // (b) Built-in keyword map
    return _matchKeyword(normalized);
  }

  static String? _matchKeyword(String normalizedText) {
    // Check multi-word keywords first, then single-word keywords
    for (final entry in CategoryKeywords.keywords.entries) {
      final category = entry.key;
      for (final kw in entry.value) {
        final normKw = normalize(kw);
        if (normKw.contains(' ')) {
          if (normalizedText.contains(normKw)) {
            return category;
          }
        }
      }
    }

    // Check single-word keywords against whole tokens
    final textTokens = normalizedText.split(' ').toSet();
    for (final entry in CategoryKeywords.keywords.entries) {
      final category = entry.key;
      for (final kw in entry.value) {
        final normKw = normalize(kw);
        if (!normKw.contains(' ')) {
          if (textTokens.contains(normKw)) {
            return category;
          }
        }
      }
    }

    return null;
  }

  static String _mostFrequentCategory(Map<String, int> counts) {
    var bestCat = counts.keys.first;
    var maxCount = -1;
    for (final entry in counts.entries) {
      if (entry.value > maxCount) {
        maxCount = entry.value;
        bestCat = entry.key;
      }
    }
    return bestCat;
  }
}

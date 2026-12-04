import 'dart:math' as math;

import '../../metadata/domain/services/metadata_normalization_service.dart';

/// Shared title ranking for indexed music and YouTube Music's catalog results.
class SearchRelevance {
  SearchRelevance(String query)
    : _literal = query.trim().toLowerCase(),
      _normalized = _searchKey(query),
      _compact = MetadataNormalizationService.searchKey(query) {
    _matchLiterally = _normalized.isEmpty || _literalSymbols.hasMatch(_literal);
    _words = _normalized.isEmpty ? const [] : _normalized.split(' ');
  }

  static final _separators = RegExp(r'[^\p{L}\p{M}\p{N}_]+', unicode: true);
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _literalSymbols = RegExp(r'[%_!]');

  final String _literal;
  final String _normalized;
  final String _compact;
  late final bool _matchLiterally;
  late final List<String> _words;
  final Map<String, int> _scores = {};

  static String _searchKey(String text) =>
      MetadataNormalizationService.searchKey(text.replaceAll(_separators, ' '));

  int score(String? text) {
    if (text == null || _literal.isEmpty) return 0;
    return _scores.putIfAbsent(text, () => _score(text));
  }

  int _score(String text) {
    final literal = text.trim().toLowerCase();
    if (literal == _literal) return 100;
    if (_matchLiterally) {
      return literal.contains(_literal) ? 76 : 0;
    }
    final normalized = _searchKey(text);
    if (normalized == _normalized) return 98;
    final compactTitle = _separators.hasMatch(literal.replaceAll(' ', ''))
        ? MetadataNormalizationService.searchKey(text)
        : normalized;
    if (compactTitle == _compact) return 96;
    if (normalized.startsWith('$_normalized ')) return 90;
    if (normalized.contains(_normalized) ||
        (_compact.isNotEmpty && compactTitle.contains(_compact))) {
      return 76;
    }

    final words = normalized.split(' ');
    var edits = 0;
    final used = <int>{};
    for (final query in _words) {
      // One missing, extra or swapped character in a word is common. Short
      // words and catalog numbers still have to match literally.
      final tolerance = !_letter.hasMatch(query) || query.length < 4
          ? 0
          : query.length < 8
          ? 1
          : 2;
      var bestIndex = -1;
      var bestDistance = tolerance + 1;
      for (var i = 0; i < words.length; i++) {
        if (used.contains(i)) continue;
        final word = words[i];
        final distance = word.startsWith(query)
            ? 0
            : tolerance == 0
            ? bestDistance
            : _editDistance(query, word, tolerance);
        if (distance >= bestDistance) continue;
        bestIndex = i;
        bestDistance = distance;
        if (distance == 0) break;
      }
      if (bestIndex == -1) return 0;
      used.add(bestIndex);
      edits += bestDistance;
    }
    return edits == 0 ? 66 : math.max(35, 62 - edits * 5);
  }

  int _editDistance(String query, String word, int limit) {
    final a = query.runes.toList();
    final b = word.runes.toList();
    if ((a.length - b.length).abs() > limit) return limit + 1;

    var previous = List.generate(b.length + 1, (i) => i);
    var twoBack = previous;
    for (var i = 1; i <= a.length; i++) {
      final row = List<int>.filled(b.length + 1, limit + 1)..[0] = i;
      for (
        var j = math.max(1, i - limit);
        j <= math.min(b.length, i + limit);
        j++
      ) {
        final same = a[i - 1] == b[j - 1];
        row[j] = math.min(
          previous[j - 1] + (same ? 0 : 1),
          math.min(previous[j] + 1, row[j - 1] + 1),
        );
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
          row[j] = math.min(row[j], twoBack[j - 2] + 1);
        }
      }
      twoBack = previous;
      previous = row;
    }
    return previous[b.length];
  }
}

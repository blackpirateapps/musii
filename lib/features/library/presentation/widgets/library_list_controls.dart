import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mergeSort;

import '../../../../core/constants/app_constants.dart';
import '../../../metadata/domain/services/metadata_normalization_service.dart';

enum LibrarySort {
  libraryOrder('Library Order'),
  nameAscending('A–Z'),
  nameDescending('Z–A'),
  artist('Artist'),
  album('Album'),
  recentlyAdded('Recently Added'),
  releaseYear('Newest Release'),
  mostSongs('Most Songs'),
  recentlyUpdated('Recently Updated');

  const LibrarySort(this.label);

  final String label;
}

class LibraryListControls extends StatelessWidget {
  const LibraryListControls({
    super.key,
    required this.filterHint,
    required this.onFilterChanged,
    required this.sort,
    required this.onSortChanged,
    this.extraSortOptions = const [],
  });

  final String filterHint;
  final ValueChanged<String> onFilterChanged;
  final LibrarySort sort;
  final ValueChanged<LibrarySort> onSortChanged;
  final List<LibrarySort> extraSortOptions;

  Future<void> _showSortOptions(BuildContext context) async {
    final selection = await showCupertinoModalPopup<LibrarySort>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Sort Library'),
        actions: [
          for (final option in [
            LibrarySort.libraryOrder,
            LibrarySort.nameAscending,
            LibrarySort.nameDescending,
            ...extraSortOptions,
          ])
            CupertinoActionSheetAction(
              isDefaultAction: option == sort,
              onPressed: () => Navigator.pop(context, option),
              child: Text(option.label),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (selection != null && context.mounted) onSortChanged(selection);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: CupertinoSearchTextField(
          placeholder: filterHint,
          onChanged: onFilterChanged,
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        onPressed: () => _showSortOptions(context),
        child: Row(
          children: [
            const Icon(CupertinoIcons.arrow_up_arrow_down, size: 17),
            const SizedBox(width: AppSpacing.xs),
            Text(sort == LibrarySort.libraryOrder ? 'Sort' : sort.label),
          ],
        ),
      ),
    ],
  );
}

List<T> filterAndSortLibraryItems<T>(
  List<T> items, {
  required String filter,
  required LibrarySort sort,
  required String Function(T) name,
  required Iterable<String?> Function(T) searchFields,
  Comparator<T>? compare,
}) {
  final query = MetadataNormalizationService.searchKey(filter);
  if (query.isEmpty &&
      (sort == LibrarySort.libraryOrder || sort == LibrarySort.recentlyAdded)) {
    return items;
  }
  final filtered = items.where((item) {
    return query.isEmpty ||
        searchFields(item).nonNulls.any(
          (field) =>
              MetadataNormalizationService.searchKey(field).contains(query),
        );
  }).toList();
  if (sort == LibrarySort.libraryOrder || sort == LibrarySort.recentlyAdded) {
    return filtered;
  }

  mergeSort(
    filtered,
    compare: (first, second) {
      final byField = compare?.call(first, second) ?? 0;
      if (byField != 0) return byField;
      final byName = compareLibraryNames(name(first), name(second));
      return sort == LibrarySort.nameDescending ? -byName : byName;
    },
  );
  return filtered;
}

int compareLibraryNames(String? first, String? second) {
  final a = MetadataNormalizationService.searchKey(first ?? '');
  final b = MetadataNormalizationService.searchKey(second ?? '');
  if (a.isEmpty && b.isNotEmpty) return 1;
  if (b.isEmpty && a.isNotEmpty) return -1;
  return a.compareTo(b);
}

import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';

class SearchFiltersSheet extends StatefulWidget {
  const SearchFiltersSheet({super.key, required this.initial});

  final Set<YouTubeMusicCategory> initial;

  @override
  State<SearchFiltersSheet> createState() => _SearchFiltersSheetState();
}

class _SearchFiltersSheetState extends State<SearchFiltersSheet> {
  late final _selected = Set.of(widget.initial);

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    return SafeArea(
      minimum: AppSpacing.edgeInsetsSm,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: CupertinoPopupSurface(
            isSurfacePainted: false,
            child: ColoredBox(
              color: CupertinoColors.systemGroupedBackground
                  .resolveFrom(context)
                  .withValues(alpha: 0.95),
              child: SingleChildScrollView(
                padding: AppSpacing.edgeInsetsMd,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Filters',
                              style: theme.textTheme.navTitleTextStyle.copyWith(
                                fontSize: 23,
                              ),
                            ),
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.pop(context),
                          child: Semantics(
                            label: 'Close filters',
                            child: const Icon(CupertinoIcons.xmark_circle_fill),
                          ),
                        ),
                      ],
                    ),
                    CupertinoListSection.insetGrouped(
                      margin: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      header: const Text('Result types'),
                      decoration: BoxDecoration(
                        color: CupertinoColors.secondarySystemGroupedBackground
                            .resolveFrom(context),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      children: [
                        for (final category in YouTubeMusicCategory.values)
                          Semantics(
                            selected: _selected.contains(category),
                            child: CupertinoListTile(
                              title: Text(category.label),
                              leading: Icon(switch (category) {
                                YouTubeMusicCategory.songs =>
                                  CupertinoIcons.music_note,
                                YouTubeMusicCategory.albums =>
                                  CupertinoIcons.square_stack,
                                YouTubeMusicCategory.artists =>
                                  CupertinoIcons.person_crop_circle,
                                YouTubeMusicCategory.playlists =>
                                  CupertinoIcons.music_note_list,
                              }, color: theme.primaryColor),
                              trailing: _selected.contains(category)
                                  ? Icon(
                                      CupertinoIcons.check_mark,
                                      color: theme.primaryColor,
                                    )
                                  : null,
                              onTap: () => setState(() {
                                if (!_selected.add(category)) {
                                  _selected.remove(category);
                                }
                              }),
                            ),
                          ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: CupertinoButton(
                            onPressed: _selected.isEmpty
                                ? null
                                : () => setState(_selected.clear),
                            child: const Text('Clear Filters'),
                          ),
                        ),
                        CupertinoButton.filled(
                          borderRadius: BorderRadius.circular(
                            AppRadii.circular,
                          ),
                          onPressed: () => Navigator.pop(context, _selected),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

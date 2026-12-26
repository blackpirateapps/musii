import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../cache/domain/entities/cache_entry.dart';

final _offlineDownloadsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(cacheRepositoryProvider).watchOfflineDownloads(),
);

class ManageDownloadsPage extends ConsumerStatefulWidget {
  const ManageDownloadsPage({super.key});

  @override
  ConsumerState<ManageDownloadsPage> createState() =>
      _ManageDownloadsPageState();
}

class _ManageDownloadsPageState extends ConsumerState<ManageDownloadsPage> {
  final _removing = <String>{};

  Future<void> _remove(OfflineDownload download) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Remove Download?'),
        content: Text(
          '“${download.title}” will be removed from offline storage.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _removing.add(download.trackId));
    final result = await ref
        .read(cacheRepositoryProvider)
        .unpinTrackOffline(download.trackId);
    if (!mounted) return;
    setState(() => _removing.remove(download.trackId));
    if (result.failureOrNull case final failure?) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Couldn’t Remove Download'),
          content: Text(failure.message),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(_offlineDownloadsProvider);
    final background = CupertinoColors.systemGroupedBackground.resolveFrom(
      context,
    );
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: background,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Manage Downloads'),
            backgroundColor: background,
          ),
          downloads.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator()),
            ),
            error: (_, _) => SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CupertinoButton(
                  onPressed: () => ref.invalidate(_offlineDownloadsProvider),
                  child: const Text('Retry Loading Downloads'),
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('No Downloaded Songs')),
                );
              }
              final bytes = items.fold<int>(0, (sum, item) => sum + item.bytes);
              return SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Text(
                        '${items.length} ${items.length == 1 ? 'song' : 'songs'} · ${_formatBytes(bytes)}',
                        style: TextStyle(color: secondary),
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ColoredBox(
                        color: CupertinoColors.secondarySystemGroupedBackground
                            .resolveFrom(context),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            20,
                            8,
                            8,
                            8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title),
                                    Text(
                                      [
                                        if (item.artist case final artist?
                                            when artist.isNotEmpty)
                                          artist,
                                        _formatBytes(item.bytes),
                                      ].join(' · '),
                                      style: TextStyle(
                                        color: secondary,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_removing.contains(item.trackId))
                                const SizedBox(
                                  width: 48,
                                  child: CupertinoActivityIndicator(),
                                )
                              else
                                Semantics(
                                  label: 'Remove download of ${item.title}',
                                  child: CupertinoButton(
                                    onPressed: () => _remove(item),
                                    minimumSize: const Size.square(48),
                                    padding: EdgeInsets.zero,
                                    child: Icon(
                                      CupertinoIcons.trash,
                                      color: CupertinoColors.destructiveRed
                                          .resolveFrom(context),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.paddingOf(context).bottom + 112,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  const kb = 1024;
  const mb = kb * 1024;
  const gb = mb * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} MB';
  if (bytes >= kb) return '${(bytes / kb).toStringAsFixed(1)} KB';
  return '$bytes B';
}

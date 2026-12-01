import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../google_drive/presentation/pages/drive_connect_page.dart';
import '../../../google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../providers/home_feed_provider.dart';
import 'home_sections.dart';
import 'sync_progress_sheet.dart';

class DriveLibraryStatus extends ConsumerWidget {
  const DriveLibraryStatus({
    super.key,
    this.hasItems,
    this.minimumActionSize,
    this.showSetup = true,
  });

  final bool? hasItems;
  final Size? minimumActionSize;
  final bool showSetup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProgressProvider).value;
    if (sync?.isBusy == true || sync?.isResumable == true) {
      return HomeStatus(
        message: sync!.phase.displayMessage,
        minimumActionSize: minimumActionSize,
        action: 'View Sync',
        onPressed: () => showSyncProgressSheet(context),
        loading: sync.isBusy,
      );
    }
    if (!showSetup || hasItems == true) return const SizedBox.shrink();

    final user = ref.watch(currentUserProvider);
    final source = user.value != null
        ? ref.watch(savedMusicSourceProvider)
        : null;
    if (user.hasError) {
      return HomeStatus(
        message: 'Could not load Drive connection',
        minimumActionSize: minimumActionSize,
        action: 'Retry',
        onPressed: () => ref.invalidate(currentUserProvider),
      );
    }
    if (user.isLoading || (source?.isLoading == true && !source!.hasValue)) {
      return const HomeStatus(message: 'Checking Google Drive…', loading: true);
    }
    if (source?.hasError == true) {
      return HomeStatus(
        message: 'Could not load the music folder',
        minimumActionSize: minimumActionSize,
        action: 'Retry',
        onPressed: () => ref.invalidate(savedMusicSourceProvider),
      );
    }
    if (user.value == null) {
      return HomeStatus(
        message: 'Google Drive is disconnected',
        minimumActionSize: minimumActionSize,
        action: 'Connect Google Drive',
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(builder: (_) => const DriveConnectPage()),
        ),
      );
    }
    if (source?.value?.rootFolderId?.isNotEmpty != true) {
      return HomeStatus(
        message: 'Select a Drive folder for your music library.',
        minimumActionSize: minimumActionSize,
        action: 'Select Music Folder',
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(
            builder: (_) => const DriveFolderPickerPage(),
          ),
        ),
      );
    }
    final indexed =
        hasItems ??
        ref
            .watch(allTracksProvider('recent'))
            .value
            ?.any(HomeSource.drive.includes);
    if (indexed == false) {
      return const HomeStatus(message: 'No Music Indexed Yet');
    }
    return const SizedBox.shrink();
  }
}

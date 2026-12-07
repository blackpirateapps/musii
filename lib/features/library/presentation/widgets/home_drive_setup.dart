import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../google_drive/presentation/pages/drive_connect_page.dart';
import '../../../google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../providers/home_feed_provider.dart';
import 'drive_library_status.dart';
import 'home_sections.dart';
import 'home_surfaces.dart';
import 'sync_progress_sheet.dart';

class HomeDriveSetup extends ConsumerWidget {
  const HomeDriveSetup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(currentUserProvider);
    final sync = ref.watch(syncProgressProvider).value;
    if (sync?.isBusy == true || sync?.isResumable == true) {
      return HomeStatus(
        message: sync!.phase.displayMessage,
        action: 'View Sync',
        onPressed: () => showSyncProgressSheet(context),
      );
    }
    if (connection.isLoading) return const SizedBox.shrink();
    if (connection.hasError) return const DriveLibraryStatus();
    final icon = Icon(
      CupertinoIcons.cloud,
      size: 25,
      color: homeActionColor(context),
    );
    if (connection.value == null) {
      return HomeActionRow(
        icon: icon,
        title: 'Connect Google Drive',
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(builder: (_) => const DriveConnectPage()),
        ),
      );
    }

    final indexed = ref.watch(allTracksProvider('recent')).value;
    final folder = ref.watch(savedMusicSourceProvider);
    if (folder.hasError) return const DriveLibraryStatus();
    if (folder.isLoading ||
        indexed == null ||
        indexed.any(HomeSource.drive.includes)) {
      return const SizedBox.shrink();
    }
    final selected = folder.value?.rootFolderId?.isNotEmpty == true;
    return HomeActionRow(
      icon: icon,
      title: selected ? 'Sync Google Drive' : 'Select Music Folder',
      onPressed: () {
        if (selected) {
          showSyncProgressSheet(context);
          unawaited(
            ref.read(musicLibraryRepositoryProvider).syncFromSavedFolder(),
          );
        } else {
          Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => const DriveFolderPickerPage(),
            ),
          );
        }
      },
    );
  }
}

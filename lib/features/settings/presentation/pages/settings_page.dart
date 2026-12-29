import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showLicensePage;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_permission_service.dart';
import '../../../../core/services/url_launcher_service.dart';
import '../../../app_update/presentation/app_update_flow.dart';
import '../../../google_drive/presentation/pages/drive_connect_page.dart';
import '../../../google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../last_fm/presentation/pages/last_fm_settings_page.dart';
import '../../../last_fm/presentation/providers/last_fm_providers.dart';
import '../../../library/domain/entities/sync_progress.dart';
import '../../../library/presentation/widgets/sync_progress_sheet.dart';
import '../../../listenbrainz/presentation/listenbrainz_providers.dart';
import '../../../listenbrainz/presentation/listenbrainz_settings_page.dart';
import '../../../musii_profile/presentation/musii_avatar.dart';
import '../../../musii_profile/presentation/musii_profile_page.dart';
import '../../../musii_profile/presentation/musii_profile_providers.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../domain/entities/app_theme_mode.dart';
import 'manage_downloads_page.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _gapless = true;
  int _cacheLimitBytes = AppAudioConstants.defaultCacheSizeBytes;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = ref.read(settingsRepositoryProvider);
    final gapless = await settings.getGaplessPlayback();
    final limit = await settings.getCacheLimitBytes();
    final notifs =
        await NotificationPermissionService.isNotificationPermissionGranted();
    if (mounted) {
      setState(() {
        _gapless = gapless;
        _cacheLimitBytes = limit;
        _notificationsEnabled = notifs;
      });
    }
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _showCacheLimitPicker() async {
    const gib = 1024 * 1024 * 1024;
    const options = [
      AppAudioConstants.minCacheSizeBytes,
      gib,
      2 * gib,
      5 * gib,
      10 * gib,
      20 * gib,
      AppAudioConstants.maxCacheSizeBytes,
    ];
    final selected = await showCupertinoModalPopup<int>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: const Text('Automatic Cache Limit'),
        actions: [
          for (final bytes in options)
            CupertinoActionSheetAction(
              isDefaultAction: bytes == _cacheLimitBytes,
              onPressed: () => Navigator.pop(sheetContext, bytes),
              child: Text(_formatBytes(bytes)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final settings = ref.read(settingsRepositoryProvider);
    final cache = ref.read(cacheRepositoryProvider);
    await settings.setCacheLimitBytes(selected);
    if (mounted) setState(() => _cacheLimitBytes = selected);
    await cache.evictLruCache(targetSizeBytes: selected);
  }

  void _showClearCacheConfirm() {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Clear Audio Cache?'),
        content: const Text(
          'This will remove temporarily cached songs. Pinned offline tracks will be preserved.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Clear Cache'),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(cacheRepositoryProvider)
                  .clearCache(includePinned: false);
            },
          ),
        ],
      ),
    );
  }

  void _showThemeSelector(
    BuildContext context,
    WidgetRef ref,
    AppThemeMode currentMode,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Appearance Theme'),
        message: const Text('Choose how Musii looks on your device'),
        actions: [
          CupertinoActionSheetAction(
            isDefaultAction: currentMode == AppThemeMode.system,
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(themeModeProvider.notifier)
                  .setThemeMode(AppThemeMode.system);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (currentMode == AppThemeMode.system) ...[
                  const Icon(CupertinoIcons.checkmark_alt, size: 20),
                  const SizedBox(width: 8),
                ],
                const Text('Follow System'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            isDefaultAction: currentMode == AppThemeMode.dark,
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(themeModeProvider.notifier)
                  .setThemeMode(AppThemeMode.dark);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (currentMode == AppThemeMode.dark) ...[
                  const Icon(CupertinoIcons.checkmark_alt, size: 20),
                  const SizedBox(width: 8),
                ],
                const Text('Dark Mode'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            isDefaultAction: currentMode == AppThemeMode.light,
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(themeModeProvider.notifier)
                  .setThemeMode(AppThemeMode.light);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (currentMode == AppThemeMode.light) ...[
                  const Icon(CupertinoIcons.checkmark_alt, size: 20),
                  const SizedBox(width: 8),
                ],
                const Text('Light Mode'),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          child: const Text('Cancel'),
          onPressed: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cacheSize = ref.watch(cacheSizeProvider).value ?? 0;
    final lastFmAccount = ref.watch(lastFmAccountProvider).value;
    final listenBrainzAccount = ref.watch(listenBrainzAccountProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final hasJam = ref.watch(
      jamControllerProvider.select((jam) => jam != null),
    );
    final jamChatPreview = hasJam
        ? ref.watch(jamChatPreviewEnabledProvider).value
        : null;

    return _SettingsScaffold(
      title: 'Settings',
      sections: [
        _SettingsSection(
          title: 'Accounts',
          children: [
            const _MusiiProfileSettingsRow(),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.cloud_fill,
                CupertinoColors.systemBlue,
              ),
              title: const Text('Music Sources'),
              subtitle: const Text('Google Drive and YouTube Music'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const _MusicSourcesPage(),
                ),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: 'Playback',
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.play_circle_fill,
                CupertinoColors.systemPink,
              ),
              title: const Text('Gapless Playback'),
              trailing: CupertinoSwitch(
                value: _gapless,
                onChanged: (val) async {
                  setState(() => _gapless = val);
                  await ref
                      .read(settingsRepositoryProvider)
                      .setGaplessPlayback(val);
                },
              ),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.bell_fill,
                CupertinoColors.systemRed,
              ),
              title: const Text('Playback Notifications'),
              subtitle: const Text('Lock screen and media notification'),
              trailing: CupertinoSwitch(
                value: _notificationsEnabled,
                onChanged: (val) async {
                  if (val) {
                    final granted =
                        await NotificationPermissionService.requestNotificationPermissionIfNeeded();
                    if (!granted && mounted) {
                      await NotificationPermissionService.openSettings();
                    }
                  } else {
                    await NotificationPermissionService.openSettings();
                  }
                  final finalStatus =
                      await NotificationPermissionService.isNotificationPermissionGranted();
                  if (mounted) {
                    setState(() => _notificationsEnabled = finalStatus);
                  }
                },
              ),
            ),
          ],
        ),

        if (hasJam)
          _SettingsSection(
            title: 'Jam',
            children: [
              CupertinoListTile.notched(
                leading: const _SettingsIcon(
                  CupertinoIcons.chat_bubble_fill,
                  CupertinoColors.systemPink,
                ),
                title: const Text('Chat Previews'),
                subtitle: const Text('Show the latest message in Now Playing'),
                trailing: Semantics(
                  label: 'Chat Previews',
                  child: CupertinoSwitch(
                    value: jamChatPreview ?? true,
                    onChanged: jamChatPreview == null
                        ? null
                        : (enabled) async {
                            await ref
                                .read(settingsRepositoryProvider)
                                .setJamChatPreviewEnabled(enabled);
                          },
                  ),
                ),
              ),
            ],
          ),

        _SettingsSection(
          title: 'Lyrics',
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.quote_bubble_fill,
                CupertinoColors.systemPurple,
              ),
              title: const Text('Inline Synced Lyrics'),
              subtitle: const Text(
                'Show synchronized lyrics on the Now Playing screen',
              ),
              trailing: CupertinoSwitch(
                value: ref.watch(inlineLyricsEnabledProvider),
                onChanged: (val) async {
                  await ref
                      .read(inlineLyricsEnabledProvider.notifier)
                      .setEnabled(val);
                },
              ),
            ),
          ],
        ),

        _SettingsSection(
          title: 'Storage & Cache',
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.tray_fill,
                CupertinoColors.systemIndigo,
              ),
              title: const Text('Audio Storage Used'),
              trailing: Text(
                _formatBytes(cacheSize),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.slider_horizontal_3,
                CupertinoColors.systemBlue,
              ),
              title: const Text('Automatic Cache Limit'),
              onTap: _showCacheLimitPicker,
              trailing: Text(
                _formatBytes(_cacheLimitBytes),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.cloud_download,
                CupertinoColors.systemGreen,
              ),
              title: const Text('Manage Downloads'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const ManageDownloadsPage(),
                ),
              ),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.trash_fill,
                CupertinoColors.systemRed,
              ),
              title: const Text(
                'Clear Cached Audio',
                style: TextStyle(color: CupertinoColors.destructiveRed),
              ),
              onTap: _showClearCacheConfirm,
            ),
          ],
        ),

        _SettingsSection(
          title: 'Services',
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.headphones,
                CupertinoColors.systemOrange,
              ),
              title: const Text('ListenBrainz'),
              subtitle: Text(
                listenBrainzAccount == null
                    ? 'Listen submission & history'
                    : listenBrainzAccount.needsReconnect
                    ? 'Reconnect needed'
                    : 'Connected as @${listenBrainzAccount.username}',
              ),
              trailing: const CupertinoListTileChevron(),
              onTap: () {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (_) => const ListenBrainzSettingsPage(),
                  ),
                );
              },
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.waveform,
                CupertinoColors.systemRed,
              ),
              title: const Text('Last.fm'),
              subtitle: Text(
                lastFmAccount != null && lastFmAccount.isConnected
                    ? 'Connected as @${lastFmAccount.username}'
                    : (lastFmAccount != null && lastFmAccount.requiresReauth
                          ? 'Reconnect needed'
                          : 'Scrobbling & listening history'),
              ),
              trailing: const CupertinoListTileChevron(),
              onTap: () {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (_) => const LastFmSettingsPage(),
                  ),
                );
              },
            ),
          ],
        ),

        _SettingsSection(
          title: 'Appearance',
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.circle_lefthalf_fill,
                CupertinoColors.systemIndigo,
              ),
              title: const Text('Theme'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    themeMode.label,
                    style: TextStyle(
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    CupertinoIcons.chevron_forward,
                    size: 18,
                    color: CupertinoColors.systemGrey,
                  ),
                ],
              ),
              onTap: () => _showThemeSelector(context, ref, themeMode),
            ),
          ],
        ),

        _SettingsSection(
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.info_circle,
                CupertinoColors.systemGrey,
              ),
              title: const Text('About'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(builder: (_) => const _AboutPage()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MusiiProfileSettingsRow extends ConsumerWidget {
  const _MusiiProfileSettingsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(musiiAccountProvider);
    Widget tile() {
      final profile = account?.profile;
      return CupertinoListTile.notched(
        leadingSize: 36,
        leading: MusiiAvatar(
          displayName: profile?.displayName ?? '',
          profile: profile,
          image: profile?.hasAvatar == true
              ? account?.repository.avatarUri(profile!)
              : null,
          headers: account?.avatarHeaders ?? const {},
          size: 36,
        ),
        title: const Text('Musii Profile'),
        subtitle: Text(
          profile?.displayName ??
              (account?.restoring == true ? 'Loading profile' : 'Sign In'),
        ),
        trailing: const CupertinoListTileChevron(),
        onTap: () {
          final jam = ref.read(jamControllerProvider);
          Navigator.of(context, rootNavigator: true).push(
            CupertinoPageRoute<void>(
              builder: (_) => MusiiProfilePage(
                account: account,
                leaveJam: () async => await jam?.leave() ?? true,
                jamNotice: () => jam?.joined != true
                    ? null
                    : jam!.host
                    ? 'You are hosting a Jam. Continuing ends it for everyone.'
                    : 'Continuing leaves your active Jam.',
              ),
            ),
          );
        },
      );
    }

    return account == null
        ? tile()
        : ListenableBuilder(listenable: account, builder: (_, _) => tile());
  }
}

class _MusicSourcesPage extends ConsumerWidget {
  const _MusicSourcesPage();

  void _showDisconnectConfirm(BuildContext context, WidgetRef ref) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Disconnect Google Drive?'),
        content: const Text(
          'You will be signed out from Google Drive. Your local offline downloads and indexed library will remain intact.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Disconnect'),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authRepositoryProvider).signOut();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _triggerSync(
    BuildContext context,
    WidgetRef ref, {
    bool forceSync = false,
  }) async {
    final syncProgress =
        ref.read(syncProgressProvider).value ?? const SyncProgress();

    if (syncProgress.isBusy) {
      // Sync already running — just show the progress sheet
      showSyncProgressSheet(context);
      return;
    }

    final library = ref.read(musicLibraryRepositoryProvider);
    final savedSource = await ref.read(savedMusicSourceProvider.future);
    if (!context.mounted) return;
    final savedFolder =
        savedSource?.rootFolderId ??
        syncProgress.rootFolderId ??
        (await library.getLastSyncSession())?.rootFolderId;
    if (!context.mounted) return;

    if (ref.read(syncProgressProvider).value?.isBusy ?? false) {
      showSyncProgressSheet(context);
      return;
    }

    if (savedFolder == null) {
      Navigator.of(
        context,
      ).push(CupertinoPageRoute(builder: (_) => const DriveFolderPickerPage()));
      return;
    }

    showSyncProgressSheet(context);
    unawaited(library.syncFromSavedFolder(forceSync: forceSync));
  }

  void _triggerForceSync(BuildContext context, WidgetRef ref) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Force Full Re-sync?'),
        content: const Text(
          'This will re-process all audio files from Google Drive, '
          'including ones that haven\'t changed. This may take a while.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Force Re-sync'),
            onPressed: () {
              Navigator.pop(ctx);
              _triggerSync(context, ref, forceSync: true);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.value;
    final syncPhase = user == null
        ? SyncPhase.idle
        : ref.watch(
                syncProgressProvider.select(
                  (progress) => progress.value?.phase,
                ),
              ) ??
              SyncPhase.idle;
    final sync = SyncProgress(phase: syncPhase);

    return _SettingsScaffold(
      title: 'Music Sources',
      sections: [
        _SettingsSection(
          title: 'Google Drive',
          children: [
            if (user != null) ...[
              CupertinoListTile.notched(
                leading: const Icon(
                  CupertinoIcons.person_crop_circle_fill,
                  color: CupertinoColors.systemPink,
                  size: 28,
                ),
                title: Text(user.displayName ?? user.email),
                subtitle: Text(user.email),
                trailing: const Text(
                  'Connected',
                  style: TextStyle(
                    color: CupertinoColors.activeGreen,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              CupertinoListTile.notched(
                leading: const Icon(CupertinoIcons.folder, size: 24),
                title: const Text('Change Music Folder'),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => const DriveFolderPickerPage(),
                    ),
                  );
                },
              ),
              CupertinoListTile.notched(
                leading: const Icon(
                  CupertinoIcons.arrow_2_circlepath,
                  size: 24,
                ),
                title: Text(sync.syncActionLabel),
                subtitle: Text(
                  sync.isBusy
                      ? syncPhase.displayMessage
                      : 'Scan for new and changed tracks',
                ),
                trailing: sync.isBusy
                    ? const CupertinoActivityIndicator()
                    : null,
                onTap: () => _triggerSync(context, ref),
              ),
              CupertinoListTile.notched(
                leading: const Icon(
                  CupertinoIcons.arrow_counterclockwise,
                  size: 24,
                ),
                title: const Text('Force Full Re-sync'),
                subtitle: const Text('Re-process all files from scratch'),
                onTap: () => _triggerForceSync(context, ref),
              ),
              CupertinoListTile.notched(
                leading: const Icon(
                  CupertinoIcons.square_arrow_left,
                  color: CupertinoColors.destructiveRed,
                  size: 24,
                ),
                title: const Text(
                  'Disconnect Drive',
                  style: TextStyle(color: CupertinoColors.destructiveRed),
                ),
                onTap: () => _showDisconnectConfirm(context, ref),
              ),
            ] else ...[
              CupertinoListTile.notched(
                leading: const Icon(
                  CupertinoIcons.cloud,
                  color: CupertinoColors.systemPink,
                  size: 26,
                ),
                title: const Text('Connect Google Drive'),
                subtitle: const Text(
                  'Sign in to sync your cloud music library',
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => const DriveConnectPage(),
                    ),
                  );
                },
              ),
            ],
          ],
        ),

        const _SettingsSection(
          title: 'YouTube Music',
          children: [
            YouTubeMusicAccountTile(showStatus: true, manageAccount: true),
            YouTubeMusicHistoryTile(),
            YouTubeMusicLikesTile(),
          ],
        ),
      ],
    );
  }
}

class _AboutPage extends ConsumerWidget {
  const _AboutPage();

  Future<void> _openLink(BuildContext context, String url) async {
    final opened = await const DefaultUrlLauncherService().launch(
      Uri.parse(url),
    );
    if (opened || !context.mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Could not open link'),
        content: Text(url),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installedApp = ref.watch(installedAppProvider).value;
    final updates = ref.watch(appUpdateFlowProvider);
    return _SettingsScaffold(
      title: 'About',
      sections: [
        _SettingsSection(
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.music_note_2,
                CupertinoColors.systemPink,
                size: 44,
              ),
              leadingSize: 44,
              title: const Text('Musii'),
              subtitle: installedApp == null
                  ? null
                  : Text(
                      'Version ${installedApp.version} (${installedApp.buildNumber})',
                    ),
            ),
            if (updates != null)
              CupertinoListTile.notched(
                leading: const _SettingsIcon(
                  CupertinoIcons.arrow_down_circle,
                  CupertinoColors.systemBlue,
                ),
                title: const Text('Check for Updates'),
                trailing: const CupertinoListTileChevron(),
                onTap: () => updates.check(context),
              ),
          ],
        ),
        _SettingsSection(
          children: [
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.envelope,
                CupertinoColors.systemPurple,
              ),
              title: const Text('Contact'),
              subtitle: const Text('blackpiratex.com'),
              trailing: const Icon(CupertinoIcons.arrow_up_right, size: 16),
              onTap: () => _openLink(context, 'https://blackpiratex.com'),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.chevron_left_slash_chevron_right,
                CupertinoColors.systemIndigo,
              ),
              title: const Text('Source Code'),
              subtitle: const Text('blackpirateapps/musii'),
              trailing: const Icon(CupertinoIcons.arrow_up_right, size: 16),
              onTap: () => _openLink(
                context,
                'https://github.com/blackpirateapps/musii',
              ),
            ),
            CupertinoListTile.notched(
              leading: const _SettingsIcon(
                CupertinoIcons.doc_text,
                CupertinoColors.systemGrey,
              ),
              title: const Text('Open Source Licenses'),
              trailing: const CupertinoListTileChevron(),
              onTap: () =>
                  showLicensePage(context: context, applicationName: 'Musii'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsScaffold extends StatelessWidget {
  const _SettingsScaffold({required this.title, required this.sections});

  final String title;
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    final background = CupertinoColors.systemGroupedBackground.resolveFrom(
      context,
    );
    return CupertinoPageScaffold(
      backgroundColor: background,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            backgroundColor: background.withValues(alpha: 0.91),
            border: null,
          ),
          SliverList.list(
            children: [
              for (final section in sections)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: section,
                  ),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 112),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      backgroundColor: const Color(0x00000000),
      topMargin: 10,
      header: title == null
          ? null
          : Semantics(
              header: true,
              child: Text(
                title!,
                style: TextStyle(
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
      decoration: BoxDecoration(
        color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
          context,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      children: children,
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon(this.icon, this.color, {this.size = 28});

  final IconData icon;
  final CupertinoDynamicColor color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = color.resolveFrom(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(size * 0.29),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(icon, color: tint, size: size * 0.62),
      ),
    );
  }
}

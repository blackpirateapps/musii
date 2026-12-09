import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showLicensePage;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_permission_service.dart';
import '../../../app_update/presentation/app_update_flow.dart';
import '../../../google_drive/presentation/pages/drive_connect_page.dart';
import '../../../google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../../../last_fm/presentation/pages/last_fm_settings_page.dart';
import '../../../last_fm/presentation/providers/last_fm_providers.dart';
import '../../../library/domain/entities/sync_progress.dart';
import '../../../library/presentation/widgets/sync_progress_sheet.dart';
import '../../../listenbrainz/presentation/listenbrainz_providers.dart';
import '../../../listenbrainz/presentation/listenbrainz_settings_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../domain/entities/app_theme_mode.dart';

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

  void _showDisconnectConfirm() {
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
    final cacheSizeAsync = ref.watch(cacheSizeProvider);
    final cacheSize = cacheSizeAsync.value ?? 0;
    final lastFmAccount = ref.watch(lastFmAccountProvider).value;
    final listenBrainzAccount = ref.watch(listenBrainzAccountProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final updates = ref.watch(appUpdateFlowProvider);
    final installedApp = ref.watch(installedAppProvider).value;
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return CupertinoPageScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const CupertinoSliverNavigationBar(
            largeTitle: Text('Settings'),
            border: null,
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              // 1. Google Drive Account Section
              CupertinoListSection.insetGrouped(
                header: const Text('GOOGLE DRIVE'),
                children: [
                  if (user != null) ...[
                    CupertinoListTile(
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
                    CupertinoListTile(
                      leading: const Icon(CupertinoIcons.folder, size: 24),
                      title: const Text('Change Music Folder'),
                      trailing: const Icon(
                        CupertinoIcons.chevron_forward,
                        size: 18,
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          CupertinoPageRoute(
                            builder: (_) => const DriveFolderPickerPage(),
                          ),
                        );
                      },
                    ),
                    CupertinoListTile(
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
                    CupertinoListTile(
                      leading: const Icon(
                        CupertinoIcons.arrow_counterclockwise,
                        size: 24,
                      ),
                      title: const Text('Force Full Re-sync'),
                      subtitle: const Text('Re-process all files from scratch'),
                      onTap: () => _triggerForceSync(context, ref),
                    ),
                    CupertinoListTile(
                      leading: const Icon(
                        CupertinoIcons.square_arrow_left,
                        color: CupertinoColors.destructiveRed,
                        size: 24,
                      ),
                      title: const Text(
                        'Disconnect Drive',
                        style: TextStyle(color: CupertinoColors.destructiveRed),
                      ),
                      onTap: _showDisconnectConfirm,
                    ),
                  ] else ...[
                    CupertinoListTile(
                      leading: const Icon(
                        CupertinoIcons.cloud,
                        color: CupertinoColors.systemPink,
                        size: 26,
                      ),
                      title: const Text('Connect Google Drive'),
                      subtitle: const Text(
                        'Sign in to sync your cloud music library',
                      ),
                      trailing: const Icon(
                        CupertinoIcons.chevron_forward,
                        size: 18,
                      ),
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

              // 2. Playback Settings
              CupertinoListSection.insetGrouped(
                header: const Text('PLAYBACK'),
                children: [
                  CupertinoListTile(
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
                  CupertinoListTile(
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

              // 3. Lyrics Settings
              CupertinoListSection.insetGrouped(
                header: const Text('LYRICS'),
                children: [
                  CupertinoListTile(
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

              // 4. Storage & Cache
              CupertinoListSection.insetGrouped(
                header: const Text('STORAGE & CACHE'),
                children: [
                  CupertinoListTile(
                    title: const Text('Current Cache Usage'),
                    trailing: Text(
                      _formatBytes(cacheSize),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? CupertinoColors.systemGrey
                            : CupertinoColors.secondaryLabel,
                      ),
                    ),
                  ),
                  CupertinoListTile(
                    title: const Text('Automatic Cache Limit'),
                    onTap: _showCacheLimitPicker,
                    trailing: Text(
                      _formatBytes(_cacheLimitBytes),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? CupertinoColors.systemGrey
                            : CupertinoColors.secondaryLabel,
                      ),
                    ),
                  ),
                  CupertinoListTile(
                    title: const Text(
                      'Clear Cached Audio',
                      style: TextStyle(color: CupertinoColors.destructiveRed),
                    ),
                    onTap: _showClearCacheConfirm,
                  ),
                ],
              ),

              CupertinoListSection.insetGrouped(
                header: const Text('YOUTUBE MUSIC'),
                children: const [
                  YouTubeMusicAccountTile(
                    showStatus: true,
                    manageAccount: true,
                  ),
                  YouTubeMusicHistoryTile(),
                ],
              ),

              // 4. Services
              CupertinoListSection.insetGrouped(
                header: const Text('SERVICES'),
                children: [
                  CupertinoListTile(
                    title: const Text('ListenBrainz'),
                    subtitle: Text(
                      listenBrainzAccount == null
                          ? 'Listen submission & history'
                          : listenBrainzAccount.needsReconnect
                          ? 'Reconnect needed'
                          : 'Connected as @${listenBrainzAccount.username}',
                    ),
                    trailing: const Icon(
                      CupertinoIcons.chevron_forward,
                      size: 18,
                      color: CupertinoColors.systemGrey,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute(
                          builder: (_) => const ListenBrainzSettingsPage(),
                        ),
                      );
                    },
                  ),
                  CupertinoListTile(
                    title: const Text('Last.fm'),
                    subtitle: Text(
                      lastFmAccount != null && lastFmAccount.isConnected
                          ? 'Connected as @${lastFmAccount.username}'
                          : (lastFmAccount != null &&
                                    lastFmAccount.requiresReauth
                                ? 'Reconnect needed'
                                : 'Scrobbling & listening history'),
                    ),
                    trailing: const Icon(
                      CupertinoIcons.chevron_forward,
                      size: 18,
                      color: CupertinoColors.systemGrey,
                    ),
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

              // 5. Appearance
              CupertinoListSection.insetGrouped(
                header: const Text('APPEARANCE'),
                children: [
                  CupertinoListTile(
                    title: const Text('Theme'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          themeMode.label,
                          style: TextStyle(
                            color: isDark
                                ? CupertinoColors.systemGrey
                                : CupertinoColors.secondaryLabel,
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

              // 5. About
              CupertinoListSection.insetGrouped(
                header: const Text('ABOUT'),
                children: [
                  CupertinoListTile(
                    title: const Text('Musii'),
                    subtitle: const Text(
                      'Cupertino Personal Music Player for Android',
                    ),
                    trailing: installedApp == null
                        ? null
                        : Text(
                            'v${installedApp.version} (${installedApp.buildNumber})',
                            style: const TextStyle(
                              color: CupertinoColors.systemGrey,
                            ),
                          ),
                  ),
                  if (updates != null)
                    CupertinoListTile(
                      title: const Text('Check for Updates'),
                      onTap: () => updates.check(context),
                    ),
                  CupertinoListTile(
                    title: const Text('Open Source Licenses'),
                    trailing: const Icon(
                      CupertinoIcons.chevron_forward,
                      size: 18,
                    ),
                    onTap: () {
                      showLicensePage(context: context);
                    },
                  ),
                ],
              ),

              const SizedBox(height: 120),
            ]),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/providers.dart';
import '../../core/constants/app_constants.dart';
import '../../features/app_update/presentation/app_update_flow.dart';
import '../../features/google_drive/presentation/pages/drive_connect_page.dart';
import '../../features/google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../../features/jam/presentation/jam_providers.dart';
import '../../features/library/presentation/pages/album_detail_page.dart';
import '../../features/library/presentation/pages/artist_detail_page.dart';
import '../../features/library/presentation/pages/home_page.dart';
import '../../features/library/presentation/pages/library_page.dart';
import '../../features/library/presentation/pages/library_collection_page.dart';
import '../../features/library/presentation/pages/library_landing_page.dart';
import '../../features/library/presentation/providers/home_feed_provider.dart';
import '../../features/playback/presentation/pages/now_playing_page.dart';
import '../../features/playback/presentation/widgets/mini_player.dart';
import '../../features/playlists/presentation/pages/playlist_detail_page.dart';
import '../../features/search/presentation/pages/search_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/youtube_music/presentation/youtube_music_link_page.dart';
import '../../features/last_fm/presentation/pages/last_fm_settings_page.dart';
import '../../features/last_fm/presentation/pages/pending_scrobbles_page.dart';
import '../../features/last_fm/presentation/pages/scrobble_history_page.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

HomeSource _librarySource(GoRouterState state) => HomeSource.values.firstWhere(
  (source) => source.name == state.uri.queryParameters['source'],
  orElse: () => HomeSource.all,
);

LibraryAlbumView _libraryAlbumView(GoRouterState state) =>
    LibraryAlbumView.values.firstWhere(
      (view) => view.name == state.uri.queryParameters['view'],
      orElse: () => LibraryAlbumView.collection,
    );

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/home',
  routes: [
    // Top-level modal for Now Playing
    GoRoute(
      path: '/now-playing',
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (context, state) =>
          const CupertinoPage(fullscreenDialog: true, child: NowPlayingPage()),
    ),

    GoRoute(
      path: '/song/:videoId',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => YouTubeMusicLinkPage.shared(
        videoId: state.pathParameters['videoId']!,
      ),
    ),

    // Stateful Nested Shell for 4 primary tabs
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return RootNavigationShell(navigationShell: navigationShell);
      },
      branches: [
        // Branch 0: Home
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),

        // Branch 1: Library with subroutes
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryLandingPage(),
              routes: [
                GoRoute(
                  path: 'songs',
                  builder: (context, state) => LibraryCollectionPage.songs(
                    initialSource: _librarySource(state),
                  ),
                ),
                GoRoute(
                  path: 'favorites',
                  builder: (context, state) => LibraryCollectionPage.favorites(
                    initialSource: _librarySource(state),
                  ),
                ),
                GoRoute(
                  path: 'downloads',
                  builder: (context, state) => LibraryCollectionPage.downloads(
                    initialSource: _librarySource(state),
                  ),
                ),
                GoRoute(
                  path: 'albums',
                  builder: (context, state) => LibraryCollectionPage.albums(
                    initialSource: _librarySource(state),
                    albumView: _libraryAlbumView(state),
                  ),
                ),
                GoRoute(
                  path: 'artists',
                  builder: (context, state) => LibraryPage(
                    initialCategory: LibraryCategory.artists,
                    scopedSource: _librarySource(state),
                  ),
                ),
                GoRoute(
                  path: 'playlists',
                  builder: (context, state) => LibraryPage(
                    initialCategory: LibraryCategory.playlists,
                    scopedSource: _librarySource(state),
                    drivePlaylistsOnly:
                        _librarySource(state) == HomeSource.drive,
                  ),
                ),
                GoRoute(
                  path: 'album/:id',
                  builder: (context, state) =>
                      AlbumDetailPage(albumId: state.pathParameters['id']!),
                ),
                GoRoute(
                  path: 'artist/:id',
                  builder: (context, state) =>
                      ArtistDetailPage(artistId: state.pathParameters['id']!),
                ),
                GoRoute(
                  path: 'playlist/:id',
                  builder: (context, state) => PlaylistDetailPage(
                    playlistId: state.pathParameters['id']!,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Branch 2: Search
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => const SearchPage(),
            ),
          ],
        ),

        // Branch 3: Settings with Drive subroutes
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage(),
              routes: [
                GoRoute(
                  path: 'drive-setup',
                  builder: (context, state) => const DriveConnectPage(),
                ),
                GoRoute(
                  path: 'drive-folder-picker',
                  builder: (context, state) => const DriveFolderPickerPage(),
                ),
                GoRoute(
                  path: 'lastfm',
                  builder: (context, state) => const LastFmSettingsPage(),
                  routes: [
                    GoRoute(
                      path: 'pending',
                      builder: (context, state) => const PendingScrobblesPage(),
                    ),
                    GoRoute(
                      path: 'history',
                      builder: (context, state) => const ScrobbleHistoryPage(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

class RootNavigationShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const RootNavigationShell({super.key, required this.navigationShell});

  @override
  ConsumerState<RootNavigationShell> createState() =>
      _RootNavigationShellState();
}

class _RootNavigationShellState extends ConsumerState<RootNavigationShell> {
  bool _confirmingExit = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final updates = ref.read(appUpdateFlowProvider);
      if (updates != null) {
        unawaited(updates.check(context, automatic: true));
      }
    });
  }

  Future<void> _handleBack() async {
    if (widget.navigationShell.currentIndex != 0) {
      widget.navigationShell.goBranch(0, initialLocation: true);
      return;
    }
    if (_confirmingExit) return;
    _confirmingExit = true;
    try {
      final exit = await showCupertinoDialog<bool>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Exit Musii?'),
          content: const Text('Are you sure you want to exit the app?'),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Exit'),
            ),
          ],
        ),
      );
      if (exit == true && mounted) await SystemNavigator.pop();
    } finally {
      _confirmingExit = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasActiveTrack = ref.watch(
      playerStateProvider.select((s) => s.value?.currentTrack != null),
    );
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleBack());
      },
      child: CupertinoPageScaffold(
        child: CustomMultiChildLayout(
          delegate: _DockLayout(
            reserveDock: switch (widget.navigationShell.currentIndex) {
              1 || 2 => true,
              _ => false,
            },
          ),
          children: [
            LayoutId(id: _ShellSlot.content, child: widget.navigationShell),
            LayoutId(
              id: _ShellSlot.dock,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _JamCatalogNotice(),
                  if (hasActiveTrack) const MiniPlayer(),
                  CupertinoTabBar(
                    height: AppLayout.tabBarHeight,
                    currentIndex: widget.navigationShell.currentIndex,
                    activeColor: CupertinoColors.systemPink,
                    inactiveColor: CupertinoColors.systemGrey,
                    iconSize: 24.0,
                    backgroundColor: isDark
                        ? const Color(0xE5121318)
                        : const Color(0xE5F8F8F8),
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? const Color(0x1FFFFFFF)
                            : const Color(0x1F000000),
                        width: 0.5,
                      ),
                    ),
                    onTap: (index) {
                      widget.navigationShell.goBranch(
                        index,
                        initialLocation:
                            index == widget.navigationShell.currentIndex,
                      );
                    },
                    items: const [
                      BottomNavigationBarItem(
                        icon: Padding(
                          padding: EdgeInsets.only(bottom: 2.0),
                          child: Icon(CupertinoIcons.house_fill),
                        ),
                        label: 'Home',
                      ),
                      BottomNavigationBarItem(
                        icon: Padding(
                          padding: EdgeInsets.only(bottom: 2.0),
                          child: Icon(CupertinoIcons.music_albums_fill),
                        ),
                        label: 'Library',
                      ),
                      BottomNavigationBarItem(
                        icon: Padding(
                          padding: EdgeInsets.only(bottom: 2.0),
                          child: Icon(CupertinoIcons.search),
                        ),
                        label: 'Search',
                      ),
                      BottomNavigationBarItem(
                        icon: Padding(
                          padding: EdgeInsets.only(bottom: 2.0),
                          child: Icon(CupertinoIcons.gear_solid),
                        ),
                        label: 'Settings',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JamCatalogNotice extends ConsumerWidget {
  const _JamCatalogNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (feedback, skipped) = ref.watch(
      jamPlaybackFeedbackProvider.select(
        (value) => (value.value?.catalog, value.value?.skippedCollectionSongs),
      ),
    );
    if (feedback == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: CupertinoColors.separator.resolveFrom(context),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(feedback.text, textAlign: TextAlign.center),
              ),
              if (skipped != null)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => _showSkipped(context, skipped),
                  child: const Text('View skipped songs'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSkipped(BuildContext context, List<String> titles) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Songs skipped'),
        content: Text(titles.join('\n')),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

enum _ShellSlot { content, dock }

// Library and Search scroll in the space left by the measured dock. Other branches
// manage their own scroll padding under the existing overlay.
class _DockLayout extends MultiChildLayoutDelegate {
  _DockLayout({required this.reserveDock});

  final bool reserveDock;

  @override
  void performLayout(Size size) {
    final dock = layoutChild(
      _ShellSlot.dock,
      BoxConstraints.tightFor(width: size.width)
          .copyWith(maxHeight: size.height),
    );
    final dockTop = size.height - dock.height;
    layoutChild(
      _ShellSlot.content,
      BoxConstraints.tight(
        Size(size.width, reserveDock ? dockTop : size.height),
      ),
    );
    positionChild(_ShellSlot.content, Offset.zero);
    positionChild(_ShellSlot.dock, Offset(0, dockTop));
  }

  @override
  bool shouldRelayout(_DockLayout oldDelegate) =>
      reserveDock != oldDelegate.reserveDock;
}

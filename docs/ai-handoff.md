# Musii — AI Engineering Handoff Document

> **Document Version**: 1.33.0
> **Target Audience**: Incoming AI Coding Assistants & Human Software Engineers  
> **Last Verified**: 2026-12-29 on permanent Musii accounts
> **App Identifier**: `com.blackpirateapps.musii`  
> **Verification**: See [Permanent Musii accounts](#permanent-musii-accounts) for the latest checks and [Android app updates](#16-android-app-updates) for the updater device procedure.

---

## 1. Executive Summary & Strict Operational Rules

Musii is a Cupertino-styled Android music player with Google Drive and YouTube Music sources. Drive uses Google OAuth, indexes selected folders in Drift, and supports offline downloads. YouTube Music offers public discovery, streaming, and offline downloads, with personalized Home, Library, and Mixes for You after sign-in. Both sources use the same queue, Android media session, Now Playing screen, and Last.fm coordinator. Start with the [YouTube Music subsystem](#12-youtube-music-subsystem) for source-specific work and the [verification guide](testing.md) for regression coverage.

### ⚠️ Strict Operational Rules for AI Assistants
1. **DO NOT BUILD APK LOCALLY**:
   - **Rule**: Never run `flutter build apk` or local Gradle build tasks in this development environment.
   - **Rationale**: Local Android SDK/Gradle dependencies and memory constraints are reserved for development and testing. GitHub Actions handles APK compilation and signing in `build-apk.yml` and publishes signed APKs through `release-apk.yml`.
2. **Standard Workflow Protocol**:
   - Verify all Dart code with `flutter analyze` (enforce 0 issues).
   - Run the automated test suite with `flutter test` (must maintain 100% passing).
   - Update `docs/ai-handoff.md` with any architectural, database, or UI changes.
   - Commit changes with clear, descriptive commit messages and push to the remote git branch.

---

## 2. Architecture & Design Patterns

### Architectural Style: Clean Architecture & Domain-Driven Design (DDD)
The codebase strictly adheres to standard four-layer Clean Architecture:
1. **Core (`lib/core/`)**:
   - `result/result.dart`: Sealed `Result<S, F>` functional type (`Success`, `Failure`, `fold`, `map`). Never throw raw exceptions from repository layers.
   - `error/failures.dart`: Sealed `AppFailure` hierarchy (`AuthenticationFailure`, `DriveApiFailure`, `CacheFailure`, `DatabaseFailure`, `LastFmAuthenticationFailure`, `LastFmNetworkFailure`, `LastFmApiFailure`, `LastFmRateLimitFailure`, `LastFmConfigurationFailure`, etc.).
   - `logging/app_logger.dart`: Structured categorical logging with OAuth token, API secret, session key, and signature redaction.
   - `constants/app_constants.dart`: Design tokens (`AppRadii`, `AppSpacing`, `AppAudioConstants`, `AppGreeting`).
   - `filesystem/app_file_system.dart`: Centralized cache directory management, `.partial` file staging, and atomic commits.
   - `storage/secure_credential_store.dart`: Abstract `SecureCredentialStore` with hardware-backed Android Keystore (`FlutterSecureStorage`) and in-memory test store.
   - `database/`: Drift SQLite setup with schema v19, linked YouTube Music playlists, provider-scoped album favourites, ListenBrainz storage, local YouTube Music collections, and downloaded collection membership.
2. **Domain (`lib/features/*/domain/`)**:
   - Pure Dart entities (`Track`, `Album`, `Artist`, `Genre`, `Playlist`, `CacheEntry`, `PlayerStateSnapshot`, `TrackLyrics`, `LyricLine`, `LyricWord`, `LyricSource`, `SyncProgress`, `SyncPhase`, `SyncCancellationToken`).
   - Repository interfaces declaring business contracts (`MusicLibraryRepository`, `GoogleDriveRepository`, `CacheRepository`, `PlaybackRepository`, `LyricsRepository`, `PlaylistRepository`, etc.).
   - Domain services (`MetadataNormalizationService`, `LrcParser`).
3. **Data (`lib/features/*/data/`)**:
   - Concrete repository implementations (`GoogleDriveRepositoryImpl`, `MusicLibraryRepositoryImpl`, `CacheRepositoryImpl`, `PlaybackRepositoryImpl`, `LyricsRepositoryImpl`, `PlaylistRepositoryImpl`, etc.).
   - Network calls via `googleapis` and `http`.
   - SQLite queries via `drift`.
   - Audio decoding via `just_audio` and `audio_service`.
4. **Presentation (`lib/features/*/presentation/`)**:
   - iOS Cupertino design components tailored for Android (`CupertinoPageScaffold`, `CupertinoNavigationBar`, `CupertinoTabBar`, `CupertinoActionSheet`).
   - State management via `flutter_riverpod` (v3).
   - Navigation via `go_router` with persistent docked `MiniPlayer` above tabs.

---

## 3. Subsystems & Features

The [Now Playing and lyrics audit](now-playing-audit.md) tracks playback UI fixes and the Android performance baseline.

### Sleep timer

Now Playing opens a bottom-aligned Sleep Timer sheet with a live countdown for active timers, duration presets, and Start, Update, and Cancel actions. It uses the native Cupertino slide transition and supports swipe, outside tap, and the close button. The content scrolls on short screens and at larger text sizes.

**Finish current song** is on by default. When enabled, the audio handler lets the current queue entry finish and pauses before auto-advance or repeat. Skipping the final song also triggers the stop. Turning it off pauses at expiry. Playback that is already paused stays paused. The local timer belongs to the audio handler and clears when joining Jam.

Mobile and browser clients opt in with `sleepTimer: true` when they request a socket ticket. The Worker advertises `sleepTimerFinishesSong` when timed departures can wait for the final song and `sleepTimerFinishSongOptional` when a client can send `finishCurrentSong: false` to leave at expiry. Older compatible Workers keep the switch on. When waiting for the final song, the Durable Object uses the room playback anchor to follow the active entry to completion, including seeks and pauses. A guest's timer removes that member. A host's timer ends the room or promotes a connected guest at the same boundary. Handoff carries playback into the existing queue. If the guest is unavailable, the room ends. The promoted member's guest timer clears because their role changed.

Both rounds of the music library audit are resolved. The reports retain the original reproductions and record the fix for each of the 25 findings. [Round 1](music-library-audit.md) · [Round 2](music-library-audit-round-2.md)

The music library regressions cover Unicode identity repair on incremental sync, literal search and live search refresh, shared-account membership, resumed deletion checks, verified offline audio, and precise playlist entry removal. The audit reports contain the verification results for their respective revisions.

### 1. Home screen

- **All Music** is the default. Home stores the selected source in Drift's existing settings table and defaults to All Music if the setting is missing or invalid. The indexed tab shell keeps the vertical scroll position across tabs and detail pages. Changing sources scrolls Home to the top. The pinned **Home** title and account button stay reachable while scrolling. The account sheet manages both connections, and Home clears the tab bar, MiniPlayer, and gesture inset.
- Android Back dismisses the current dialog or detail first. At the root of a tab it returns to Home, where Back opens the exit confirmation.
- All Music and YouTube Music show public discovery regardless of sign-in. Home lays out eligible **Continue Listening**, **Recently Played**, and **Mixes for You** above discovery. All Music also includes populated Drive shelves. YouTube Music provides **Your Library** for an active account. Setup links appear at the bottom after the corresponding account restore resolves. The Google Drive view shows local Drive data and folder/sync actions. It can still read retained items while disconnected. Drive's silent restore runs alongside discovery after bootstrap restores the solo queue.
- SQLite supplies the latest history row per canonical track ID, ordered by playback time and history row ID, both descending. Home filters by provider ID. Historical resume passes the saved position to playback. The current track uses pause or resume on the shared player and retains the queue. The full playback surfaces own seeking. In a Jam the shared audio handler routes catalog taps to room play or enqueue according to guest permissions and preserves the saved solo queue.
- The public discovery provider caches independent anonymous **Charts**, **Explore**, and **Home** responses in memory per device region. The Android bridge sends the device country as the browse region and the Charts country selector. Each shelf uses the first source with matching typed items in that priority order, preserves provider ordering, and deduplicates by video ID or browse ID. Only Charts rows with provider-supplied ranks show a rank. Public Charts can return unranked artists and chart playlists without individual top songs or albums. Home fills those categories from Explore or Home when those feeds supply them and uses discovery labels for general recommendations. Missing categories collapse. A refresh keeps the last successful data, and retry can target a failed feed. **See All** opens the same category and region with the available shelf or feed continuations. Home uses supplied artwork and metadata, with missing album credits resolved by the existing playback path when a track is selected.
- **Top Artists** and **Featured Artists** open an adaptive grid with circular portraits, a collapsible title, and the provider's ordering and continuations.
- **Albums to Explore** and **Top Albums** use a cover-art grid with release titles and available credits. The detail page preserves the Home shelf's source and region across pagination.
- **Trending Playlists** and **Featured Playlists** show grouped rows with playlist artwork and available credits. Tapping a row opens the existing playlist detail and playback controls.
- **Mixes for You** previews up to four distinct playlists in compact tiles. The preview follows up to three continuation pages when the initial page is sparse. **See All** opens an adaptive artwork grid with a collapsible Cupertino title and continues from the Home feed's loaded position. Private mixes are scoped to a verified account instance. Sign-out or account replacement drops the former account's results. Authentication rejection switches to reconnect, while a network failure keeps any available mixes and offers retry.
- **Trending Community Playlists** reads the active account's YouTube Music Home and appears in All Music and YouTube Music when the provider returns that shelf. The bridge looks through up to four Home pages and requests English shelf labels for consistent identification while sending the device region. **See All** opens the account-scoped group and uses any continuation attached to the community shelf. Pull to refresh reloads the signed-in shelf. Signing out or replacing the account clears the previous account's results. [YouTube Music Home shelf announcement](https://support.google.com/youtubemusic/thread/224440194/youtube-music-%E2%80%93-new-features-highlights-june-2023?hl=en)
- **Musii Jam** sits below the source pills in every view. **Start a Jam**, **Join a Jam**, and **Open Jam** use the app-scoped controller and the same modal as Now Playing and incoming invites. The controller can start an empty room or cue the current eligible YouTube Music track. The card reflects membership and connection changes and returns to its idle actions after departure. Builds with a configured Jam URL enable room actions. [Home page](../lib/features/library/presentation/pages/home_page.dart) · [Public discovery](../lib/features/library/presentation/widgets/home_discovery.dart) · [Shared Jam sheet](../lib/features/jam/presentation/jam_sheet.dart)

The live anonymous catalog check in India and the US returned artists and playlists from Charts, songs and albums from Explore, and playlists from public Home. Chart songs and albums were absent in those responses, so the app uses **Songs to Explore** and **Albums to Explore** for those shelves. A native fixture verified explicit ranks and continuations when the provider supplies them.

Android device checks still include screenshots of a fresh install at the top and scrolled, signed-in Home in light and dark mode, live account restoration, and TalkBack with large text and gesture navigation. Use Android and the browser client together to verify empty, YouTube-seeded, and Drive-current room starts, pasted and App Link invites, reconnect, and solo queue restoration after leaving.

#### Artist detail

- The [shared artist layout](../lib/features/library/presentation/widgets/artist_detail_view.dart) serves both the local artist route and YouTube Music. Play and Shuffle use the available queue. Track menus, source navigation, the mini-player, and the tab dock continue to use their existing app integrations.
- The [local page](../lib/features/library/presentation/pages/artist_detail_page.dart) previews three songs ordered by Musii playback history, with title order breaking ties. See All opens the complete queue. Artist albums, guest releases, and playlists containing tracks by that artist update from the library.
- [YouTube Music artist pages](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart) keep the provider’s sections and continuation controls. The header shows global ListenBrainz listens when the artist has an unambiguous MusicBrainz match and ListenBrainz returns a count.

### 2. Now Playing Experience (Visual Authority)

Located in `lib/features/playback/presentation/pages/now_playing_page.dart`:
- **Cupertino Top Bar**: Features a centered "Now Playing" title, left dismiss chevron (`chevron_down`), and right top queue access button (`text_badge_plus`), perfectly matching the Now Playing visual authority screenshot.
- **Vertical gestures** dismiss Now Playing or open the queue when the content fits. Pulling down updates a transform through one controller listener. On compact screens, vertical scrolling keeps the controls reachable.
- **Artwork backdrop** uses a shared 256-pixel decode for the player and lyrics panel and filters the image layer. The foreground cover keeps its own decode size.
- **Proportional Artwork Presentation**: Floating artwork sized responsively (`min(width * 0.64, height * 0.33)`) with rounded corners (22px) and subtle drop shadow.
- **Left-Aligned Track Metadata**: Song title, artist name, and album name with Cupertino typography and ellipsis truncation.
- **Technical Pill Badge**: Displays exact audio format and bitrate (e.g., `FLAC · 706 kbps`, `MP3 · 320 kbps`) in a translucent rounded pill container with adaptive background contrast (`isDarkBackground`).
- **More Actions Button**: Circular translucent Cupertino button (`...`) opening a contextual action sheet (Album, Artist, Lyrics, Share, Favorite, Download).
- Now Playing opens More, Lyrics, Jam, and Playing Next with the same native Cupertino sheet transition as Sleep Timer. The playback sheets keep their bottom-aligned layouts, scroll behavior, and tap-outside dismissal.
- During a Jam, a banner under the Now Playing header previews the newest confirmed room message when another participant sent it. An own message clears the banner until someone else sends a newer one. Tap the banner to open Room chat. Swipe it away or tap its close button to dismiss that message for the current membership, including across reconnects. The first dismissal shows where to turn previews off in **Settings → Jam → Chat Previews**. Musii stores the switch and whether the tip has appeared in the existing app settings table. [Jam chat preview](../lib/features/jam/presentation/jam_chat_preview.dart)
- **Apple Music-Style Scrubber**: Custom Material `SliderTheme` + `Slider` with thin 4px track, small 6px thumb radius, white active track, and semi-transparent gray inactive track. Uses selective Material import (`show Slider, SliderTheme, SliderThemeData, ...`).
- **5-Control Playback Cluster**:
  - Shuffle toggle with active highlight.
  - Previous track (skip-style `backward_end_fill` icon) / restart track (threshold > 3s).
  - Prominent 74px translucent circular Play/Pause button.
  - Next track button (skip-style `forward_end_fill` icon).
  - Repeat mode toggle (off, all, one).
- **Bottom Action Bar** (border-outlined circular buttons with translucent fill):
  - Heart icon for instant favorites toggling.
  - Lyrics icon (`quote_bubble`) opening synchronized `LyricsSheet`.
  - Queue icon (`text_badge_plus`) opening the dynamic playback queue sheet.

#### ListenBrainz history

- The [playback coordinator](../lib/features/listenbrainz/data/listenbrainz_playback_coordinator.dart) counts elapsed playback and retains the last known track duration. When a stream finishes without a duration, the final media position supplies the track length for the eligibility check.
- The [ListenBrainz repository](../lib/features/listenbrainz/data/listenbrainz_repository.dart) persists eligible listens before sending them. Failed requests retry with backoff, and connectivity events prompt an early retry.

### 3. Docked Mini-Player Integration
Located in `lib/features/playback/presentation/widgets/mini_player.dart`:
- Floating translucent card with horizontal insets (14px) and rounded corners (16px) docked right above bottom tabs.
- Features small album artwork (44px, radius 10px), title, artist, play/pause toggle, and next track button.
- Subtle 2px bottom progress bar indicator tracking playback position in real-time.
- Tapping opens the fullscreen Now Playing modal.

### 4. Lyrics Engine & Synchronization (Word-Level & Line-Level Upgraded)
Located in `lib/features/lyrics/`:
- **Parser (`LrcParser`)**:
  - Millisecond precision (`[mm:ss.xxx]` and `<mm:ss.xxx>`) and centisecond precision (`[mm:ss.xx]` and `<mm:ss.xx>`).
  - **`v1:<timestamp>word` Format Parsing**: Recognizes `v1:` prefixes and word-level angle bracket timestamps (`<00:18.812>Look <00:19.063>in...`), reconstructing clean human-readable line text without raw markup.
  - Retains punctuation, apostrophes (`I'm`, `Don't`), and whitespace naturally.
  - Offset tag parsing (`[offset:+/-ms]`).
  - Multi-timestamps on a single line (e.g., `[00:10.00][00:20.00] Chorus line`).
  - Strict range validation and graceful fallback for malformed or out-of-order tokens without runtime exceptions.
  - Plain text fallback for unsynchronized lyrics.
- **Deterministic Lyric Priority**:
  1. `LyricSource.embeddedSynced` (ID3 SYLT/SLT/synced tags)
  2. `LyricSource.embeddedPlain` (ID3 USLT/plain lyrics)
  3. `LyricSource.sidecarLrc` (Discovered `.lrc` sidecar file with matching base name)
  4. `LyricSource.none`
- **Database Schema**:
  - `Lyrics` table (`@DataClassName('LyricRow')`) with track foreign key.
  - `LyricLines` table (`@DataClassName('LyricLineRow')`) with millisecond timestamp and sequential index.
  - `LyricWords` table (`@DataClassName('LyricWordRow')`) with `lineId`, `wordIndex`, `startMs`, `endMs`, and index `idx_lyric_words_line`.
- **Domain Synchronization (`TrackLyrics`, `LyricLine`, `LyricWord`)**:
  - `TrackLyrics.findActiveIndex(Duration position)` / `calculateActiveIndex(lines, position)`: Canonical line-level active index derivation.
  - `LyricLine.findActiveWordIndex(Duration position)`: Returns the active word index for word-synced lines.
  - `LyricWord.progressAt(Duration position)`: Computes normalized `[0.0, 1.0]` progress for in-place highlighting.
- **Word-Level Highlight Renderer (`WordSyncedLyricText`, `LyricLineWidget`)**:
  - **Word-level sweep** uses a bounded ticker on an active row when playback is advancing. Paused and buffering states use the reported audio position directly. A partially revealed word keeps the feathered mask.
  - **Subtle Luminescence & Contrast Accent**: Active words sung in real-time gain an ethereal glow shadow (`blurRadius: 8.0`) that settles into crisp solid white upon completion.
  - **Simulated Line-Wide Sweep for Standard LRC**: Standard LRC lines without word timestamps render a continuous 14px feathered horizontal light sweep across their estimated duration, keeping non-word-synced lyrics dynamic and fluid.
  - **Repaint boundaries** isolate active row paint from the rest of the sheet.
- **Cupertino Lyrics Sheet (`LyricsSheet`)**:
  - Now Playing follows the live track. A library preview stays on the selected track and uses playback controls when that track is current.
  - The lyrics sheet and Now Playing resolve the same source for the current queue item. Choosing another source updates both, and moving to another queue item resets the choice to Automatic. Previews of other tracks keep their own selection.
  - The lazy timed list anchors directly at off-screen rows and aligns their measured center near 45% of the viewport. Adjacent lines can animate. Seeks and dense updates can jump directly.
  - Manual scrolling pauses auto-follow. **Current line** restores following without seeking. Tapping a timed line seeks when its track is playing.

### 5. Google Drive integration and sync

The [audit and remediation record](google-drive-sync-audit.md) links each pre-fix symptom to its regression coverage.

- **Drive listings.** The folder picker follows every page, includes shared-drive roots, and resolves accessible folder shortcuts. Recursive discovery handles supported audio shortcuts using target metadata and avoids cycles by target folder ID. Any incomplete Drive listing or repeated page token fails the run before local removals.
- **Folder checkpoints.** A folder enters the visited set after all its pages succeed. Its discovered files, child-to-parent links, and remaining folder queue commit together in SQLite. A stop or failure within a folder discards that folder’s partial listing. Startup recovery continues at the first unfinished folder. Resume reuses completed discovery for metadata work. If a resumed run would remove tracks, it checks a fresh Drive listing before deleting local data.
- **Saved roots and account changes.** Roots and runs are scoped to the active Google account. Schema v12 records membership for each account that indexes a shared file and preserves local relationships until the last membership is removed. Signing out keeps indexed music and offline files available. Sign-out and account changes cancel an active run. Startup only attempts recovery with a restored Google sign-in.
- **Stop and force resume.** Drive list and media requests use an abort trigger. Each track transaction commits its checkpoint and preserves its original outcome on resume. Schema v11 persists Force Full Re-sync mode, so resume still processes the remaining tracks in force mode. Cancellation before reconciliation completes rolls back local removals.
- **Incremental metadata.** Unchanged audio reuses local metadata. A changed checksum, newer remote timestamp, or difference between known sizes refreshes audio metadata. Missing core metadata triggers repair. Discovery deduplicates by file ID and writes unchanged status in bounded SQLite batches.
- **Lyrics and artwork.** Sidecar fingerprints are tracked separately from audio. Editing or removing a matching LRC updates the stored lyrics without an audio download when the audio is unchanged. Embedded lyrics take priority. Sidecar downloads occur before the track transaction and remain retryable on failure. Album artwork prefers embedded bytes, then the matching folder cover. Folder parent links survive resume and cover files are refreshed by Drive fingerprint or force sync.
- **Failures and reconciliation.** A run with any unresolved track or media failure remains resumable and keeps the previous last-sync timestamp. Remote removals occur after complete discovery and successful processing. Track deletion and related lyrics, favorites, playlist memberships, queue entries, history, and aggregate updates share a transaction. Changed pinned tracks are refreshed from the downloaded audio. Unreferenced audio files are cleaned after sync and during cache maintenance.
- **Progress.** Subscribers receive the current state with their live subscription already attached. Progress counts unique audio IDs. A new or resumed run clears old failure text. The sheet offers Resume Sync for stopped and retryable failures.
- **Progress shortcuts.** The sync actions in Settings → Music Sources and the Home account sheet follow the active Drive sync phase. Tapping either action during a run opens the same live statistics sheet.
- **Schema v11 upgrade.** The migration adds force mode, sidecar and artwork fingerprints, and embedded-artwork paths. Legacy unfinished discovery snapshots are reset because their folder checkpoints may be incomplete. A legacy source with a matching saved account email can retain its root. A source saved under the old generic account label keeps its indexed music and offline audio, and the active account selects a folder before syncing. A successful scan claims the legacy tracks it verifies on Drive.

### 6. Android Media Notifications & Lock Screen Playback Controls
Located in `lib/app/bootstrap/bootstrap.dart`, `lib/core/services/notification_permission_service.dart`, and `lib/features/playback/data/repositories/playback_repository_impl.dart`:
- **AudioService Registration (`AudioService.init`)**:
  - Initializes background foreground service with `AudioServiceConfig` (channel `com.blackpirateapps.musii.channel.audio`, small icon `drawable/ic_stat_music`).
  - `audio_service` looks up the notification icon and action drawables by name at runtime. `res/raw/keep_com_blackpirateapps_musii.xml` keeps them through release resource shrinking. A missing Stop icon on Android 13+ causes `PlaybackStateCompat.CustomAction` to throw before the service can publish playback state or post the notification. The APK workflow checks the packaged notification and playback drawables before upload.
  - Graceful fallback for test/desktop runtime where native host channel is not present.
- **Android 13+ Notification Permission (`POST_NOTIFICATIONS`)**:
  - `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>` declared in `AndroidManifest.xml`.
  - Proactive request during bootstrap via `NotificationPermissionService.requestNotificationPermissionIfNeeded()`.
  - Toggle & settings shortcut available in `SettingsPage` under `PLAYBACK`.
- **MediaSession & Lock Screen Controls**:
  - Bidirectional controls for `skipToPrevious`, `play`/`pause`, `skipToNext`, `stop`, `seek`, `fastForward`, `rewind`, `skipToQueueItem`, `setShuffleMode`, and `setRepeatMode`.
  - Full queue synchronization (`queue.add`) keeping Android Auto, Wear OS, and system notification queues synchronized.
  - Safe local artwork file validation before supplying `artUri: Uri.file(...)`.
  - **Restored State Broadcasting**: `restoreSavedState()` must call `_broadcastPlaybackState()` after restoring the queue and media item. Without this, Android has no `PlaybackState` to render and the media notification will not appear after app restart.
  - **Artwork Resolution in Queue Restore**: `artworkPath` is not stored in the `Tracks` table — it is resolved dynamically via `MetadataNormalizationService.computeArtworkKey()` + `AppFileSystem.getArtworkCacheFile()`. The `_resolveArtworkPath()` helper in `MusiiAudioHandler` mirrors this pattern for restored tracks.

### 7. Wi-Fi Pre-Caching, In-Memory Artwork Retention & Folder Artwork Discovery
Located in `lib/core/services/connectivity_service.dart`, `lib/features/cache/`, `lib/features/library/presentation/widgets/album_artwork.dart`, `lib/features/metadata/domain/services/folder_artwork_resolver.dart`, and `lib/features/playback/`:
- **Folder-Based Album Artwork Extraction**:
  - When audio tracks lack embedded artwork (ID3 `APIC`, Vorbis picture, MP4 `covr`), Google Drive discovery captures folder image files (`.jpg`, `.jpeg`, `.png`, `.webp`).
  - `FolderArtworkResolver` resolves the best candidate image:
    1. Case-insensitive standard names in immediate folder: `cover`, `folder`, `front`, `albumart`, `album`, `artwork`.
    2. Case-insensitive standard names in parent folder (for multi-disc releases like `CD1/`, `CD2/`).
    3. Any valid image file in immediate folder.
    4. Any valid image file in parent folder.
  - Downloaded to `_fileSystem.getArtworkCacheFile(artworkKey)` ahead of database transactions, saving the path directly to `Albums.artworkPath`.
  - All tracks in the album automatically inherit the artwork path dynamically via `_resolveArtworkPath`.
- **Wi-Fi Pre-Caching Engine**:
  - When connected to Wi-Fi/Ethernet, automatically pre-fetches the next up to 3 upcoming queue tracks sequentially in background without interrupting playback.
  - In-flight download deduplication (`_inFlightDownloads`) in `CacheRepositoryImpl` prevents duplicate network downloads and concurrency race conditions.
- **Automatic audio cache.** Playback reuses validated local files before resolving a stream. The byte limit applies to temporary audio from both sources, with a separate five-track cap for temporary YouTube Music audio. New files make room by dropping the least recently accessed temporary songs. The active song is protected, and pinned downloads use a separate storage budget. An explicit download can pin an already cached track or join a transfer.
- **In-Memory Artwork Retention**:
  - `AlbumArtwork` calculates target thumbnail dimensions via `cacheWidth` and `cacheHeight` (clamped to 64–800px) with `gaplessPlayback: true`.
  - `PaintingBinding.instance.imageCache` is expanded to 256MB capacity (2,000 textures) to eliminate pop-in re-decoding during fast scrolling.
  - `cacheExtent: 600.0` on sliver scrollviews retains viewport boundary layouts.

### 8. Playback Queue Engine & Context-Aware Reordering (Q1–Q4)
Located in `lib/features/playback/domain/entities/playback_state.dart`, `lib/features/playback/data/repositories/playback_repository_impl.dart`, `lib/features/playback/presentation/pages/queue_page.dart`, and `lib/features/library/presentation/widgets/track_overflow_sheet.dart`:
- **Unique QueueItem Identity**: Every item in the queue wraps a `Track` inside a `QueueItem` entity featuring a unique `id` (`qi_${timestamp}_${counter}_${trackId}`). This allows duplicate tracks to coexist in the playback queue safely without key collisions, ambiguous reordering, or inadvertent multi-item deletions.
- **Non-Disruptive Drag-and-Drop Reordering**: `QueuePage` renders upcoming tracks via `ReorderableListView.builder` using custom drag handles (`CupertinoIcons.line_horizontal_3`). Reordering modifies the upcoming sequence instantly while the currently playing track continues playback uninterrupted.
- **Custom Drag Proxy Decorator**: When lifting a queue item during drag, `proxyDecorator` scales the tile to `1.02` with an 8dp elevation shadow and theme-aware card backdrop (`0xFF2C2C2E` dark, `systemBackground` light), delivering iOS Apple Music tactile polish.
- **Context-Aware Track Action Sheet (`TrackActionContext`, `showTrackActionSheet`)**: Reusable track overflow sheet adapting options based on source (`queue`, `nowPlaying`, `library`, `album`, `artist`, `playlist`, `search`, `favorites`). Queue context exposes "Play Now", "Play Next", and destructive "Remove from Queue".
- **Queue Play Next** moves the chosen upcoming entry directly after the current song in solo playback and Jam. It uses the queue entry ID so other occurrences of the same song keep their positions relative to one another.
- **Add to Queue** on album and playlist detail pages appends the full collection in its listed order. YouTube Music detail pages follow continuation pages. An empty solo queue is cued paused. Jam appends eligible YouTube Music tracks under the room queue limit and reports skipped entries through the catalog dock.
- **Song selection**: Long-press a song in a vertical catalog list to select it. Tap more rows, then use **Add to Playlist**, **Play Next**, or **Add to Queue**. The actions use selection order and keep duplicate playlist entries separately selectable. Cancel or Back clears the selection. Track menus remain available through the ellipsis, and long-pressing a queue entry opens its queue menu.
- **Jam Play Next for selections**: An updated Worker advertises `enqueueNext` on the existing protocol. One queue command inserts eligible selected songs ahead of the current upcoming queue while retaining the active playback anchor. Guests require the host's playback-control permission for Play Next. Add to Queue is available to any member.
- **Single-song Play Next**: `MusiiAudioHandler` uses `_playNextCount` to keep consecutive solo catalog requests in order. A multi-selection inserts its group at the front of Up Next in selection order.
- **Swipe-to-Remove & Safe Clear Up Next**: Swipe left on any up-next item triggers a `Dismissible` with a red destructive background and trash icon. "Clear Up Next" safely flushes upcoming tracks without stopping or resetting the currently playing song.
- **SQLite Queue Persistence**: Queue order and item identities are durably written to the `playback_queue` Drift table and restored during app cold start (`restoreSavedState()`).

### 9. Theme Architecture & Dynamic Dark/Light Mode
Located in `lib/app/theme/app_theme.dart`, `lib/app/app.dart`, `lib/features/settings/`, and `lib/app/bootstrap/providers.dart`:
- **Dynamic Platform Brightness Tracking**: `MusiiApp` mixes in `WidgetsBindingObserver` to listen to system `didChangePlatformBrightness()` events, resolving brightness dynamically from `View.maybeOf(context)?.platformDispatcher.platformBrightness ?? WidgetsBinding.instance.platformDispatcher.platformBrightness`.
- **System & Manual Modes (`AppThemeMode`)**: Supports `Follow System` (default), `Dark Mode`, and `Light Mode`, persisted in SQLite via `SettingsRepository` and exposed reactively through Riverpod `themeModeProvider`.
- **Atmospheric Dark Aesthetics**: Dark mode applies `Color(0xFF0C0D12)` scaffold background across all screens with atmospheric twilight glows, frosted glass cards (`ContinueListeningCard`, `MiniPlayer`), and dark Cupertino navigation bars.
- **Settings** uses rounded, inset sections for Accounts, Playback, Lyrics, Storage & Cache, Services, and Appearance. Music Sources groups Google Drive and YouTube Music, including their existing sync and account controls. About shows the installed version, updater, contact site, source code, and licenses.
- **Cupertino Action Sheet Selection**: Settings > Appearance provides an interactive Cupertino action sheet allowing immediate theme switching and feedback.

### 10. Last.fm Scrobbler Integration (Real-Time Now Playing & Offline-First Batching)
Located in `lib/features/last_fm/`, `lib/core/storage/secure_credential_store.dart`, and `lib/core/database/tables.dart`. The playback coordinator is in `lib/features/last_fm/data/services/last_fm_playback_coordinator.dart`.
- **Clean Architecture & Schema v8**:
  - Upgraded Drift schema from v7 to v8 introducing `LastFmAccounts`, `PendingScrobbles`, and `ScrobbleHistory` tables with SQLite index `idx_pending_scrobbles_status` and `idx_scrobble_history_time`.
  - Pure domain entities: `LastFmAccount`, `ScrobbleSettings`, `PendingScrobble`, `ScrobbleHistoryItem`.
  - Hardware-backed AES KeyStore security: `SecureCredentialStore` (`FlutterSecureCredentialStore`) stores 32-character session keys and custom API credentials with `AndroidOptions(resetOnError: true)`. Secrets are never stored in plain SQLite text or SharedPreferences.
- **Production Last.fm 2.0 API Client (`LastFmApiClient`)**:
  - Canonical MD5 request signing (`generateSignature`) sorting parameters alphabetically excluding `format`, `callback`, and `api_sig`, with full multi-byte UTF-8 string encoding support.
  - Endpoints: `auth.getToken`, browser approval redirect URL generator (`buildAuthUrl`), `auth.getSession`, `user.getInfo`, `track.updateNowPlaying`, and batch `track.scrobble` (up to 50 tracks per request).
  - Error mapping: HTTP 200 Last.fm error codes (code 4/9/14 -> `LastFmAuthenticationFailure`, code 29 -> `LastFmRateLimitFailure`, code 11/16 -> `LastFmNetworkFailure`).
- **Canonical Scrobble Eligibility Rules (`ScrobbleEligibilityService`)**:
  - Minimum track duration: Strictly $\ge 30$ seconds.
  - Threshold requirement: $\min(\text{duration} / 2, 240\text{s})$ (50% of track or 4 minutes, whichever comes first).
  - Track validation: Non-empty track title and artist name required.
- **Non-Blocking Playback Coordination (`LastFmPlaybackCoordinator`)**:
  - Listens to audio player transitions via `MusiiAudioHandler`.
  - Dispatches `track.updateNowPlaying` asynchronously on start without stalling audio pipeline.
  - Receives position and duration from the shared audio player for Drive and YouTube Music tracks. Upon reaching the threshold, the coordinator calls `recordScrobble` and emits `onScrobbleSuccess` when the repository returns success. Use scrobble history or the sync log to confirm a remote submission.
  - Replay / repeat-one detection: when track position jumps from $>10$s back to $<2$s, a new legitimate listening session is spawned with fresh Now Playing and independent scrobble eligibility.
  - Session deduping: guarantees an ongoing playback session is scrobbled exactly once.
- **Offline-First Synchronization (`LastFmSyncService`)**:
  - Scrobbles are written to `PendingScrobbles` immediately.
  - If online, uploads immediately. If offline, scrobbles remain safely queued in SQLite across app restarts and crashes.
  - Reactive `ConnectivityService` watcher debounces internet return and flushes pending queue in batches of 50.
  - Successfully synced scrobbles move to `ScrobbleHistory` and increment the account total.
  - If Last.fm rejects a session with code 9/14 (auth revoked/expired), the account transitions to `reauthRequired` and pending scrobbles transition to `failed_reauth` to prevent retry storms.
- **Cupertino Presentation & User Interface**:
  - Settings root `SERVICES` section displaying Last.fm connection status.
  - `LastFmSettingsPage`: Clean Cupertino views for disconnected (intro card, connect button, API credential config dialog), connecting (browser authorization instructions, complete button), and connected (user profile avatar, username hero, real-time scrobbling toggle, Now Playing toggle, pending queue link with counter badge, scrobbles history link, and disconnect alert).
  - `PendingScrobblesPage`: Displays offline queue items with metadata and status pills (`Waiting`, `Syncing…`, `Retry scheduled`, `Requires reconnect`), plus a manual "Sync Now" button.
  - `ScrobbleHistoryPage`: Chronological list of submitted tracks with relative time formatting (`Just now`, `Yesterday`, `MMM d`).
  - `NowPlayingPage`: Ambient, non-intrusive "✓ Scrobbled" badge rendered adjacent to the technical format badge once a song crosses the threshold.

### 11. Inline Synced Lyrics Experience (Now Playing Screen Integration)
Located in `lib/features/playback/presentation/widgets/now_playing_inline_lyrics.dart`, `lib/features/playback/presentation/pages/now_playing_page.dart`, `lib/features/lyrics/presentation/widgets/`, `lib/features/settings/`, and `lib/app/bootstrap/providers.dart`:
- **Production Integration & Zero-Mock Architecture**:
  - Tightly coupled to Musii's canonical lyrics engine (`TrackLyrics`, `LyricLine`, `LyricWord`), real playback stream (`playbackPositionProvider`), and Drift database (`trackLyricsProvider`).
  - Completely free of mock data, fake lyric text, fake synchronization timers, and simulated playback states.
- **Dedicated Settings Switch & Independence**:
  - Managed via `SettingsRepository` (`getInlineLyricsEnabled()`, `setInlineLyricsEnabled(bool)`) backed by the SQLite `AppSettings` table (`key: 'inline_lyrics_enabled'`), defaulting to `true`.
  - Exposed via `inlineLyricsEnabledProvider` (`StateNotifierProvider<InlineLyricsNotifier, bool>`).
  - Toggleable in Settings > `LYRICS` section with a clean Cupertino switch and subtitle (`Show synchronized lyrics on the Now Playing screen`).
  - **Strict Product Distinction**: Turning inline lyrics OFF collapses the Now Playing lyric presentation immediately (`AnimatedSize` + `AnimatedOpacity` to height 0) while leaving underlying lyrics data intact. The full `LyricsSheet` modal remains independently accessible at all times via the action bar lyrics button.
- **Continuous Vertical Scrolling Reel & 3-Line Contextual Flow**:
  - Sits seamlessly between track metadata (title, artist, favorite button) and the playback scrubber, constrained to a fixed-height container (108px max height on regular screens, 72px on compact screens $<620$px) to guarantee zero scrubber jumping.
  - Enclosed in a vertical gradient `ShaderMask` (soft 14px top and bottom edge fades) so lines emerge and dissolve without edge clipping.
  - When playback advances from line $N$ to $N+1$, the entire column glides smoothly upward by one line pitch (36px) over 380ms with `Curves.easeOutCubic`:
    - Upcoming line physically rolls up from the bottom preview slot into the center spotlight while progressively expanding (scale $0.72 \to 1.0$) and brightening ($0.38 \to 1.0$) into pure white active typography.
    - Active line physically rolls up into the previous line slot while scaling down ($1.0 \to 0.72$) and dimming ($1.0 \to 0.24$).
    - Previous line glides past the top gradient fade and dissolves.
  - During rapid scrubber seeks ($|\Delta index| > 1$), snaps directly to the target destination without spinning intermediate lines.
- **Apple Music-Style Vocal Dots (`● ● ●`) & 3..2..1 Countdown**:
  - During instrumental intros (from 0:00 until the first lyric) and mid-song instrumental breaks ($\ge 3.0$s silence between lines):
    - The center slot features three elegant rounded dots (`●  ●  ●`).
    - **Ambient Breathing Phase** ($>3$s until vocals): The dots gently oscillate in opacity (0.18 to 0.65) with a smooth audio-synchronized harmonic wave.
    - **Countdown Phase** ($\le 3$s until vocals): The dots sequentially ignite to 100% white with a tactile spring pulse on the beat:
      - 3s before vocals: Dot 1 lights up (`● ○ ○`)
      - 2s before vocals: Dot 2 lights up (`● ● ○`)
      - 1s before vocals: Dot 3 lights up (`● ● ●`)
      - 0s (Vocals begin): The dots smoothly roll upward into history and the upcoming lyric line glides into the center spotlight in lockstep.
    - **Upcoming Lyric Preview**: The upcoming lyric sentence remains previewed in the bottom slot at 38% opacity throughout the instrumental section, giving full lyrical context.
- **Vsync-Extrapolated Word-by-Word Animation & Line Sweep Control**:
  - Leverages `LyricLineWidget` and `WordSyncedLyricText` directly in the center spotlight.
  - Word-synced lyrics smoothly highlight character-by-character via GPU shader mask with active vocal glow and 60/120 FPS vsync extrapolation.
  - For line-synced lyrics without word timestamps, `enableSimulatedLineSweep: false` is configured for inline display to present high-contrast, crisp active typography without synthetic progression sweeps, reserving simulated line sweep for the full `LyricsSheet`.
- **Interactivity & Accessibility**:
  - Tapping the inline lyric container immediately opens the canonical `LyricsSheet` scrolled directly to the active line via `showLyricsSheet(context, track)`.
  - Wrapped in Flutter `Semantics(label: 'Current lyric: ${line.text}')` during active singing, and `Semantics(label: 'Vocals start in $sec')` / `Semantics(label: 'Instrumental section')` during instrumental passages for complete screen reader accessibility.

---

### 12. YouTube Music subsystem

| When changing | Start with | Contract |
| --- | --- | --- |
| Home, search, and collection screens | [Home discovery](../lib/features/library/presentation/widgets/home_discovery.dart), [Search tab](../lib/features/search/presentation/pages/search_page.dart), and [catalog widgets](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart) | Home and Search share catalog identity, playback, artwork, and collection details. Album pages supply their release title for rows without an album name. Other lists reuse saved albums and request missing album credits by exact video ID from the YouTube Music queue endpoint. Song rows show the album on its own line when available. Album and playlist pages queue the loaded tracks. Artist pages expose songs and releases. Pagination uses service continuations, and search discards superseded responses. |
| YouTube Music sign-in | [Android sign-in](../android/app/src/main/kotlin/com/blackpirateapps/musii/YouTubeMusicSignIn.kt) and [account repository](../lib/features/youtube_music/data/youtube_music_account_repository.dart) | The YouTube Music account action opens Google's sign-in page in a WebView. Navigation history and page completion trigger checks for cookies scoped to YouTube Music. Musii verifies the account with YouTube Music before dismissing the WebView, clearing its cookies, and saving the verified session in secure storage. The account menu offers reconnect and sign-out. The Home account row shows the account-menu photo when YouTube Music supplies one. Older saved sessions can look it up on demand. Account changes discard private browsing results. |
| YouTube Music library and mixes | [Account feed](../lib/features/youtube_music/presentation/youtube_music_account_feed_page.dart) and [Android catalog bridge](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicCatalog.java) | Home offers Your Library and opens Mixes for You in its [own collection page](../lib/features/youtube_music/presentation/youtube_home_playlists_page.dart). The Library tab reads saved songs and albums, followed artists, and account playlists through the same repository. Both feeds follow service continuations. Mixes load through playlist browse or the YouTube Music queue endpoint. |
| Remote catalog and links | [Client](../lib/features/youtube_music/data/youtube_music_client.dart) and [repository](../lib/features/youtube_music/data/youtube_music_repository.dart) | Android registers `musii/youtube_music` on the Flutter engine. Home reads the device region and prefers Charts, with Explore and public Home filling missing categories. Song search reads YouTube Music's catalog rows and their album links. Collection search uses NewPipe's Music filters. Collections open by browse ID. The link button in Search accepts public on-demand song links. |
| Track identity, queue, and playback | [Drift schema](../lib/core/database/tables.dart), [migration](../lib/core/database/app_database.dart), and [audio handler](../lib/features/playback/data/repositories/playback_repository_impl.dart) | Schema v13 preserves Drive track IDs. Each row has exactly one provider ID, and YouTube rows use the local ID `youtube_<videoId>`. Browse results stay in memory until the selected track or queue is saved, while newly found album names fill gaps in existing rows. Persist tracks before queue rows so restoration can join them. Queue-entry IDs distinguish repeated occurrences of the same track. Playback can look up a missing album in the background and refresh Now Playing and the media session. |
| Source resolution and recovery | [Android resolver](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicResolver.java) and [audio handler](../lib/features/playback/data/repositories/playback_repository_impl.dart) | Drive uses its file cache. YouTube resolves an HTTPS audio URL and its stream metadata on demand. Audio Information shows the source and any available technical details from the active stream. A player error can trigger one fresh resolution at the last reported position. A newer load or cancellation supersedes the previous request. Playback opens a complete local download before resolving a YouTube audio URL. Drive sync applies to Drive rows. |
| YouTube Music listening history | [History coordinator](../lib/features/youtube_music/data/youtube_music_playback_history.dart) and [Android tracking bridge](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicHistory.java) | **Settings → Music Sources → Sync with YouTube Music** defaults to off and uses the existing app settings table. An active YouTube Music account can report played audio from solo and Jam playback. Reporting starts after five seconds of played audio or a shorter completed track. It sends ranges periodically and flushes the end of the listen. Each play uses a fresh playback nonce, including repeats. Disabling sync, signing out, and changing accounts discard pending ranges. The root provider container keeps the settings and account subscription active during background playback and when no screen is listening. Reporting keeps no offline queue. |
| Online lyrics | [Lyrics loader](../lib/features/lyrics/data/youtube_music_lyrics_loader.dart) and [providers](../lib/app/bootstrap/providers.dart) | The lyrics sheet and enabled inline lyrics request lookup. The loader checks cached lyrics, queries LRCLIB using title, artist, and known duration, then follows the YouTube Music Lyrics tab when LRCLIB has no usable result. Results go through the LRC parser into the existing Drift lyrics tables. Synced lyrics can appear inline and plain lyrics appear in the sheet. |

**YouTube Music likes.** Settings → Music Sources → Sync Likes with YouTube Music defaults to off. With a connected account, future likes and unlikes on YouTube Music songs update YouTube Music before Musii changes its favorite. A rejected request leaves the existing favorite available to retry. Drive songs stay local.

**YouTube Music offline downloads.** Choose **Download for Offline** in a song menu, then find the song in **Library → Downloads**. The song menu can start a download from catalog results before playback. The existing NewPipe Extractor bridge selects an original audio track when available and supplies a progressive HTTPS URL for M4A or WebM audio. Musii follows NewPipe's HTTP range approach, keeps the source container for Android playback, checks byte ranges and lengths, and publishes the staged file and pinned cache record after completion. Concurrent requests for one song share a transfer. The local track ID and metadata survive restarts and sign-out. Downloaded audio is protected from ordinary cache eviction. Removing a download during playback releases its pin and leaves the active file eligible for later eviction. No schema migration is needed. [NewPipe download dialog](https://github.com/TeamNewPipe/NewPipe/blob/dev/app/src/main/java/org/schabi/newpipe/download/DownloadDialog.java) · [Musii cache](../lib/features/cache/data/repositories/cache_repository_impl.dart)

YouTube Music sends session cookies only to `music.youtube.com`, with redirects disabled on authenticated requests. Keep those cookies, authorization headers, and tracking URLs out of logs. History sync looks up the signed-in WEB_REMIX player response and follows SimpMusic's playback, watch time, and ATR requests. Search, audio resolution, and online lyrics use public requests. Account library reads load on demand. Album and playlist sync submits a library rating by playlist ID, and artist sync updates the account subscription by channel ID. [YouTube Music library operations](https://ytmusicapi.readthedocs.io/en/stable/reference/library.html) Availability and Home shelves depend on the account, region, and service response, so test a second region when changing catalog parsing or fallbacks. [SimpMusic's Android login](https://github.com/maxrave-dev/SimpMusic/blob/4f6fb2f6ec4ea88c4d94c7763fd4c3eeb2d30ea3/composeApp/src/commonMain/kotlin/com/maxrave/simpmusic/ui/screen/login/LogInScreen.kt) · [SimpMusic's tracking requests](https://github.com/maxrave-dev/core/blob/3435bbeb98988ce0b928d2b3053f36264d1f59a0/service/kotlinYtmusicScraper/src/commonMain/kotlin/com/maxrave/kotlinytmusicscraper/Ytmusic.kt#L991-L1040)

The track overflow menu shares YouTube Music songs as `https://jam.blackpiratex.com/song/<videoId>`. The Worker serves the browser fallback and the same Android association used by Jam. Android handles the link at cold start and while running. Musii resolves and previews the song in-app, then saves the track when the listener chooses Play Now, Play Next, or Add to Queue. The Search link entry also accepts these links. The browser fallback offers an Open Musii button using the app scheme and an Android download link. [Link parser](../lib/features/youtube_music/domain/youtube_music_link.dart) · [Android activity](../android/app/src/main/kotlin/com/blackpirateapps/musii/MainActivity.kt) · [Worker](../services/jam/src/worker.ts)

Album lookup sends up to 50 missing video IDs per catalog response in a single public request. It can use a counterpart explicitly linked by YouTube Music. Video uploads with no usable album credit show the artist alone.

Google can finish a sign-in on a different page after an optional setup prompt. Musii checks the YouTube Music session on trusted navigation events, following the session-detection approach in the open SimpMusic patch. A known YouTube Music app redirect can resume at the HTTPS Music homepage in the same WebView. **Continue to YouTube Music** lets the user resume manually if the browser stays on a Google page. The native callback simulation covered a Google-page return, duplicate events, retry, cancellation, and app redirect recovery. The selfie prompt still needs a live account check. [SimpMusic PR #2949](https://github.com/maxrave-dev/SimpMusic/pull/2949)

The Android build pins NewPipe Extractor v0.27.1 and nanojson in [app/build.gradle.kts](../android/app/build.gradle.kts). Keep Android NIO desugaring for the supported API range, and consult the [R8 rules](../android/app/proguard-rules.pro) when updating Rhino or the extractor. Diagnose catalog failures separately from audio resolution and keep signed stream URLs out of logs.

The latest documented phone smoke used discovery build `0869e7e` on a Redmi K20 Pro and verified the in-place install and Home entry. The `c4e0034` collections and lyrics build was verified through CI and live checks against the catalog, LRCLIB, and YouTube Music endpoints.

For `eac7633`, live signed-out Home loaded songs and collections in India and the US. Simulated Android catalog responses covered account verification, grid continuation, mix queue continuation, and expired sessions. Live sign-in, private library contents, and personalized mixes still need an on-device pass with a Google account.

### 13. Library tab

- `/library` opens on All Music. Its source selection and scroll position belong to the Library branch. The Songs and Albums routes inherit that selection and maintain their own source, search, sort, and scroll state while their routes are in the stack. The landing Search button opens the unified Search tab. Artists and Playlists reuse the existing local category and YouTube Music collection views, with provider headings in All Music. [Router](../lib/app/router/app_router.dart) · [Landing](../lib/features/library/presentation/pages/library_landing_page.dart) · [Songs and Albums](../lib/features/library/presentation/pages/library_collection_page.dart)
- **Library → Favorites** shows the same saved songs as Home’s Favorites shelf. It follows the Library source filter and supports search, sort, playback, and shuffle for Google Drive and YouTube Music songs across sign-in states.
- **Library → Downloads** shows the total number of downloaded songs in its heading and lists downloaded albums and playlists alongside individual songs. The count includes both sources and stays visible during search. Album and playlist pages can pin the whole collection. YouTube Music follows all continuations before saving ordered membership, and shared or duplicate songs use one transfer. Completed songs are available offline during a partial download or after a retry, and the offline detail only queues songs that are still downloaded.
- **Settings → Storage & Cache → Manage Downloads** lists offline songs from both sources with per-song and total disk usage. Removing a download drops its offline availability immediately. If the song is playing, the app releases the file after playback moves away from it.
- Song titles in the catalog, library, playback controls, and queues share the same live availability badges. A green down arrow indicates a pinned download. A lightning bolt indicates temporary cached audio. The badges follow Drift updates for the canonical track ID, including on rows built from older queue or catalog snapshots.
- Album, playlist, and artist details can save or remove collections in Musii. Drift v17 stores their YouTube Music IDs and display metadata. The Library merges those saves with account results and keeps local saves available after sign-out. When the existing sync setting is enabled and an account is connected, each change is sent to YouTube Music before updating the local save. An unsuccessful remote request leaves the local state available for a retry. The setting applies to new actions. [Catalog details](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart) · [Library feed](../lib/features/library/presentation/providers/library_feed_provider.dart)
- Indexed Drive music and the active account's saved YouTube Music are read independently. The presentation feed is scoped to the account instance and category. It deduplicates items by provider identity, keeps the loaded results visible on continuation failure, and retries the failed page. Late responses from a previous account are discarded. Search and sort use the loaded remote pages, and Load more remains available when the current query has zero matches. [Library feed](../lib/features/library/presentation/providers/library_feed_provider.dart)
- Recently Added uses the newest indexed track creation timestamp for each Drive album. Its See All view uses the same newest-first order. The YouTube Music account feed supplies album save order without save dates. Saved on YouTube Music uses that order and links to the YouTube Music Albums scope. Album cards open the appropriate provider detail with its original ID.
- Songs uses a snapshot of the filtered, sorted results for Play, row selection, and Shuffle. Remote rows are saved locally before the queue is written. The collection shuffle action sets the queue and shuffle mode in the existing audio handler, using the same shuffle operation as the transport toggle. The Library branch scrolls above the measured shell dock, including during text scaling and keyboard changes. [Playback repository](../lib/features/playback/data/repositories/playback_repository_impl.dart)

**Verification on 2026-12-02.** Formatted changed Dart files with `dart format`. `flutter analyze --no-pub` reported zero issues. `flutter test --no-pub test tool/audit` passed 392 tests. Widget tests cover the source and navigation state, mixed identities, playback input, retry and account replacement, detail links, and scroll clearance. Playback integration covers collection shuffle and visible order in the existing audio handler. Reviewed Flutter renders of the three routes at about 400 logical pixels in dark mode and a compact Songs render at increased text scale in light mode. Android device playback, live accounts, and offline behavior still need an on-device pass. [Library widget tests](../test/widget/library_redesign_test.dart) · [Playback integration tests](../test/integration/youtube_music_playback_test.dart)

---

### 14. Track actions and playlist picker

- The **New Playlist** Cupertino sheet keeps Cancel and Create in its navigation bar while the name and sync controls scroll above the keyboard. It offers **Sync with YouTube Music** from Library and the track picker. It creates a private YouTube Music playlist and persists the returned ID in Drift v19. Adds to a linked playlist send YouTube Music video IDs to the remote playlist before updating Musii. Library shows a sync icon and merges linked playlists with the account feed by ID. [SimpMusic playlist requests](https://github.com/maxrave-dev/core/blob/multiplatform/service/kotlinYtmusicScraper/src/commonMain/kotlin/com/maxrave/kotlinytmusicscraper/Ytmusic.kt#L706-L737)

- The track overflow popup uses one scrollable sheet for its track actions and playlist picker. The picker uses local playlist artwork or the first available track cover. Playlist cards and detail headers use the same cover layout for Drive files and YouTube Music thumbnails. It watches the library for updates and creates a new playlist and its initial track in one database transaction. [Overflow](../lib/features/library/presentation/widgets/track_overflow_sheet.dart) · [Picker](../lib/features/library/presentation/widgets/track_playlist_picker.dart)
- The Last.fm row watches the existing account provider and reads personal play counts through `track.getInfo`. Since December 1, 2026, the API key owner needs Last.fm Pro for this read. Error 33 shows the Pro requirement and a browser link to the connected listener's track history. Network and rate-limit failures can be retried. The Connect button opens Last.fm settings. [Last.fm API policy](https://support.last.fm/t/api-keys-will-require-pro-from-1st-december/121030) · [Providers](../lib/features/last_fm/presentation/providers/last_fm_providers.dart)
- YouTube Music album and artist actions resolve browse IDs from the selected video and its catalog-linked counterpart. If the catalog supplies no direct link, the action opens a category search with the available track metadata. [Android catalog](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicCatalog.java) · [Widget coverage](../test/widget/track_overflow_sheet_test.dart)
- Bundled brand marks were sourced from the YouTube Music asset on Wikimedia Commons and the Last.fm asset from Simple Icons. [YouTube Music](https://commons.wikimedia.org/wiki/File:YouTube_Music_icon_2024.svg) · [Last.fm](https://github.com/simple-icons/simple-icons/blob/develop/icons/lastdotfm.svg)

### 15. Album details and favourites

- Google Drive and YouTube Music share the artwork-led album view and the album queue controls. Play starts at the first track, Shuffle uses the playback repository's shuffle mode, and a track starts at its album position. YouTube Music tracks are saved before playback or track actions. Album routes keep the shared tab bar and mini-player. [Album view](../lib/features/library/presentation/widgets/album_detail_view.dart)
- The YouTube Music browse response supplies the available release artwork, artist link, year and canonical IDs. The page retains the loaded tracks on continuation failure and retries the failed page. The source list and track credits supply metadata when the release header omits it. Tracks without their own thumbnail inherit the release cover, including on continuation pages. [Catalog bridge](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicCatalog.java) · [Repository](../lib/features/youtube_music/data/youtube_music_repository.dart)
- The Last.fm card uses `album.getInfo` with the configured API key. A connected username supplies personal scrobbles. The global listener count is available without a connected username. Missing counts appear as dashes. [Last.fm API](https://www.last.fm/it/api/show/album.getInfo)
- Drift v14 adds `album_favorites` with a composite primary key of source and album identity. Drive uses the library album ID. YouTube Music prefers the release playlist ID when the catalog provides it and saves a browse ID for reopening. Each row also stores display metadata and the save date. The heart watches the stored state and reports write failures. The Library Favourites list is deferred. [Schema](../lib/core/database/tables.dart) · [Repository](../lib/features/favorites/data/repositories/album_favorite_repository.dart)

Static analysis reported zero issues and the full Flutter suite passed 404 tests. The migration test reopens SQLite and checks saved albums, removal, provider separation, duplicate writes and preservation of existing track favourites. The album widget test covers the controls and both heart states. A Java 17 compile and fixtures exercise the modern and legacy YouTube Music album headers. A live Android playback and account pass remains pending. [Migration test](../test/integration/database_migration_test.dart) · [Widget test](../test/widget/youtube_music_discovery_test.dart)

### 16. Android app updates

- Musii checks GitHub after the Android navigation shell renders on launch. **Settings → About → Check for Updates** also checks on demand and displays the version and build number from the installed package. A startup check only presents a dialog when a newer compatible release is available. [Startup](../lib/app/router/app_router.dart) · [Update flow](../lib/features/app_update/presentation/app_update_flow.dart)
- The GitHub client reads the latest stable release, compares the `v<major>.<minor>.<patch>` tag to the installed version, and chooses an uploaded `app-<abi>-release.apk` in Android's ABI preference order. An empty release feed produces no update. Downloads require consent and can be cancelled. Musii checks the byte count and GitHub's SHA-256 digest when supplied before renaming the staged file. The verified APK can be reused from the private cache after an interrupted install. [GitHub client](../lib/features/app_update/data/github_app_updates.dart) · [GitHub Releases API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release)
- After download, **Install** opens Android's package installer. If Android 8 or later requires permission, **Open Settings** opens Musii's **Allow from this source** screen. Musii rechecks permission when the user returns and opens the installer if granted. The native bridge verifies the APK's package, release version and increasing Android build number before sharing it through a scoped `FileProvider` URI. Android enforces signing compatibility and asks the user to confirm installation. [Android bridge](../android/app/src/main/kotlin/com/blackpirateapps/musii/AppUpdatePlugin.kt) · [Android install settings](https://developer.android.com/reference/android/provider/Settings#ACTION_MANAGE_UNKNOWN_APP_SOURCES)
- Publish the APKs to GitHub Releases under a new version tag with a higher Android build number and the same signing key used by installed copies. [Release workflow](release.md#5-build-and-publish-apks)

The Flutter regressions exercise numeric version comparison, ABI selection, an empty release feed, invalid assets, download integrity, cache reuse, cancellation, and the install permission flow with a mock Android channel. To verify on a device, install an updater-enabled build signed with the release key and publish a newer signed release. Start with **Allow from this source** off. Verify denial and retry, grant permission and return to the installer, confirm the update, then relaunch and check the installed version in About. [Service test](../test/unit/github_app_updates_test.dart) · [Flow test](../test/widget/app_update_flow_test.dart)

### 17. Unified Search tab

- One pinned Cupertino search field runs the query as you type or on keyboard submit. The scope bar offers **All**, **Google Drive**, **YouTube Music**, and **Downloaded**. Downloaded searches local pinned songs from both providers without issuing a catalog request. The filter sheet combines Songs, Albums, Artists, and Playlists for catalog searches. Clearing the filters restores the Top Result and category previews. **View All** opens the full source and category results.
- With Google Drive connected, the indexed Drive library and local playlists appear above public YouTube Music results. YouTube Music remains available without a Drive or YouTube account. Cached YouTube tracks are excluded from the Drive songs, and a failed source can be retried while the other stays visible.
- Drive search ranks exact titles before partial and fuzzy matches. It tolerates common typos and transposed letters, searches artist, album and genre metadata, and refreshes when the index changes. The same title ranking picks the Top Result from the YouTube Music catalog response. Public catalog search retains the service's continuation and ignores superseded queries. [Drive search](../lib/features/search/data/repositories/search_repository_impl.dart) · [YouTube Music search](../lib/features/youtube_music/presentation/youtube_music_search_provider.dart)
- Empty Search shows Explore with New Releases, Charts, and Moods & Genres. Below the shortcuts, it previews new albums and singles, mood and genre categories, and Trending with provider-supplied ranks. New Releases opens featured mixes, albums and singles, and music videos. Categories use their YouTube Music browse parameters, and catalog items open through the shared playback and collection views. [Explore](../lib/features/search/presentation/widgets/search_explore.dart) · [Catalog bridge](../android/app/src/main/java/com/blackpirateapps/musii/YouTubeMusicCatalog.java)
- Explore, releases, and moods pass the current verified YouTube Music session when available. Feed results are keyed by account and region, so a sign-out or rejected session switches the screen to the public catalog. Charts use the public regional catalog. The selector is populated by YouTube Music and keeps the selection while the app is open. Video charts, language charts, and artist rankings reflect the region's available shelves. [Explore widget tests](../test/widget/search_explore_test.dart)

**Verification on 2026-12-05.** Static analysis reported zero issues, and all 433 Flutter and library audit tests passed. Coverage includes source ordering and sign-out, combined filters, typo matching, stale results, and paginated playback. Live Android catalog and playback still need a device pass. [Search widget tests](../test/widget/unified_search_test.dart) · [Search repository tests](../test/unit/playlist_and_search_test.dart)

---

## 4. Important Pitfalls, Caveats & Solutions

1. **Drift Column Naming Shadowing**:
   - In Drift table declarations, defining `TextColumn get text => text()();` shadows the builder method `text()`. Always use `TextColumn get content => text().named('text')();` to map the column name cleanly.
2. **Matcher vs Drift Import Ambiguity**:
   - Both `package:drift/drift.dart` and `package:flutter_test/flutter_test.dart` export `isNotNull` and `isNull`. In test files, always use:
     ```dart
     import 'package:drift/drift.dart' hide isNotNull, isNull;
     ```
3. **Drift Class Name Collision**:
   - Always annotate Drift table definitions with `@DataClassName('<Entity>Row')` (e.g., `@DataClassName('TrackRow')`, `@DataClassName('LyricRow')`, `@DataClassName('SyncRunRow')`) to prevent clashes with pure domain entities.
4. **Cupertino Navigation Bar Duplicate Titles**:
   - `CupertinoSliverNavigationBar` renders two `Text` widgets (collapsed and expanded large title). Use `find.text(...), findsWidgets` in widget tests rather than `findsOneWidget`.
5. **Playlist Reordering Index**:
   - When moving items in `PlaylistRepositoryImpl.reorderPlaylistTracks(playlistId, oldIndex, newIndex)`, do not apply an off-by-one decrement in the repository layer; the repository operates on target index slots directly.
6. **Auth Stream Cold Start — Broadcast Stream Initial Value**:
   - `GoogleAuthRepository._userStreamController` emits sign-in and sign-out events. On cold start, `watchCurrentUser()` first yields the current user from silent sign-in or the DB fallback. Home uses that first value to show Drive account status and setup actions.
7. **AudioService Platform Channel Binding in Tests**:
   - `AudioService.init` interacts with Android native platform channels (`flutter.baseflow.com/permissions/methods`, `com.ryanheise.audioservice`). In unit and widget tests, avoid calling raw `AudioService.init` without mock platform channels; `MusiiAudioHandler` can be instantiated directly or overridden via `musiiAudioHandlerProvider.overrideWithValue(...)` or `playerStateProvider.overrideWith(...)`.
8. **Stale Audio Prevention & Track Loading State in Playback Pipeline**:
   - `just_audio.AudioPlayer` can retain the previous source during a transition. `MusiiAudioHandler.play()` resumes only the matching loaded track, lets an active load finish, or calls `_loadCurrentTrack` with the saved position. The handler checks load generations across async operations and guards player events with the loaded and loading track IDs.
9. **Material localization in Playing Next**
   - `MusiiApp` registers `DefaultMaterialLocalizations.delegate` on `CupertinoApp.router` so the Playing Next popup inherits the localization required by `ReorderableListView`. Isolated queue tests supply the same delegate in their harness. The app smoke test opens Playing Next from Now Playing with a populated queue. [App root](../lib/app/app.dart) · [Regression test](../test/widget_test.dart)
10. **Synchronous Favorite Status in Action Sheets**:
    - Avoid `await ref.read(isTrackFavoriteProvider(id).future)` inside modal action sheet openers, as awaiting stream completion introduces an asynchronous microtask delay that delays popup rendering. Instead, query synchronous state via `ref.read(isTrackFavoriteProvider(id)).value ?? false` or pass a `Consumer` inside the dialog.
11. **Discovery State Persistence & Cancellation Locks**:
    - When interrupting an active sync session to switch folders, always request cancellation via `SyncCancellationToken` and await `_activeSyncCompleter!.future` before modifying sync state or database records. This guarantees the previous sync's atomic transaction, file deletions, and `_isSyncRunning` teardown complete cleanly before the new folder sync begins. Furthermore, never overwrite `DiscoveredFiles` without scoping by `syncRunId`, ensuring resumed syncs can accurately bypass remote Google Drive scans when `discoveryCompleted == true`.
12. **Cupertino Dynamic Theme Resolution & WidgetsBindingObserver**:
    - `CupertinoApp.router` requires explicit `CupertinoThemeData` to update when system brightness toggles. Hardcoding `theme: AppTheme.lightTheme` prevents brightness inheritance. `MusiiApp` registers a `WidgetsBindingObserver` to trigger reactive frame rebuilds upon `didChangePlatformBrightness()`, dynamically supplying `AppTheme.darkTheme` or `AppTheme.lightTheme` according to user settings and device state.
13. **Canonical Album Identity, Multi-Format Tag Extraction & Reconciliation (Schema v7)**:
    - **Issue**: In music libraries with FLAC, WAV, MP3, and M4A audio files, duplicate album cards frequently appeared when tracks featured guest artists (e.g., "Daft Punk feat. Julian Casablancas") or belonged to compilation/soundtrack releases, because audio parsers defaulted to track artist rather than reading true album artist tags. Furthermore, third-party parser `audio_metadata_reader` suffered severe format limitations:
      - Dropped `albumArtist` completely for MP3 files (ID3v2 `TPE2`/`TXXX`).
      - Ignored MP4/M4A `aART` and `cpil` atoms.
      - Dropped `ALBUM ARTIST` (with space) in FLAC Vorbis comments (only checked `ALBUMARTIST`).
      - Contained a bug where null bytes were prepended to ID3 `TXXX` values (`\x00ALBUM ARTIST`).
      - Completely lacked RIFF `id3 ` / `INFO` chunk parsing for WAV files.
    - **Solution**:
      - **Low-Level Tag Supplement Parser (`TagSupplementReader`)**: Implemented a high-speed format-aware binary tag parser (`lib/features/metadata/data/datasources/tag_supplement_reader.dart`) that parses FLAC (Vorbis comments with and without spaces, ensemble, orchestra, band, compilation flags, skipping ID3v2 headers), WAV (RIFF chunk walker for `id3 `, `ID3 `, `LIST/INFO` `IAAR`/`IART`, and leading ID3v2 headers), MP3 (ID3v2 parser for `TPE2`, `TXXX:ALBUM ARTIST`, `TCMP`), and MP4/M4A (`moov/udta/meta/ilst` atom parser for `aART`, `cpil`, `----` custom reverse-DNS boxes). Strips embedded null bytes and normalizes artist names.
      - **Ingestion Pipeline Matching**: In `MusicLibraryRepositoryImpl`, track ingestion assigns `meta.albumArtist ?? effectiveAlbumArtist` directly to `Tracks.albumArtist`. When `meta.albumArtist` is missing, existing albums with the same `normalizedTitle` are checked for compatible artist prefixes or substrings. When a subsequent track supplies the canonical album artist, the existing album record is upgraded in-place.
      - **Schema v7 Database Migration & Reconciler (`reconcileDuplicateAlbums`)**: Upgraded Drift schema to v7 (`lib/core/database/app_database.dart`). The reconciliation engine groups all albums by `normalizedTitle`, sorts candidates by root artist length, and groups them via transitive compatibility (matching any member in a subgroup). It elects the canonical winning album artist (giving priority to known album artists and base artist names), reassigns tracks, updates surviving album metadata, and deletes duplicate album rows.
      - **Library Aggregate & Zombie Pruning**: At the conclusion of sync, `_recomputeLibraryAggregates()` prunes 0-track zombie albums and 0-track/0-album orphaned artists to maintain referential integrity.
14. **CupertinoTabBar Dynamic Opacity & Artist Artwork Resolution Pipeline**:
    - **CupertinoDynamicColor withOpacity() Gotcha**: Never call `.withOpacity()` directly on `CupertinoDynamicColor` instances (like `CupertinoColors.systemBackground.withOpacity(0.9)`). Because `CupertinoDynamicColor` extends `Color`, `.withOpacity()` strips dynamic brightness resolution and evaluates the light base ARGB value (`0xFFFFFFFF`), rendering a white background in dark mode. Always resolve brightness dynamically via `CupertinoTheme.brightnessOf(context) == Brightness.dark` before calculating bar translucent colors.
    - **Artist Artwork Resolution & Deezer Integration**: Audio file tags (MP3 ID3, FLAC Vorbis, MP4 covr) only embed album artwork. To prevent artist profiles from defaulting to empty initial-letter tiles, `MusicLibraryRepositoryImpl` applies a two-stage pipeline: (1) Immediate local fallback to the artist's first indexed album artwork for 100% offline visual presentation; (2) Background download of official artist photography via Deezer's public API (`https://api.deezer.com/search/artist?q={name}`) with zero API key requirement, caching files under `AppFileSystem.getArtworkCacheFile('artist_{normalizedName}')` and updating `Artists.artworkPath` in SQLite reactively.
15. **Folder-Based Album Artwork Discovery, Track-Level Persistence & Schema v10 Migration**:
    - **Issue**: Previously, songs whose album artwork was fetched from an external image in the same folder (`cover.jpg`, `folder.png`, etc.) on Google Drive rather than embedded in audio tags only displayed artwork on the Album Details page (`AlbumDetailPage`), but failed to appear everywhere else (Home screen carousels, Search results, Playback Queue, MiniPlayer, and Now Playing screen).
    - **Root Causes**:
      1. *Album vs Track Artwork Storage*: The `Albums` table stored `artworkPath`, which `AlbumDetailPage` read directly from the `Album` entity. However, the `Tracks` table lacked an `artworkPath` column, and all other views relied on `Track.artworkPath`.
      2. *Artist Key Discrepancy*: Other repositories and streams (`watchAllTracks`, `SearchRepositoryImpl`, `FavoriteRepositoryImpl`, `RecentlyPlayedRepositoryImpl`, `PlaylistRepositoryImpl`) resolved artwork dynamically via `_resolveArtworkPath(row.albumName, row.artistName)`. When external folder art was cached, it was keyed using `effectiveAlbumArtist` (or `album.artistName`). Whenever a track had a distinct track artist (e.g., featured artists, guest vocalists, compilations, or after `reconcileDuplicateAlbums()`), the key looked up for `(albumName, trackArtist)` did not match the cached file `(albumName, albumArtist)` and returned `null`.
      3. *Sync Ingestion Disconnect*: When folder art was resolved during `_recomputeLibraryAggregates()`, existing tracks already written to SQLite were never updated with `artworkPath`.
      4. *Playback Queue Loss*: `PlaybackRepositoryImpl.playAlbum()` loaded tracks into `MusiiAudioHandler` without propagating `album.artworkPath` to tracks that lacked embedded artwork.
      5. *Incremental Sync Gap*: When `discoveryAlreadyComplete` was true (incremental/resumed syncs), `folderParentMap` was not populated from SQLite, preventing multi-disc folder lookups.
    - **Solution & Architecture (Schema v10)**:
      1. *Drift Schema v10*: Added `TextColumn get artworkPath => text().nullable()();` to the `Tracks` table (`lib/core/database/tables.dart`, `app_database.dart`). Added migration from schema version $< 10$ with `addColumn(tracks, tracks.artworkPath)` and an immediate SQLite backfill:
         ```sql
         UPDATE tracks 
         SET artwork_path = (SELECT albums.artwork_path FROM albums WHERE albums.id = tracks.album_id)
         WHERE tracks.album_id IS NOT NULL;
         ```
      2. *Track Ingestion & Checkpointing*: In `_upsertTrackAndRelationsInTx()`, tracks are persisted with `artworkPath: Value(effectiveArtwork)` in `TracksCompanion`.
      3. *Post-Sync Aggregate Backfill*: In `_recomputeLibraryAggregates()`, after downloading any newly discovered folder images or resolving candidate images, all tracks belonging to the album are updated in SQLite via `update(tracks)..where((t) => t.albumId.equals(album.id)).write(TracksCompanion(artworkPath: Value(currentArtwork)))`.
      4. *Duplicate Album Reconciliation Propagation*: In `reconcileDuplicateAlbums()`, when duplicate or single albums are reconciled, all surviving tracks (both moved from duplicate albums and already belonging to the survivor) missing artwork inherit `survivorArt`.
      5. *Incremental Sync Parent Map*: In `syncLibrary()`, when `discoveryAlreadyComplete` is true, `folderParentMap` is populated from `DriveFolders` table so folder hierarchies are preserved.
      6. *Multi-Key Fallback Resolution*: In all repository track mappers (`MusicLibraryRepositoryImpl`, `FavoriteRepositoryImpl`, `RecentlyPlayedRepositoryImpl`, `SearchRepositoryImpl`, `PlaylistRepositoryImpl`), `_mapDbTrackToEntity` evaluates:
         `row.artworkPath ?? _resolveArtworkPath(row.albumName, row.albumArtist) ?? _resolveArtworkPath(row.albumName, row.artistName)`.
      7. *Playback Inheritance & Media Item Resolution*: `PlaybackRepositoryImpl.playAlbum()` and `playPlaylist()` inherit `album.artworkPath` / `playlist.artworkPath` for any queue tracks lacking artwork. In `_MusiiAudioHandler`, `_toMediaItem()`, `loadAndPlayTrack()`, `playNext()`, `playLast()`, and `_restoreSavedState()` all resolve track artwork through the fallback chain, ensuring lock screen, Bluetooth metadata, system notifications, and in-memory queue items always render folder artwork.
16. **`flutter_secure_storage` 11.2+ `AndroidOptions` Migration**:
    - In `flutter_secure_storage: ^11.2.0`, the deprecated constructor parameter `encryptedSharedPreferences: true` was removed. The Android implementation uses standard Android KeyStore with AES-GCM encryption out of the box. Always instantiate using `const AndroidOptions(resetOnError: true)` to avoid runtime argument exceptions and ensure auto-recovery if the KeyStore key is corrupted or invalidated across OS upgrades.
17. **Drift `QueryStream` 0-Duration Cleanup Timers in Riverpod Tests**:
    - Drift's `QueryStream._onCancelOrPause` schedules a zero-duration timer (`Timer(Duration.zero, ...)`) when a stream subscription is canceled so rapid rebuilds don't prematurely discard cached query results. In Flutter widget tests, if a Drift query stream provider (such as `lastFmAccountProvider`) is watched by a page being tested, disposing the test `ProviderContainer` upon widget unmount schedules this timer. If the test completes without pumping or without overriding the provider, Flutter's test runner fails the test with `!timersPending`. In isolated widget tests that test non-Last.fm functionality (e.g. `SettingsPage` appearance tests), override `lastFmAccountProvider.overrideWith((ref) => Stream.value(null))` or pump zero-duration microtasks to avoid pending timers.
18. **Last.fm Parameter Indexing Protocol**:
    - The Last.fm 2.0 API requires parameter indexing (`track[0]`, `artist[0]`, `timestamp[0]`) only when submitting batches of multiple tracks. Submitting a single track with indexed `[0]` parameters causes Last.fm to return empty responses or parse errors on some endpoints. `LastFmApiClient.scrobbleBatch` dynamically selects un-indexed parameter names (`track`, `artist`) when `batch.length == 1`, and indexed parameter names when `batch.length > 1`.
19. **Last.fm Custom API Key & Shared Secret Precedence**:
    - `LastFmRepositoryImpl.getAuthUrl` must be asynchronous to query `SecureCredentialStore` (`_getEffectiveApiKey()`). If `getAuthUrl` synchronously only referenced build-time `--dart-define` (`envApiKey`), user-entered custom credentials would be omitted from the browser authorization URL (`https://www.last.fm/api/auth?api_key=&token=...`), causing Last.fm to reject requests with `"Invalid API key"`. Custom credentials stored in secure hardware storage take precedence over empty or fallback build-time keys.
    - **`cleanCredential` vs `cleanHex`**: `LastFmApiClient.cleanCredential(input)` strips double/single quotes, whitespace, and hidden unicode (`\u200B`, `\uFEFF`, `\u00A0`) but preserves dashes and underscores. This is critical because Last.fm request tokens (from `auth.getToken`) are base64-url/alphanumeric strings containing `-` and `_` (e.g. `l6hr-QpRjScViMEFhrmVZPteTgLFi-K7`), not 32-char hex like API keys. Never apply hex-only stripping to tokens.
    - **Canonical Auth Base URL**: `buildAuthUrl` uses `https://www.last.fm/api/auth/` (with trailing slash). It throws `ArgumentError` if `apiKey` is empty after cleaning, preventing silent generation of invalid URLs.
    - **Timer-Based Copy Feedback**: The "Copy Auth Link" button in `LastFmSettingsPage` uses a synchronous `setState(() => _copiedLink = true)` with `unawaited(Clipboard.setData(...))` for instant UI feedback, and a cancellable `Timer` (stored as `_copiedLinkResetTimer`) instead of `Future.delayed` to reset the label after 2 seconds. The timer is cancelled in `dispose()` to prevent `!timersPending` assertions in widget tests.
    - In widget tests, `_showConfigDialog()` is async and loads current API credentials from the repository before presenting the dialog, requiring `lastFmRepositoryProvider` to be overridden with `MockLastFmRepository`.
20. **`AlbumArtwork` Finite Sizing Constraints & Dynamic AspectRatio / Grid Collages**:
    - **Issue**: In `ArtistCard` (3:4 aspect ratio), `PlaylistCard` (1:1 aspect ratio and 2x2 collage), `ArtistDetailPage`, and `PlaylistDetailPage`, callers supply `size: double.infinity` so `AlbumArtwork` expands to fill the parent flex or aspect ratio box. In Dart, calling `(size * dpr).round()` on `double.infinity` throws an unhandled `UnsupportedError: Cannot convert to int: Infinity`, completely breaking the widget build and preventing artist portraits and generated playlist collages from appearing in the Library tabs. Furthermore, in `_buildFallback()`, passing `fontSize: size * 0.4` triggers Flutter's `assert(fontSize.isFinite)` check.
    - **Solution**: `AlbumArtwork` guards `size.isFinite`. When finite, it computes exact target cache thumbnails (`(size * dpr).round().clamp(64, 800)`) and sets `width: size, height: size`. When non-finite (`double.infinity`), it bounds the thumbnail cache size to `800`, passes `width: null, height: null` with `fit: BoxFit.cover` (allowing smooth expansion into tight `AspectRatio` and `Expanded` bounds), and resolves fallback initials font sizes dynamically via `LayoutBuilder` clamped between 12px and 72px. Additionally, `PlaylistCard` and `PlaylistDetailPage` deduplicate distinct album artworks from tracks so multi-album playlists render 2x2 collages while single-album playlists render clean full-size covers.
21. **Sub-Second SQLite Timestamp Truncation & Millisecond Run ID Tie-Breaking in Sync Engine**:
    - **Sub-Second Truncation Bug in `_classifyTrack`**: Google Drive API returns RFC 3339 timestamps with millisecond fractions (e.g., `2026-09-15T12:00:00.456Z`), but Drift/SQLite stores `DateTime` as an integer unix epoch in whole seconds. A direct comparison `remote.modifiedTime.isAfter(local.driveModifiedAt)` evaluates to `true` whenever remote has non-zero milliseconds, falsely marking unchanged songs as `updateModified` and triggering redundant re-downloads. `_classifyTrack` truncates both remote and local timestamps to second precision (`millisecondsSinceEpoch ~/ 1000`) before evaluating modification.
    - **Same-Second Sync Run Disambiguation**: When sync runs start within the same integer second, their `startedAt` SQLite timestamps are identical. Queries ordering by `OrderingTerm.desc(tbl.startedAt)` without tie-breaking can return older runs arbitrarily. To guarantee deterministic resolution of the most recent sync session, all `syncRuns` queries (`getLastSyncSession`, `recoverInterruptedSyncIfNeeded`, `resumeSync`, `syncFromSavedFolder`, `syncLibrary`) order by `[(tbl) => OrderingTerm.desc(tbl.startedAt), (tbl) => OrderingTerm.desc(tbl.id)]`, leveraging the monotonic millisecond epoch embedded in `tbl.id` (`sync_${timestampMs}`).
22. **Playback State Granularity, Repaint Boundaries & High-Frequency Stream Isolation**:
    - **Root Cause of UI Lag**: `playerStateProvider` emitted a new `PlayerStateSnapshot` on every audio position tick (~200ms). Because 13 consumer widgets across the app (including `RootNavigationShell`, `HomePage` with 7 carousels, `LibraryPage`, `SearchPage`, `NowPlayingPage`, `MiniPlayer`, and `ContinueListeningCard`) watched `playerStateProvider` without `.select()`, the entire widget hierarchy, navigation tab bar, and heavy Gaussian blurs (`BackdropFilter` sigma 20-90) rebuilt repeatedly at 5 FPS while music played.
    - **Selective Watching (`.select()`)**: Root pages and structural layouts now select only the specific immutable properties they require (e.g., `s.value?.currentTrack?.id`, `s.value?.isPlaying`, `s.value?.queueIndex`). When position ticks occur, Riverpod verifies selector equality and skips rebuilding entire parent trees.
    - **Dedicated Scrubber Isolation & 60 FPS Interpolation**: Real-time progress bars (`_MiniPlayerProgressBar`, `_NowPlayingScrubber`, `_ContinueListeningScrubber`) were extracted into isolated leaf `ConsumerWidget`s watching `playbackPositionProvider`. In `_NowPlayingScrubber`, an `AnimationController` smoothly lerps between 200ms position ticks at 60 FPS for a silky Apple Music-grade scrubber feel without triggering parent rebuilds.
    - **Repaint Isolation**: Static heavy blur backdrops in `NowPlayingPage` and `MiniPlayer` are wrapped in `RepaintBoundary` to prevent canvas repainting when scrubbers or play/pause buttons update.
    - **Non-blocking Artwork Verification**: Removed synchronous `File.existsSync()` checks from widget build methods (`AlbumArtwork`, `NowPlayingPage`, `LyricsSheet`), delegating missing-file fallbacks to Flutter's asynchronous `Image.file(..., errorBuilder: ...)` to prevent UI-thread I/O stalls during fast flings.
    - **Image Cache Tuning**: Balanced `PaintingBinding.instance.imageCache.maximumSizeBytes` to 128 MB (down from 256 MB) to prevent garbage collection pauses on memory-constrained devices while retaining smooth scroll performance.
23. **Vsync-Driven Word-by-Word Lyrics Extrapolation, Repaint Boundaries & Test Safety**:
    - **Issue**: `just_audio` emits `positionStream` updates at discrete ~200ms intervals (5 FPS). In word-synced lyrics where words typically last 200–400ms, the highlight jumped abruptly across 3–5 characters in a single frame. Furthermore, watching `playbackPositionProvider` in `LyricsSheet` triggered rebuilds of the entire modal sheet, the heavy sigma-50 `BackdropFilter`, and all 50+ lines every 200ms, and using dual `Text` widgets inside a `Stack` caused `find.text()` in widget tests to fail due to duplicate candidate widgets.
    - **Solution**:
      1. **Sub-Millisecond Vsync Extrapolation**: Extracted audio clock forward extrapolation into `_LyricLineWidgetState` using an `AnimationController` that advances smoothly at 60/120 FPS while `isPlaying == true`. Reconciles incoming audio drift with anchor damping, and automatically stops when paused or after 500ms without ticks (ensuring widget tests with `pumpAndSettle()` settle cleanly without pending timers).
      2. **Feathered Leading-Edge Shader Mask**: Replaced hard `ClipRect` with a GPU `ShaderMask(blendMode: BlendMode.srcIn)` rendering a single `Text` widget with an 8px soft feathered gradient wipe and active vocal glow, eliminating both glyph slicing and widget tree duplication.
      3. **Simulated Line Sweep for Standard LRC**: For lines without word-level timing, applies a 14px feathered progressive sweep across the estimated line duration, bringing dynamic Apple Music styling to standard LRC lyrics.
      4. **Isolated Active Line Repaint Boundary**: Wrapped active lines in `RepaintBoundary` and removed position watches from `LyricsSheet.build()`, ensuring only the active line repaints on vsync frames with 0% CPU overhead on inactive lines.
24. **Inline Lyrics Continuous Reel, Viewport Height Stability & Timer-Free Countdown Synchronization**:
    - **Scrubber Jump Prevention & Continuous Reel**: Dynamically wrapped text lines in a music player can alternate between single-line and multi-line heights as words change, causing the playback scrubber and transport buttons to bounce vertically. `NowPlayingInlineLyrics` encloses the lyric display within a fixed-height layout box (`108.0` max height) with soft top and bottom GPU gradient edge masking (`ShaderMask`). Line advancement uses a single coordinated `_InlineLyricsReel` translating a 4-line stack vertically by 36px over 380ms (`Curves.easeOutCubic`), ensuring the upcoming line physically rolls into the center spotlight without teleportation artifacts.
    - **Audio-Clock Synchronized Countdown (Zero Ticker Overhead)**: Rather than running an active `Timer` or infinite `AnimationController.repeat()` which would stall widget tests with pending timers, `_VocalCountdownDots` computes harmonic wave breathing and 3..2..1 countdown directly from the incoming audio timestamp `(targetMs - currentMs)`. When audio pauses or seeks, countdown state and breathing phase react deterministically.
    - **Drift `QueryStream` Timers in Now Playing Tests**: Integrating `NowPlayingInlineLyrics` into `NowPlayingPage` caused existing widget tests in `now_playing_page_test.dart` to open a Drift SQLite query stream via `trackLyricsProvider(track.id)`. Because Drift's `QueryStream._onCancelOrPause` schedules a zero-duration cleanup timer (`Timer(Duration.zero, ...)`), tests asserting `tester.binding.hasScheduledFrame` or tearing down without an explicit stream override failed with `!timersPending`. All `NowPlayingPage` test harnesses must explicitly override `trackLyricsProvider.overrideWith((ref, trackId) => Stream.value(null))` when lyrics are not under test.
    - **Word-by-Word Audio Clock Binding & Dwell Protection**: Passing a non-null `position` to `LyricLineWidget` suppresses its internal `ref.watch(playbackPositionProvider)` subscription (`final Duration rawPos = widget.position ?? ref.watch(playbackPositionProvider);`). When the parent widget (`NowPlayingInlineLyrics`) throttles its own rebuilds and only updates state on slot changes, passing `widget.currentPosition` caused `LyricLineWidget` to freeze mid-sentence after its 500ms vsync extrapolation controller completed. Omitting `position` (leaving it `null`) allows `LyricLineWidget` to watch `playbackPositionProvider` directly within its isolated `RepaintBoundary`, continuously refreshing its anchor on every audio clock tick and extrapolating at 60/120 FPS to the very end of any sentence without triggering parent rebuilds. Additionally, instrumental gap detection enforces a minimum 800ms post-vocal dwell window and $\ge 3500$ms threshold, preventing lines from prematurely collapsing into countdown dots while words are still ringing out.
25. **Google Drive API `$fields` Whitespace Rejection, Onboarding Sync Route Lifecycle & Stream Cold Start**:
    - **Issue**: On fresh app installations, after signing in and selecting a Google Drive music folder, library synchronization appeared to never start or failed blankly without displaying errors, dumping the user onto an empty Home screen.
    - **Root Causes**:
      1. *Google Drive API v3 Whitespace Sensitivity*: Google Drive API v3 rejects spaces in `$fields` parameter strings (e.g. `'files(id, name, parents)'` or `'nextPageToken, files(...)'`) with HTTP 400 `Invalid field selection`. In `GoogleDriveRepositoryImpl`, both `listFolders` and `listAudioFilesRecursively` contained spaces after commas and inside parens, causing initial folder navigation and recursive scans to crash with HTTP 400.
      2. *Onboarding Route Teardown Race*: In `DriveFolderPickerPage`, `_startSync` previously opened `SyncProgressSheet` on its own local navigation context, awaited `syncLibrary(...)`, and subsequently executed `Navigator.popUntil(context, (r) => r.isFirst)`. When `syncLibrary` threw an exception (e.g., HTTP 400), `_startSync` resumed and popped the progress sheet immediately, hiding the failure banner and leaving the user on an unpopulated Home screen.
      3. *Sync Stream Cold Start*: `watchSyncProgress()` in `MusicLibraryRepositoryImpl` was backed by a broadcast `StreamController`. Riverpod's `syncProgressProvider` received `AsyncLoading(null)` upon subscription on cold start, defaulting to `const SyncProgress()` (`phase: idle`) and presenting a blank sheet with 0 files until the next stream event.
      4. *Home Empty State Disconnect*: When signed in without tracks, `HomePage` rendered an empty state with a "Go to Settings" button having an empty callback (`onPressed: () {}`).
    - **Solution**:
      1. *Compact `$fields`*: Strictly stripped all whitespace from Google Drive `$fields` parameters (`'files(id,name,parents)'` and `'nextPageToken,files(id,name,mimeType,size,modifiedTime,md5Checksum,parents)'`).
      2. *Decoupled Route & Sheet Presentation*: In `DriveFolderPickerPage`, `_startSync` first pops the picker navigation stack back to the root, displays `SyncProgressSheet` on `rootNavigatorKey.currentContext`, and runs `syncLibrary` in the background via `unawaited()`. This ensures the sheet remains mounted on the root context across errors and accurately presents `SyncPhase.failed` with the error description and retry controls.
      3. *Cold Start Yield & Immediate Scan Phase*: Refactored `watchSyncProgress()` to an `async*` generator that immediately yields `_currentProgress` upon subscription before yielding stream events. Emitted `SyncPhase.scanning` immediately at the entry of `syncLibrary()`, and emitted `SyncPhase.failed` in `syncFromSavedFolder()` when no folder ID is stored.
      4. *Actionable Empty States*: Wired `HomePage` empty state when signed in to "Select Music Folder", navigating directly to `DriveFolderPickerPage(showSyncSheetOnSelect: true)`. In Settings and Account Info sheets, if no folder ID is configured, sync buttons route to `DriveFolderPickerPage`.

---

## 5. Development & Verification Commands

```bash
# Get dependencies
flutter pub get

# Regenerate Drift files after a schema change
dart run build_runner build

# Verify static analysis and run the suite plus library audit regressions
flutter analyze --no-pub
flutter test --no-pub test tool/audit

# Format changed Dart files
dart format path/to/changed_file.dart
```

---

## 6. CI/CD & Build Workflows

The APK build, signing report, and test workflows pin Flutter 3.50.1. The Android jobs use Java 17, Gradle 9.5.0, Android Gradle Plugin 9.3.2, and Kotlin 2.4.20. When updating Flutter in CI, update all three pins and check the Android toolchain against that Flutter release.

### 1. Build APK Workflow (`.github/workflows/build-apk.yml`)
- **Trigger**: Push to `main`, PR, or manual `workflow_dispatch`.
- **Keystore Secrets**: Automatically checks for `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, and `KEY_PASSWORD`.
- **Output Artifact**: `musii-release-apks` contains `app-<abi>-release.apk` for `armeabi-v7a`, `arm64-v8a`, and `x86_64`. The build verifies the native ABI and media notification drawables in each APK.
- **Fallback**: Gracefully uses debug signing if secrets are not populated.

For an authorized device update, download `musii-release-apks` from the successful run for the intended commit. Use `adb shell getprop ro.product.cpu.abilist` to identify the device's preferred supported ABI. Verify the artifact digest and use `apksigner verify --print-certs` to compare the matching APK's signing certificate with the installed package. When both use the same signing key, install with `adb install -r app-arm64-v8a-release.apk`, substituting the device's ABI as needed. Confirm the installed APK matches the downloaded APK and launch `com.blackpirateapps.musii/.MainActivity`. A signer mismatch calls for an APK signed with the installed app's key.

### 2. Build and Release Workflow (`.github/workflows/release-apk.yml`)

Manually dispatch **Build and Release Musii APKs** from **Actions** on the branch or tag you intend to release. It calls the APK build with release signing required, then publishes those APKs as separate GitHub Release assets under the `v<version>` tag from `pubspec.yaml`. [Release guide](release.md#5-build-and-publish-apks)

### 3. Test Workflow (`.github/workflows/test.yml`)

**Test Musii** runs `flutter test --coverage test tool/audit` and the Jam TypeScript, Worker, and Chromium suites on pushes and pull requests to `main` and on manual dispatch.

### 4. Signing Report Workflow (`.github/workflows/signing-report.yml`)
- **Trigger**: Manual `workflow_dispatch` or push affecting Android configs.
- **Function**: Executes Gradle `signingReport` and `keytool` on the release keystore to output SHA-1, SHA-256, and MD5 fingerprints.
- **Output**: Posts a Markdown summary directly to `$GITHUB_STEP_SUMMARY` and uploads `android-signing-report` artifact.

## YouTube Music Jam

Jam is enabled by the build-time `MUSII_JAM_BASE_URL`. The app-scoped controller in `lib/features/jam` owns membership, clock synchronization, and scheduled transitions. It shares the existing `MusiiAudioHandler` with app and Android media-session actions. The handler routes participant actions through the controller and applies scheduled player updates directly. Solo state is saved before entering and restored paused on exit. The room queue, anchors, and credentials stay outside the Drift playback tables. Jam uses the existing on-device YouTube catalog and stream refresh path. Playback history, Last.fm, and ListenBrainz follow local playback. Entering or leaving a room ends the local ListenBrainz listening session, and room seeks keep the current entry’s session.

The Start and Join setup sheet keeps both drafts in the open modal. Incoming links prefill Join, and typed and pasted links use the shared invite parser. The Jam controller saves the submitted display name and drives the transition to the room. [Setup sheet](../lib/features/jam/presentation/jam_setup_sheet.dart)

Jam playback retains known artwork and album names from the on-device catalog or the solo selection. An uncataloged cover uses the same YouTube thumbnail as the Jam queue. Now Playing and the Android media item share the resolved artwork.

Android shows pending feedback for Jam catalog selection, Next, and Play before a room acknowledgement arrives. The feedback follows accepted commands through the room timeline and yields to local audio loading when the player takes over. Now Playing and the catalog dock announce results through live regions.

Play sends one room command while a resume is pending or scheduled. The controller applies this rule to Now Playing, the mini-player, the Jam sheet, and media session requests. A rejection clears the pending state and restores the control.

Now Playing and the Jam sheet enable Play when the room has a resumable track or an upcoming song. Play can start the first queued song even when the local player is empty.

When a burst fills the in-flight command limit, Android keeps the latest unsubmitted direct song selection and sends it when a command is acknowledged. The catalog dock and Now Playing show that the selection is waiting. A disconnect or a newer Next action cancels the deferred selection.

Collection Play and Shuffle start the first eligible song on an updated Worker, then add the remaining songs in ordered background batches. The playlist Play button follows YouTube Music continuation pages. Missing durations use saved track metadata or a batched catalog lookup before individual fallbacks. The Worker inserts a playing collection ahead of the old queue, appends collections from guests without playback control, and rejects pending additions after Clear Up Next. The catalog dock reports accepted and skipped songs.

Updated Android and browser clients negotiate the expanded Jam queue when requesting a socket ticket. The Worker supports 200 upcoming entries and sends legacy clients a bounded queue preview. Older Workers still use the one-command collection path and its smaller limits.

**Clear Up Next** is available on Android and the browser when the Worker advertises support and the member has queue-edit permission. One command removes every upcoming occurrence and updates any pending queue transition. The current song continues on its existing playback anchor.

The TypeScript Worker in `services/jam` commits room state and its next alarm together in a SQLite-backed Durable Object. It hosts the Vite browser client with simulated and visible YouTube playback. HTTP uses `/api/v1` and both clients negotiate `musii-jam.v1` with a one-use ticket. Rooms have five seats including the host. Any member can enqueue and issue a single-use invite while space is available. The host can enable **Let guests control playback** to share transport, direct song selection, and queue editing. On Android, **Add to Jam** enqueues a YouTube Music song. A catalog tap starts that song for the room when the member has playback controls and enqueues it otherwise. Musii fetches the song's duration when the catalog does not supply it. The host alone can remove a guest, which also expires outstanding links. Credentials remain in Android secure storage or browser session storage, and a member's raw invite is held in memory. Room termination replaces stored state with a 24-hour terminal marker.

The Android Jam sheet uses a translucent panel over Now Playing. The participant roster is one horizontal scrollable row with the host first. Songs use Musii's shared artwork widget with thumbnails derived from the room's video IDs. The host taps a guest's avatar or name to confirm removal. **Invite** and **Chat** share a pinned footer. Invite opens sharing, copying, and renewal while a seat is available. Each song has a menu, and eligible upcoming rows have a drag grip, accessible moves, and a swipe action that requires tapping **Remove**. The main player retains its shared seek control. [Jam sheet](../lib/features/jam/presentation/jam_sheet.dart) · [Queue layout and interactions](../lib/features/jam/presentation/jam_queue.dart) · [Widget tests](../test/widget/jam_sheet_test.dart)

Room chat is available to all valid members independently of guest playback permissions. The Android sheet and browser panel subscribe in the background after the snapshot advertises chat on `musii-jam.v1`. Their membership-scoped cursor, unread state, pending messages, and drafts stay in memory. The Android chat notifier updates the footer and chat sheet independently of the queue and player. The Worker orders sync and sends through the same Durable Object as playback. It adds a lazily initialized SQLite message table with 15-minute application replay and a room metadata sequence. The existing alarm also handles batched cleanup, and room teardown deletes chat rows and metadata. There are no new Cloudflare bindings or Wrangler migration tags. [Chat storage](../services/jam/src/chat.ts) · [Android chat state](../lib/features/jam/data/jam_chat.dart) · [Browser chat](../services/jam/web/chat.ts)

Swipe right on a message to quote it. Android also supports a long press and a TalkBack Reply action. The browser provides a Reply button. The composer keeps the selected quote with its draft until the member sends or cancels it. On Android, an open keyboard stays open when the member selects, cancels, or sends a quote. The Worker advertises `chatReplies` and resolves `replyTo` against unexpired messages in the same room. It stores the original author and a bounded excerpt with the reply, so the quote remains readable during replay after the original expires. The first accepted reply adds the quote column to the existing chat table. A send retry keeps the original message ID and quote, and members can send without the quote if the original expires before acceptance.

Room chat shows compact activity rows for joins and departures, sleep timers and host handoff, guest playback controls, Song Turn, confirmed track changes, and significant edits to Up Next. Returning to the same seat during the reconnect grace period stays quiet. The Worker records activity in the same transaction as the room change and publishes track activity after the room's existing coalescing window. Song Turn picks have one row even when they move a song in the queue. Android reports collection completion so a progressive import can announce its total; the room alarm also flushes interrupted or older imports after a quiet period.

The Worker advertises `chatActivity`. Android and web opt in by including `activityAfter` in `chat_sync`. Activity has its own sequence and SQLite table, shares chat's 15-minute replay and teardown, and replays in commit order alongside participant messages. It leaves the participant message sequence, send quota, replies, unread indicators, and Now Playing previews independent. Older clients keep their existing chat stream. [Activity storage and replay](../services/jam/src/chat.ts) · [Room changes](../services/jam/src/reducer.ts)

Room chat shows one compact incoming bubble with three staggered dots beside the avatars of other members who are typing. Multiple avatars overlap in the same row. The bubble appears at the end of the conversation above the composer and follows the reader's existing near-bottom state. Reduced motion shows steady dots. A live accessibility label names the active typers and updates when the group changes. [Android chat sheet](../lib/features/jam/presentation/jam_chat_sheet.dart) · [Browser chat](../services/jam/web/chat.ts)

Android and web opt in through `chatTyping: true` on their `musii-jam.v1` socket tickets, then enable typing when the socket snapshot advertises the capability. The Worker relays boolean `chat_typing` updates between compatible, synced peers in the same room using the authenticated sender's member ID. The first nonblank edit starts typing and further edits can refresh it every 1.25 seconds. Four seconds of inactivity, clearing the draft, sending, closing chat, or backgrounding the client stops typing. Socket closure or replacement clears the old signal. Recipients expire each signal locally after 6.5 seconds as a fallback. Typing events stay out of stored chat, replay, unread counters, and Now Playing previews. [Android chat state](../lib/features/jam/data/jam_chat.dart) · [Worker](../services/jam/src/worker.ts)

Typing verification covered 514 Flutter and library audit tests, 57 Worker tests, and 13 Chromium tests. Flutter analysis, TypeScript checks, the Vite build, and the Wrangler dry run passed. The typing regressions exercised group avatars, reduced motion, draft expiry, socket replacement, and legacy clients. Physical Android and TalkBack verification remain open. [Flutter widget tests](../test/widget/jam_sheet_test.dart) · [Flutter transport tests](../test/integration/jam_transport_test.dart) · [Worker tests](../services/jam/test/worker.test.ts) · [Browser tests](../services/jam/browser-test/room.spec.ts)

### Temporary room photos

The Android chat composer and browser panel show **Attach photo** when the Worker negotiates `chatImages` on the existing Jam socket ticket. Android uses the system Photo Picker and device camera, normalizing stills off the UI thread and deleting its private capture and processing files. The browser uses its native file picker and encodes on a dedicated worker where supported. Each client previews the photo and accepts a separate caption, preserves the chat draft, and scopes the pending upload and received image cache to the membership and room epoch. [Android photo state](../lib/features/jam/data/jam_media.dart) · [Browser photo flow](../services/jam/web/chat-photos.ts)

The room holds an ordered SQLite journal for five-minute upload reservations, committed photo messages, quotas, and deletion retries. Authenticated HTTP transfers move validated JPEG, PNG, or WebP bytes to and from a private R2 Standard bucket. The existing chat sequence orders text and images. Compatibility projection keeps the original image message identity and presents a text placeholder to older clients. Photo expiry starts at server acceptance, lasts 15 minutes, and revokes retrieval and replay independently of cleanup. The existing room alarm handles batch deletion and retries through room teardown. [Room media journal](../services/jam/src/media.ts) · [Setup, protocol, and rollback](../services/jam/README.md#temporary-room-photos)

Targeted verification covered eight Flutter tests, six Worker tests, and three Chromium tests, including playback during a stalled upload, retry, exact expiry, and cleanup failure recovery. Flutter analysis, TypeScript checks, the browser build, and local and production-config Wrangler dry runs passed. Device camera and picker behavior, TalkBack, and audible cross-device playback still need physical verification. [Testing instructions](testing.md#targeted-jam-photo-checks)

Production photo sharing was enabled on December 30, 2026. The `musii` Worker binds `musii-jam-media-production`, a private Standard R2 bucket with a one-day backup expiration rule on `jam-media/`. A temporary production room verified capability negotiation with legacy and updated clients, text chat, media authorization, reservation retry and cancellation, and access revocation on room exit. Binary-image verification uses isolated test storage. [Production setup and rollback](../services/jam/README.md#enable-and-deploy-photo-sharing)

### Songs in Room chat

On Android, **+ → Share a song** opens the Song Turn picker with recent songs and paginated YouTube Music search. Sharing sends the selected song as a chat message and preserves the composer draft. The card shows artwork and track details. **Play Next** puts the song at the front of Up next. **Play Now** selects it for shared playback. Both buttons follow the room’s existing playback permissions. Tapping the rest of the card opens the standard track overflow sheet. [Room chat](../lib/features/jam/presentation/jam_chat_sheet.dart) · [Shared picker](../lib/features/jam/presentation/jam_song_turn.dart)

Clients opt in on their socket ticket with `chatSongs: true`. The Worker validates the track metadata and stores it with the existing chat sequence, replay window, quotas, quotes, and send retries. Existing rooms add the optional song column on their first shared song. The browser and older Android clients see a text message with the song title. [Socket protocol](../services/jam/src/protocol.ts) · [Chat persistence](../services/jam/src/chat.ts)

### Share a Moment

Android opens the same composer from **Now Playing → Share Moment**, **Room chat → + → Share Moment**, and a long press on a lyric line. An auto-disposed Riverpod draft captures the room, member, recording, and playback position. The draft keeps its own timing, excerpt, caption, and optional reply. Sliders and lyric gestures operate on the draft. Room chat uses its existing pending message, same-ID retry, acceptance, unread, and reply handling. [Composer and recipient actions](../lib/features/jam/presentation/jam_moment_sheet.dart) · [Room chat state](../lib/features/jam/data/jam_chat.dart)

Synchronized matching uses parsed timestamps and word boundaries, the existing line lookup, and a shared line-end estimate. The composer skips instrumental gaps and checks manual selections when the effective source changes. Unsynchronized lines can accompany a timestamp or be shared on their own. Excerpts allow four consecutive nonblank lines, up to 400 Unicode code points and 1,024 UTF-8 bytes. The Android composer prevents selecting the full lyrics document. The project owner confirmed permission for bounded excerpts from the current online sources. Source allowlists cover LRCLIB, YouTube Music, NetEase, and QQ Music. Embedded and sidecar sources support timing-only sharing when the recording is eligible. Composer source restrictions and the Worker validation must agree. [Moment domain model](../lib/features/jam/domain/jam_moment.dart) · [Worker validation](../services/jam/src/protocol.ts)

The `musii-jam.v1` ticket negotiates `chatSongMoments` and `momentPlaybackOffsets` independently. A `chat_send` frame adds an optional `moment` object with `schemaVersion: 1`, the YouTube Music track, optional integer `startMs` and `endMs`, and optional `lyrics` with source, timing mode, and lines. The ordinary chat body carries the caption. A nullable SQLite column stores this payload alongside existing messages. Legacy sockets receive a text projection with the same sequence and sender. Reply excerpts contain the song and timing. Replay and visible rich cards expire after 15 minutes. Queue copies contain the track and initial offset. [Protocol](../services/jam/src/protocol.ts) · [Chat storage](../services/jam/src/chat.ts)

**Jump to Moment** confirms the shared seek and checks the playback revision and occurrence ID. **Play Now** and **Play Next** use existing room permissions and playback transitions. Any member can **Add to Queue**. The Worker looks up the unexpired message before using its track or offset. The optional `initialPositionMs` belongs to the queue occurrence and persists through reorder, snapshots, and handoff. Legacy followers use the existing anchor position. Pause and resume continue from the live position. **Previous** starts a history occurrence at the beginning. An occurrence displaced into Up next retains its original offset for its next queue activation. The segment end is display metadata. [Room reducer](../services/jam/src/reducer.ts) · [Android Jam controller](../lib/features/jam/data/jam_controller.dart)

The bundled browser composes timestamps and segments and renders received lyric excerpts as text. Android reuses the existing lyrics view and favorites repository for recipient actions. The browser uses duration metadata from Jam and leaves full lyrics lookup and favorites to Android. Both clients keep composer changes local and send a single finalized payload. Flutter reuses cached lyrics and thumbnail artwork. Pending sends follow the normal in-memory chat retry lifecycle. After a process restart, reconnect replay recovers accepted messages and unaccepted drafts need to be recreated. Private playback preview is unavailable with the shared player. [Browser implementation](../services/jam/web/chat-moments.ts) · [Manual verification](testing.md#jam-moment-checks)

Verification passed with zero Flutter analysis issues, 529 Flutter and audit tests, 66 service tests, and 16 Chromium tests. TypeScript checks, the Vite build, and the production-config Wrangler dry run also passed. Physical Android, TalkBack, prior-APK compatibility, and audible YouTube IFrame playback still need manual checks. [Flutter tests](../test/unit/jam_moment_test.dart) · [Widget tests](../test/widget/jam_sheet_test.dart) · [Worker tests](../services/jam/test/worker.test.ts) · [Browser tests](../services/jam/browser-test/room.spec.ts)

### Live song reactions

Every connected Jam participant can select one of six system emojis below the playback controls. Tapping the selection again removes it. Flutter uses a dedicated `JamReactions` notifier for optimistic counts and selection, with a separate stream for the temporary avatar badges and feedback line. The browser updates its reaction buttons and affected avatar badges directly. Android uses a light selection haptic. Both clients reserve space for feedback, support reduced motion, and expose labels, counts, and selection to assistive technology. Badges and feedback expire after approximately three seconds and appear only for live changes. [Flutter state](../lib/features/jam/data/jam_reactions.dart) · [Flutter UI](../lib/features/jam/presentation/jam_song_reactions.dart) · [Browser UI](../services/jam/web/reactions.ts)

Both clients opt in with `songReactions: true` on the existing `musii-jam.v1` ticket. Compatible room snapshots provide the flag and a nullable `songReactionState` with the round, occurrence, counts, and the recipient’s selection and version. The Worker omits reaction fields and events for legacy sockets. A `song_react` frame carries a command ID, occurrence ID, round ID, expected member version, and a supported identifier or null. The Worker verifies the authenticated socket and derives the counts from member selections. It sends `song_reaction_state` to compatible listeners and uses `song_reaction_error` for rejected commands. Each client keeps one in-flight request and the latest queued selection. A same-ID retry reuses its version, and a rejected or expired request rolls back to authoritative state. The Worker admits up to 12 reaction requests per member per three seconds before they reach the room’s serialized work. [Protocol](../services/jam/src/protocol.ts) · [Worker](../services/jam/src/worker.ts)

The SQLite-backed Durable Object keeps a small separate record for the active round. A new current occurrence starts a fresh round, including repeats and returns through Previous. While a coalesced track change gives a member an older playback view, their reaction controls are disabled. Pause, resume, seeking, drift correction, queue edits, and host handoff preserve the round when the occurrence stays current. A reconnect restores counts and selection from the snapshot. Permanent departure removes that member’s selection. A new round or room termination clears the stored reactions. Chat, playback anchors, and the app’s music library receive no reaction writes. [Reaction storage and counts](../services/jam/src/reactions.ts) · [Playback round lifecycle](../services/jam/src/reducer.ts)

Flutter analysis reported zero issues. All 496 Flutter tests, including the audit tests, 46 service tests, and 10 Chromium tests passed. The TypeScript checks, Vite build, and Wrangler deployment dry run also passed. A local mixed-client smoke test used the Flutter Jam transport and reaction state with a Chromium room on the same Worker. It verified updates in both directions, selection replacement, reconnect, and a new round. Physical Android, TalkBack, and production deployment verification remain open. [Flutter transport test](../test/integration/jam_transport_test.dart) · [Flutter widget tests](../test/widget/jam_sheet_test.dart) · [Worker tests](../services/jam/test/worker.test.ts) · [Browser tests](../services/jam/browser-test/room.spec.ts)

### Jam playback and Song Turn

Playback anchors carry a position sync ID across ordinary play and pause. Both clients tolerate drift below five seconds and synchronize on track changes and explicit seeks. The browser seekbar shows elapsed time and total duration for every participant and sends a shared seek when a participant with playback controls commits a new position. Clock probes can include the local position, and the Worker stores the latest drift sample on that socket. Next and direct song selection update the requester immediately. A persisted 900 ms quiet period coalesces rapid track changes so listeners continue on their current track and then jump to the final selection.

Queue actions use occurrence IDs. The Worker serializes authorization, reorder-by-neighbor, removal, promotion, and playback changes. **Play now** consumes the selected upcoming occurrence and publishes the new current track and queue together. **Previous** restores a recorded occurrence and puts the displaced song at the front of Up next. Pending natural advances follow the confirmed queue head. The snapshot's optional `canGoPrevious` field advertises the new commands. Legacy clients ignore it, and new clients disable these commands until the Worker advertises support. The Worker initializes history as songs change in existing rooms. No Durable Object schema migration is required.

**Song Turn** uses the existing guest playback setting. The host can give, replace, or end a turn. Its holder can pick, defer, or pass to another compatible connected member, including the host. Android remembers the last presented assignment with its saved room membership. The browser remembers it in tab session storage. Both wait for a foreground Jam surface before presenting a queued prompt. Android uses the existing history and paginated YouTube Music search providers. Browser history and fixture filtering stay local to the tab.

The authenticated socket ticket advertises Song Turn support on the existing `musii-jam.v1` protocol. The Worker sends the new fields only to compatible sockets. Each pick commits its per-occurrence attribution and turn consumption in the same Durable Object write as the command outcome. A late conflicting playback transition returns a retryable error during the final 250 ms. Existing queue size checks use the legacy wire projection. The feature uses the current SQLite-backed room record and adds no schema migration, Worker binding, credential, or search endpoint.

Song Turn files by area

- Android protocol and client in `jam_protocol.dart`, `jam_transport.dart`, and `jam_controller.dart`. Jam sheet, chooser, picker, badge, and row credits in `jam_sheet.dart`, `jam_song_turn.dart`, and `jam_queue.dart`. [Android feature](../lib/features/jam/)
- Worker protocol, reduction, and persistence in `src/protocol.ts`, `src/reducer.ts`, and `src/worker.ts`. Browser parity in `web/index.html`, `web/main.ts`, `web/style.css`, and `web/song-turn.ts`. [Jam service](../services/jam/)
- Regression tests in `services/jam/test/reducer.test.ts`, `services/jam/test/worker.test.ts`, `services/jam/browser-test/room.spec.ts`, `test/widget/jam_sheet_test.dart`, and `test/integration/jam_transport_test.dart`. The transport test drops the pick acknowledgment, reconnects, and checks that the client retries with the same command ID. [Browser smoke test](../services/jam/README.md#song-turn-smoke-tests)

Song Turn verification covered 418 Flutter tests with `flutter test --no-pub` and zero issues with `flutter analyze --no-pub`. In `services/jam`, `npm run check`, `npm test` (31 tests), `npm run test:browser` (7 tests), `npm run build`, and `npx wrangler deploy --dry-run` passed. The browser suite exercised three independent sessions, including a two-member pass back to the host before the third joined. A separate local run with the real YouTube IFrame player reported playing “Invincible” while two sessions committed and displayed an attributed Song Turn pick. Playwright captured the chooser, prompt, reminder, picker, and confirmation.

Physical Android and TalkBack testing and a production Worker smoke test remain open. No Android phone or emulator was attached. The APK workflow builds on GitHub Actions after the push to `main`.

Use the [Jam deployment and test instructions](../services/jam/README.md) for Cloudflare setup, APK signing associations, and the manual Android/browser role matrix. The existing GitHub Actions APK workflow accepts a per-build Jam URL and also reads the optional repository variable.

The Cloudflare Worker is named `musii`. Its production builds use the `services/jam` directory of this repository. Cloudflare reported a successful production build from `39d947d`, and the maintainer confirmed testing Jam before requesting the merge. Device roles, timing, and APK signer verification were not specified. [Cloudflare build](https://dash.cloudflare.com/4e1b26ad4f18add60336ffa641f35c1f/workers/services/view/musii/production/builds/4ce133cf-3012-4853-b9d4-56dea72d4361)

## Permanent Musii accounts

- **Settings → Musii Profile** uses Cupertino grouped rows and the shared avatar component. It has separate pages for display name, username, passwords, sign-in, and deletion. Gallery selection uses Android's system picker where supported, and the camera uses the system capture intent. A circular crop preview renders a square 256 × 256 PNG before upload. The avatar uses a grapheme-aware fallback and a stable color from the immutable user ID. [Android profile feature](../lib/features/musii_profile/)
- Jam create and join keep their existing name-only onboarding. Android prefills the existing securely stored Jam display name. Authenticated room reconnection is also eligible for setup. Creating a room or redeeming an invite still uses temporary Jam membership credentials. Once admitted, a securely persisted random intent and authenticated room proof allow D1 to provision once. A lost response replays the same derived bearer within 48 hours. The room can continue during provisioning or linking failures. Previously signed-out users can sign in or deliberately choose a separate account. [Android Jam controller](../lib/features/jam/data/jam_controller.dart) · [Worker account API](../services/jam/src/profiles.ts)
- The account module keeps origin-scoped secure credentials and a cached profile on Android. The browser uses HttpOnly cookies and same-origin checks. D1 stores user IDs, usernames, hashed opaque sessions, salted versioned Argon2id password verifiers, provisioning receipts, room associations, and avatar cleanup jobs. Device sessions renew without changing their bearer. Password changes revoke other sessions. A short deletion receipt supports retry after response loss, while deletion clears credentials and profile data in the D1 write. Current account sessions and local music-service sessions have independent storage keys. [D1 migration](../services/jam/migrations/0001_profiles.sql) · [Password verifier](../services/jam/src/passwords.ts)
- The Worker decodes bounded, 8-bit RGB/RGBA PNG scanlines, validates the chunk checksums and dimensions, and re-encodes the image without ancillary metadata. The R2 key starts with `musii/profiles/avatars/`. D1 commits the current object reference and avatar revision after a successful R2 put. The cleanup outbox retires superseded objects and uncommitted uploads. The owner and authenticated participants in a shared room can retrieve the current version. [Avatar validation](../services/jam/src/avatar.ts) · [Profile routes and cleanup](../services/jam/src/profiles.ts)
- Jam stays on `musii-jam.v1`. Clients opt in through `musiiProfiles: true` on their socket tickets. A separate `musii_profiles` frame carries the public roster and its version. Profiles propagate using the bounded D1 room index, with retry through the cron and reconciliation on join or reconnect. SQLite Durable Objects retain room state and playback. Legacy clients receive their usual roster fields and updated names through their existing snapshot type. Historical messages, queue entries, and song credits keep their recorded attribution. Deleted profiles disappear from the active public roster and the affected seat displays “Former member.” [Worker protocol](../services/jam/src/protocol.ts) · [Room implementation](../services/jam/src/worker.ts)
- New dependencies are Flutter's `image_picker` and its Android/platform interfaces, plus `@noble/hashes` for Worker-compatible Argon2id. The production Worker uses `ACCOUNT_DB`, `PROFILE_AVATARS`, `PROFILE_COMPUTE`, `PROFILE_LIMIT`, and `PROFILE_AUTH_LIMIT` alongside the D1 migration and cleanup cron. The additive Worker migration creates a separate SQLite `ProfileCompute` object for Argon2id and PNG validation so these operations can run within the Workers Free plan. The object uses its RPC arguments only while processing the request. `MUSII_PROFILES` controls rollout. Browser profile editing is handled through Android. Recovery requires either a working password or an existing authenticated session that can set one. [Deployment and API guide](../services/jam/README.md#permanent-musii-profiles)

Dart formatting and Flutter analysis passed with zero issues. The full Flutter and audit suite passed 506 tests, the Worker suite passed 54, and Chromium passed 12. TypeScript checks, the Vite build, and Wrangler dry runs passed with both the default and local profile configs. The archived pre-profile browser joined a local profile-enabled Worker, and the updated browser joined the archived Worker. A separate smoke test used the Flutter Jam transport and account controller with Chromium to verify live provisioning and a shared name update. Physical Android, an installed release APK, TalkBack, and hosted Workers staging verification remain pending.

Production rollout on 2026-12-29 verified the Workers Free deployment against the live Jam origin. A room opened before migration accepted its existing membership credential afterward. A temporary account verified provisioning retries, password setup and sign-in, session revocation, a private R2 avatar, live profile updates, and deletion. The production cleanup schedule runs every five minutes.
